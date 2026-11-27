import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../core/logic/message_merger.dart';
import '../../core/logic/send_policy.dart';
import '../../core/network/api_exceptions.dart';
import '../../core/storage/draft_storage.dart';
import '../../models/chat_message.dart';
import '../auth/auth_controller.dart';
import 'chat_repository.dart';

class _ChannelCache {
  _ChannelCache({
    required this.messages,
    required this.hasMoreOlder,
    required this.loaded,
  });

  List<ChatMessage> messages;
  bool hasMoreOlder;
  bool loaded;
}

/// История открытого канала, отправка и черновики.
///
/// Сетевые методы вызываются только действиями пользователя. Повторный
/// [openChannel] для уже загруженного канала не ходит в сеть: поворот экрана
/// не должен заново скачивать историю.
class ChatController extends ChangeNotifier {
  ChatController({
    required this.repository,
    required this.drafts,
    required this.sessionSource,
    this.pageSize = AppConfig.pageSize,
    this.latestCursor = AppConfig.latestMessageCursor,
  });

  final ChatRepository repository;
  final DraftStorage drafts;
  final SessionSource sessionSource;
  final int pageSize;
  final String latestCursor;

  String? channelName;
  List<ChatMessage> messages = const [];
  bool isLoading = false;
  bool isLoadingOlder = false;
  bool isRefreshing = false;
  bool hasMoreOlder = true;
  bool isComposerSending = false;
  ApiErrorCode? loadError;
  ApiErrorCode? olderError;
  ApiErrorCode? refreshError;
  int draftRevision = 0;
  String? draftRevisionChannel;

  final Map<String, _ChannelCache> _history = {};
  final Map<String, String> _draftMemory = {};
  final Map<String, double> _scrollOffsets = {};
  final Set<String> _scrollToBottom = {};
  final Set<String> _sendingIds = {};
  int _generation = 0;
  int _sequence = 0;

  Future<void> prepareDraft(String username, String channel) async {
    final key = _draftKey(username, channel);
    if (_draftMemory.containsKey(key)) return;
    final stored = await drafts.read(username, channel);
    _draftMemory[key] = stored ?? '';
  }

  String draftFor(String username, String channel) {
    return _draftMemory[_draftKey(username, channel)] ?? '';
  }

  void updateDraft(String username, String channel, String text) {
    _draftMemory[_draftKey(username, channel)] = text;
    unawaited(drafts.save(username, channel, text));
  }

