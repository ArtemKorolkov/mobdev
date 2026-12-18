import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../core/logic/message_merger.dart';
import '../../core/logic/send_policy.dart';
import '../../core/logic/unread_policy.dart';
import '../../core/network/api_exceptions.dart';
import '../../core/network/connectivity_source.dart';
import '../../core/storage/draft_storage.dart';
import '../../core/storage/local_store.dart';
import '../../core/sync/channel_sync_gate.dart';
import '../../models/chat_message.dart';
import '../../models/outbox_item.dart';
import '../../models/read_state.dart';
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

/// История открытого канала, отправка, черновики, кэш и очередь.
///
/// Без [store] контроллер работает как в лабораторной № 3: сеть только по
/// действию пользователя, повторный [openChannel] уже загруженного канала
/// не ходит в сеть.
class ChatController extends ChangeNotifier {
  ChatController({
    required this.repository,
    required this.drafts,
    required this.sessionSource,
    this.store,
    this.connectivity,
    this.syncGate,
    this.onQueueChanged,
    this.onUnreadChanged,
    this.pageSize = AppConfig.pageSize,
    this.latestCursor = AppConfig.latestMessageCursor,
  });

  final ChatRepository repository;
  final DraftStorage drafts;
  final SessionSource sessionSource;
  final LocalStore? store;
  final ConnectivitySource? connectivity;
  final ChannelSyncGate? syncGate;
  Future<void> Function()? onQueueChanged;
  final void Function(String channel, int unread)? onUnreadChanged;
  final int pageSize;
  final String latestCursor;

  String? channelName;
  List<ChatMessage> messages = const [];
  bool isLoading = false;
  bool isLoadingOlder = false;
  bool isRefreshing = false;
  bool hasMoreOlder = true;
  bool isComposerSending = false;
  bool viewingSaved = false;
  bool notLoadedOffline = false;
  int pendingNew = 0;
  ApiErrorCode? loadError;
  ApiErrorCode? olderError;
  ApiErrorCode? refreshError;
  int draftRevision = 0;
  String? draftRevisionChannel;

  final Map<String, _ChannelCache> _history = {};
  final Map<String, String> _draftMemory = {};
  final Map<String, double> _scrollOffsets = {};
  final Map<String, bool> _atBottom = {};
  final Set<String> _scrollToBottom = {};
  final Set<String> _sendingIds = {};
  int _generation = 0;
  int _sequence = 0;

  bool get _online => connectivity?.isOnline ?? true;

  bool isAtBottom(String channel) => _atBottom[channel] ?? true;

  void setNearBottom(String channel, bool value) {
    final previous = _atBottom[channel] ?? true;
    _atBottom[channel] = value;
    if (value && !previous && channelName == channel) {
      unawaited(markRead());
    }
  }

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

  Future<void> openChannel(String name, {bool force = false}) async {
    final cached = _history[name];
    if (!force &&
        channelName == name &&
        cached != null &&
        cached.loaded &&
        !isLoading) {
      return;
    }
    _generation++;
    channelName = name;
    olderError = null;
    refreshError = null;
    pendingNew = 0;
    notLoadedOffline = false;
    if (!force && cached != null && cached.loaded) {
      messages = List<ChatMessage>.from(cached.messages);
      hasMoreOlder = cached.hasMoreOlder;
      loadError = null;
      isLoading = false;
      viewingSaved = false;
      notifyListeners();
      return;
    }
    final generation = _generation;
    final epoch = sessionSource.epoch;
    final account = sessionSource.session?.username;
    var showedCache = false;
    if (store != null && account != null) {
      final stored = await _storedMessages(account, name);
      if (!_alive(generation, epoch, name)) return;
      if (stored.isNotEmpty) {
        messages = stored;
        hasMoreOlder =
            stored.where((message) => message.serverId != null).length >=
            pageSize;
        loadError = null;
        viewingSaved = true;
        showedCache = true;
        isLoading = false;
        _atBottom[name] = _atBottom[name] ?? true;
        _remember(name, loaded: true);
        notifyListeners();
      }
    }
    if (!showedCache && !_online) {
      messages = const [];
      notLoadedOffline = true;
      loadError = null;
      isLoading = false;
      viewingSaved = false;
      _remember(name, loaded: true);
      notifyListeners();
      return;
    }
    if (!_online) return;
    final gateKey = 'history:$name';
    if (syncGate != null && !syncGate!.tryAcquire(gateKey)) return;
    if (!showedCache) {
      isLoading = true;
      loadError = null;
      messages = const [];
      hasMoreOlder = true;
      notifyListeners();
    } else {
      isRefreshing = true;
      notifyListeners();
    }
    try {
      final page = await repository.fetchMessages(
        channel: name,
        limit: pageSize,
        lastKnownId: latestCursor,
        reverse: true,
        token: sessionSource.session?.token,
      );
      if (!_alive(generation, epoch, name)) return;
      messages = MessageMerger.merge(messages, page);
      hasMoreOlder = page.length >= pageSize;
      loadError = null;
      viewingSaved = false;
      notLoadedOffline = false;
      _scrollToBottom.add(name);
      _atBottom[name] = true;
      _remember(name, loaded: true);
      await _persistServerMessages(name, messages);
      await _touchBaseline(name, messages, markReadNow: true);
    } on ApiException catch (error) {
      if (!_alive(generation, epoch, name)) return;
      if (error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return;
      }
      if (messages.isEmpty) {
        loadError = error.code;
      } else {
        viewingSaved = true;
        refreshError = error.code;
      }
    } catch (_) {
      if (!_alive(generation, epoch, name)) return;
      if (messages.isEmpty) {
        loadError = ApiErrorCode.unknown;
      } else {
        viewingSaved = true;
        refreshError = ApiErrorCode.unknown;
      }
    } finally {
      syncGate?.release(gateKey);
      if (_alive(generation, epoch, name)) {
        isLoading = false;
        isRefreshing = false;
        notifyListeners();
      }
    }
  }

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
      await _persistServerMessages(name, page);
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
    if (!_online) {
      viewingSaved = messages.isNotEmpty;
      refreshError = ApiErrorCode.network;
      notifyListeners();
      return;
    }
    final gateKey = 'history:$name';
    if (syncGate != null && !syncGate!.tryAcquire(gateKey)) return;
    isRefreshing = true;
    refreshError = null;
    notifyListeners();
    final generation = _generation;
    final epoch = sessionSource.epoch;
    try {
      final incoming = await _fetchRefreshPage(name, generation, epoch);
      if (!_alive(generation, epoch, name)) return;
      ingestServerMessages(name, incoming, scrollIfAtBottom: isAtBottom(name));
      viewingSaved = false;
      await _persistServerMessages(name, incoming);
      await _touchBaseline(
        name,
        messages,
        markReadNow: isAtBottom(name),
        incoming: incoming,
      );
    } on ApiException catch (error) {
      if (!_alive(generation, epoch, name)) return;
      if (error.code == ApiErrorCode.unauthorized) {
        await sessionSource.handleUnauthorized();
        return;
      }
      refreshError = error.code;
      viewingSaved = messages.isNotEmpty;
    } catch (_) {
      if (!_alive(generation, epoch, name)) return;
      refreshError = ApiErrorCode.unknown;
      viewingSaved = messages.isNotEmpty;
    } finally {
      syncGate?.release(gateKey);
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

  bool startSend(String rawText) {
    final name = channelName;
    final current = sessionSource.session;
    final text = rawText.trim();
    if (name == null || current == null) return false;
    if (text.isEmpty || isComposerSending) return false;
    if (store != null) return _enqueue(name, current.username, text);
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

  bool _enqueue(String channel, String username, String text) {
    final localId =
        'local-${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
    final item = OutboxItem(
      localId: localId,
      account: username,
      channel: channel,
      author: username,
      text: text,
      createdAt: DateTime.now(),
      status: OutboxStatus.queued,
      sequence: _sequence,
    );
    applyOutboxItem(item);
    _scrollToBottom.add(channel);
    unawaited(_storeAndKick(item));
    return true;
  }

  Future<void> _storeAndKick(OutboxItem item) async {
    await store?.upsertOutbox(item);
    await onQueueChanged?.call();
  }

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
    final current = sessionSource.session;
    final name = channelName;
    if (current == null || name == null) return false;
    if (store != null) {
      final item = OutboxItem(
        localId: localId,
        account: current.username,
        channel: message.to.isEmpty ? name : message.to,
        author: message.from,
        text: message.body.text,
        createdAt: message.sentAt ?? DateTime.now(),
        status: OutboxStatus.queued,
        sequence: message.sequence,
      );
      applyOutboxItem(item);
      unawaited(_storeAndKick(item));
      return true;
    }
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

  bool editQueued(String localId, String rawText) {
    final text = rawText.trim();
    if (text.isEmpty || store == null) return false;
    final message = _find(localId);
    final account = sessionSource.session?.username;
    if (message == null ||
        account == null ||
        message.status != SendStatus.queued) {
      return false;
    }
    final item = _itemFrom(message, account).copyWith(text: text);
    applyOutboxItem(item);
    unawaited(store!.upsertOutbox(item));
    return true;
  }

  bool deleteQueued(String localId) {
    if (store == null) return false;
    final message = _find(localId);
    final account = sessionSource.session?.username;
    if (message == null || account == null) return false;
    if (message.status != SendStatus.queued &&
        message.status != SendStatus.unconfirmed &&
        message.status != SendStatus.failed) {
      return false;
    }
    messages = messages.where((item) => item.localId != localId).toList();
    final name = message.to;
    if (channelName == name) _remember(name, loaded: true);
    notifyListeners();
    unawaited(store!.deleteOutbox(account, localId));
    unawaited(onQueueChanged?.call());
    return true;
  }

  void ingestServerMessages(
    String channel,
    List<ChatMessage> incoming, {
    required bool scrollIfAtBottom,
  }) {
    final known = _messagesOf(channel)
        .map((message) => message.serverId)
        .whereType<String>()
        .toSet();
    final fresh = [
      for (final message in incoming)
        if (message.serverId != null && !known.contains(message.serverId))
          message,
    ];
    final merged = MessageMerger.merge(_messagesOf(channel), incoming);
    if (channelName == channel) {
      messages = merged;
      if (scrollIfAtBottom) {
        pendingNew = 0;
        _scrollToBottom.add(channel);
      } else {
        final self = sessionSource.session?.username;
        pendingNew += fresh.where((message) => message.from != self).length;
      }
      _remember(channel, loaded: true);
      notifyListeners();
      return;
    }
    final cached = _history[channel];
    if (cached != null) {
      cached.messages = merged;
    }
  }

  void applyOutboxItem(OutboxItem item) {
    _upsert(item.channel, _messageFromOutbox(item));
  }

  void replaceWithConfirmed(ChatMessage confirmed) {
    _upsert(confirmed.to, confirmed);
  }

  Future<void> markRead() async {
    final name = channelName;
    final account = sessionSource.session?.username;
    if (name == null) return;
    pendingNew = 0;
    final newest = MessageMerger.newestServerId(messages);
    if (store != null && account != null) {
      final state = await store!.readState(account, name);
      await store!.saveState(
        account,
        state.copyWith(
          unread: 0,
          lastReadId: newest,
          baselineId: state.baselineId ?? newest,
        ),
      );
    }
    onUnreadChanged?.call(name, 0);
    notifyListeners();
  }

  Future<void> jumpToLatest() async {
    final name = channelName;
    if (name == null) return;
    _atBottom[name] = true;
    _scrollToBottom.add(name);
    await markRead();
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

  void _upsert(String channel, ChatMessage message) {
    final current = channelName == channel
        ? messages
        : (_history[channel]?.messages ?? const <ChatMessage>[]);
    final next = [
      for (final item in current)
        if (item.localId != message.localId &&
            (message.serverId == null || item.serverId != message.serverId))
          item,
    ];
    next.add(message);
    next.sort(ChatMessage.compare);
    if (channelName == channel) {
      messages = next;
      _remember(channel, loaded: _history[channel]?.loaded ?? true);
      notifyListeners();
    } else if (_history[channel] != null) {
      _history[channel]!.messages = next;
    }
  }

  List<ChatMessage> _messagesOf(String channel) {
    if (channelName == channel) return messages;
    return _history[channel]?.messages ?? const [];
  }

  ChatMessage? _find(String localId) {
    for (final message in messages) {
      if (message.localId == localId) return message;
    }
    return null;
  }

  Future<List<ChatMessage>> _storedMessages(
    String account,
    String channel,
  ) async {
    final stored = await store!.readMessages(account, channel);
    final queued = (await store!.readOutbox(account))
        .where((item) => item.channel == channel)
        .map(_messageFromOutbox);
    return MessageMerger.merge([...stored, ...queued], const []);
  }

  Future<void> _persistServerMessages(
    String channel,
    List<ChatMessage> page,
  ) async {
    final account = sessionSource.session?.username;
    if (store == null || account == null) return;
    await store!.saveMessages(account, channel, page);
  }

  Future<void> _touchBaseline(
    String channel,
    List<ChatMessage> page, {
    required bool markReadNow,
    List<ChatMessage> incoming = const [],
  }) async {
    final account = sessionSource.session?.username;
    if (store == null || account == null) return;
    final state = await store!.readState(account, channel);
    final newest = MessageMerger.newestServerId(page);
    final unread = UnreadPolicy.nextCount(
      current: state.unread,
      fresh: incoming.isEmpty ? page : incoming,
      self: account,
      markRead: markReadNow,
    );
    await store!.saveState(
      account,
      ReadState(
        channel: channel,
        unread: markReadNow ? 0 : unread,
        lastReadId: markReadNow ? newest : state.lastReadId,
        baselineId: state.baselineId ?? newest,
      ),
    );
    final seen = (incoming.isEmpty ? page : incoming)
        .map((message) => message.serverId)
        .whereType<String>()
        .toList();
    await store!.rememberNotified(account, channel, seen);
    onUnreadChanged?.call(channel, markReadNow ? 0 : unread);
  }

  ChatMessage _messageFromOutbox(OutboxItem item) {
    return ChatMessage(
      localId: item.localId,
      sequence: item.sequence,
      serverId: item.serverId,
      from: item.author,
      to: item.channel,
      body: MessageBody.text(item.text),
      sentAt: item.createdAt,
      status: switch (item.status) {
        OutboxStatus.queued => SendStatus.queued,
        OutboxStatus.sending => SendStatus.sending,
        OutboxStatus.uncertain => SendStatus.unconfirmed,
        OutboxStatus.failed => SendStatus.failed,
      },
      uncertain: item.status == OutboxStatus.uncertain,
    );
  }

  OutboxItem _itemFrom(ChatMessage message, String account) {
    return OutboxItem(
      localId: message.localId,
      account: account,
      channel: message.to,
      author: message.from,
      text: message.body.text,
      createdAt: message.sentAt ?? DateTime.now(),
      status: switch (message.status) {
        SendStatus.queued => OutboxStatus.queued,
        SendStatus.sending => OutboxStatus.sending,
        SendStatus.unconfirmed => OutboxStatus.uncertain,
        SendStatus.failed => OutboxStatus.failed,
        SendStatus.sent => OutboxStatus.queued,
      },
      serverId: message.serverId,
      sequence: message.sequence,
    );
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
    viewingSaved = false;
    notLoadedOffline = false;
    pendingNew = 0;
    loadError = null;
    olderError = null;
    refreshError = null;
    _history.clear();
    _draftMemory.clear();
    _scrollOffsets.clear();
    _atBottom.clear();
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