  Future<void> openChannel(String name) async {
    final cached = _history[name];
    if (channelName == name && cached != null && cached.loaded && !isLoading) {
      return;
    }
    _generation++;
    channelName = name;
    olderError = null;
    refreshError = null;
    if (cached != null && cached.loaded) {
      messages = List<ChatMessage>.from(cached.messages);
      hasMoreOlder = cached.hasMoreOlder;
      loadError = null;
      isLoading = false;
      notifyListeners();
      return;
    }
    final generation = _generation;
    final epoch = sessionSource.epoch;
    isLoading = true;
    loadError = null;
    messages = const [];
    hasMoreOlder = true;
    notifyListeners();
    try {
      final page = await repository.fetchMessages(
        channel: name,
        limit: pageSize,
        lastKnownId: latestCursor,
        reverse: true,
        token: sessionSource.session?.token,
      );
      if (!_alive(generation, epoch, name)) return;
      messages = MessageMerger.merge(const [], page);
      hasMoreOlder = page.length >= pageSize;
      loadError = null;
      _scrollToBottom.add(name);
      _remember(name, loaded: true);
    } on ApiException catch (error) {
      if (!_alive(generation, epoch, name)) return;
      if (error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return;
      }
      loadError = error.code;
    } catch (_) {
      if (!_alive(generation, epoch, name)) return;
      loadError = ApiErrorCode.unknown;
    } finally {
      if (_alive(generation, epoch, name)) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Подгружает более старые сообщения. Уже показанные не удаляются.
  /// Возвращает true, если список вырос и прокрутку нужно скомпенсировать.
  Future<bool> loadOlder() async {
    final name = channelName;
    if (name == null || isLoadingOlder || !hasMoreOlder || isLoading) {
      return false;
    }
    final oldest = MessageMerger.oldestServerId(messages);
    if (oldest == null) {
      hasMoreOlder = false;
      notifyListeners();
      return false;
    }
    isLoadingOlder = true;
    olderError = null;
    notifyListeners();
    final generation = _generation;
    final epoch = sessionSource.epoch;
    final before = messages.length;
    try {
      final page = await repository.fetchMessages(
        channel: name,
        limit: pageSize,
        lastKnownId: oldest,
        reverse: true,
        token: sessionSource.session?.token,
      );
      if (!_alive(generation, epoch, name)) return false;
      messages = MessageMerger.merge(messages, page);
      final added = messages.length - before;
      if (page.length < pageSize || added == 0) hasMoreOlder = false;
      _remember(name, loaded: true);
      return added > 0;
    } on ApiException catch (error) {
      if (!_alive(generation, epoch, name)) return false;
      if (error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return false;
      }
      olderError = error.code;
      return false;
    } catch (_) {
      if (!_alive(generation, epoch, name)) return false;
      olderError = ApiErrorCode.unknown;
      return false;
    } finally {
      if (_alive(generation, epoch, name)) {
        isLoadingOlder = false;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() async {
    final name = channelName;
    if (name == null || isRefreshing) return;
    isRefreshing = true;
    refreshError = null;
    notifyListeners();
    final generation = _generation;
    final epoch = sessionSource.epoch;
    try {
      final incoming = await _fetchRefreshPage(name, generation, epoch);
      if (!_alive(generation, epoch, name)) return;
      messages = MessageMerger.merge(messages, incoming);
      _remember(name, loaded: true);
    } on ApiException catch (error) {
      if (!_alive(generation, epoch, name)) return;
      if (error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return;
      }
      refreshError = error.code;
    } catch (_) {
      if (!_alive(generation, epoch, name)) return;
      refreshError = ApiErrorCode.unknown;
    } finally {
      if (_alive(generation, epoch, name)) {
        isRefreshing = false;
        notifyListeners();
      }
    }
  }

  Future<List<ChatMessage>> _fetchRefreshPage(
    String name,
    int generation,
    int epoch,
  ) async {
    final newest = MessageMerger.newestServerId(messages);
    if (newest == null) {
      return repository.fetchMessages(
        channel: name,
        limit: pageSize,
        lastKnownId: latestCursor,
        reverse: true,
        token: sessionSource.session?.token,
      );
    }
    final incoming = <ChatMessage>[];
    var cursor = newest;
    for (var pageIndex = 0; pageIndex < 5; pageIndex++) {
      if (!_alive(generation, epoch, name)) return incoming;
      final page = await repository.fetchMessages(
        channel: name,
        limit: pageSize,
        lastKnownId: cursor,
        reverse: false,
        token: sessionSource.session?.token,
      );
      incoming.addAll(page);
      if (page.length < pageSize) break;
      final next = MessageMerger.newestServerId(page);
      if (next == null || next == cursor) break;
      cursor = next;
    }
    return incoming;
  }

  /// Начинает отправку и сразу возвращает управление, чтобы пользователь
  /// мог набирать следующий текст, пока запрос ещё идёт.
  bool startSend(String rawText) {
    final name = channelName;
    final current = sessionSource.session;
    final text = rawText.trim();
    if (name == null || current == null) return false;
    if (text.isEmpty || isComposerSending) return false;
    isComposerSending = true;
    final localId =
        'local-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
    final message = ChatMessage(
      localId: localId,
      sequence: _sequence,
      from: current.username,
      to: name,
      body: MessageBody.text(text),
      status: SendStatus.sending,
      sentAt: DateTime.now(),
    );
    messages = [...messages, message];
    _sendingIds.add(localId);
    _scrollToBottom.add(name);
    _remember(name, loaded: true);
    notifyListeners();
    unawaited(
      _completeSend(
        localId: localId,
        snapshot: rawText,
        payload: text,
        channel: name,
        username: current.username,
        token: current.token,
        generation: _generation,
        epoch: sessionSource.epoch,
      ),
    );
    return true;
  }

  /// Повтор той же локальной карточки. Для uncertain без [confirmed] ничего не делает.
  bool retry(String localId, {required bool confirmed}) {
    final index = messages.indexWhere((message) => message.localId == localId);
    if (index < 0) return false;
    final message = messages[index];
    if (message.status == SendStatus.sending || _sendingIds.contains(localId)) {
      return false;
    }
    if (message.body.kind != MessageKind.text) return false;
    final uncertain =
        message.uncertain || message.status == SendStatus.unconfirmed;
    if (SendRetryPolicy.needsConfirmation(uncertain: uncertain) && !confirmed) {
      return false;
    }
    // SendRetryPolicy.allowAutomaticRetry всегда false: сюда попадаем
    // только по нажатию пользователя.
    final current = sessionSource.session;
    final name = channelName;
    if (current == null || name == null) return false;
    final updated = [...messages];
    updated[index] = message.copyWith(
      status: SendStatus.sending,
      uncertain: false,
    );
    messages = updated;
    _sendingIds.add(localId);
    notifyListeners();
    unawaited(
      _completeSend(
        localId: localId,
        snapshot: message.body.text,
        payload: message.body.text,
        channel: name,
        username: current.username,
        token: current.token,
        generation: _generation,
        epoch: sessionSource.epoch,
      ),
    );
    return true;
  }

  ChatMessage? unconfirmedWithText(String text) {
    for (final message in messages.reversed) {
      if (message.status == SendStatus.unconfirmed &&
          message.body.kind == MessageKind.text &&
          message.body.text == text.trim()) {
        return message;
      }
    }
    return null;
  }

  String? textForEditor(String localId) {
    for (final message in messages) {
      if (message.localId == localId && message.body.kind == MessageKind.text) {
        return message.body.text;
      }
    }
    return null;
  }

  Future<void> _completeSend({
    required String localId,
    required String snapshot,
    required String payload,
    required String channel,
    required String username,
    required String token,
    required int generation,
    required int epoch,
  }) async {
    try {
      final serverId = await repository.sendText(
        from: username,
        to: channel,
        text: payload,
        token: token,
      );
      if (!_alive(generation, epoch, channel)) return;
      _replace(localId, (message) {
        return message.copyWith(
          serverId: serverId,
          status: SendStatus.sent,
          uncertain: false,
        );
      });
      _resolveDraft(
        username: username,
        channel: channel,
        next: DraftSendGuard.afterSuccess(
          snapshot: snapshot,
          currentDraft: draftFor(username, channel),
        ),
      );
    } catch (error) {
      if (!_alive(generation, epoch, channel)) return;
      if (error is ApiException && error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return;
      }
      final uncertain = SendFailureClassifier.isUncertain(error);
      _replace(localId, (message) {
        return message.copyWith(
          status: uncertain ? SendStatus.unconfirmed : SendStatus.failed,
          uncertain: uncertain,
        );
      });
      _resolveDraft(
        username: username,
        channel: channel,
        next: DraftSendGuard.afterFailure(
          snapshot: snapshot,
          currentDraft: draftFor(username, channel),
        ),
      );
    } finally {
      _sendingIds.remove(localId);
      if (_sendingIds.isEmpty) isComposerSending = false;
      if (_alive(generation, epoch, channel)) {
        _remember(channel, loaded: true);
        notifyListeners();
      }
    }
  }

  void _resolveDraft({
    required String username,
    required String channel,
    required String next,
  }) {
    final key = _draftKey(username, channel);
    final current = _draftMemory[key] ?? '';
    if (current == next) return;
    _draftMemory[key] = next;
    draftRevision++;
    draftRevisionChannel = channel;
    unawaited(drafts.save(username, channel, next));
  }

  void _replace(
    String localId,
    ChatMessage Function(ChatMessage message) update,
  ) {
    final index = messages.indexWhere((message) => message.localId == localId);
    if (index < 0) return;
    final next = [...messages];
    next[index] = update(next[index]);
    messages = next;
  }

  void saveScrollOffset(String channel, double offset) {
    _scrollOffsets[channel] = offset;
  }

  double? scrollOffsetOf(String channel) => _scrollOffsets[channel];

  bool takeScrollToBottom(String channel) => _scrollToBottom.remove(channel);

  void clearRefreshError() {
    refreshError = null;
  }

  void reset() {
    _generation++;
    channelName = null;
    messages = const [];
    isLoading = false;
    isLoadingOlder = false;
    isRefreshing = false;
    hasMoreOlder = true;
    isComposerSending = false;
    loadError = null;
    olderError = null;
    refreshError = null;
    _history.clear();
    _draftMemory.clear();
    _scrollOffsets.clear();
    _scrollToBottom.clear();
    _sendingIds.clear();
    notifyListeners();
  }

  void _remember(String channel, {required bool loaded}) {
    _history[channel] = _ChannelCache(
      messages: List<ChatMessage>.from(messages),
      hasMoreOlder: hasMoreOlder,
      loaded: loaded,
    );
  }

  bool _alive(int generation, int epoch, String channel) {
    return generation == _generation &&
        epoch == sessionSource.epoch &&
        channelName == channel &&
        sessionSource.isAuthenticated;
  }

  String _draftKey(String username, String channel) => '$username::$channel';
}
