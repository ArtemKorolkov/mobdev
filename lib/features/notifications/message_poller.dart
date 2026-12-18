import 'dart:async';

import '../../core/app_activity.dart';
import '../../core/config/app_config.dart';
import '../../core/logic/message_merger.dart';
import '../../core/logic/notification_policy.dart';
import '../../core/logic/unread_policy.dart';
import '../../core/network/api_exceptions.dart';
import '../../core/network/connectivity_source.dart';
import '../../core/storage/local_store.dart';
import '../../core/sync/channel_sync_gate.dart';
import '../../models/read_state.dart';
import '../auth/auth_controller.dart';
import '../channels/channels_controller.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_repository.dart';
import 'local_notifier.dart';

/// Периодически спрашивает сервер о новых сообщениях, пока приложение активно.
class MessagePoller {
  MessagePoller({
    required this.session,
    required this.store,
    required this.repository,
    required this.chat,
    required this.channels,
    required this.notifier,
    required this.activity,
    required this.connectivity,
    required this.gate,
    this.interval = const Duration(seconds: 30),
    this.pageSize = AppConfig.pageSize,
    this.latestCursor = AppConfig.latestMessageCursor,
  });

  final SessionSource session;
  final LocalStore store;
  final ChatRepository repository;
  final ChatController chat;
  final ChannelsController channels;
  final LocalNotifier notifier;
  final AppActivity activity;
  final ConnectivitySource connectivity;
  final ChannelSyncGate gate;
  final Duration interval;
  final int pageSize;
  final String latestCursor;

  Timer? _timer;
  bool notificationsAllowed = true;

  void start() {
    _timer?.cancel();
    if (!activity.isActive) return;
    _timer = Timer.periodic(interval, (_) => unawaited(check()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> check() async {
    if (!activity.isActive ||
        !session.isAuthenticated ||
        !connectivity.isOnline) {
      return;
    }
    final account = session.session?.username;
    final token = session.session?.token;
    if (account == null || token == null) return;
    final names = {...await store.readChannels(account), ...channels.channels};
    await Future.wait(names.map((name) => _checkChannel(account, token, name)));
  }

  Future<void> _checkChannel(
    String account,
    String token,
    String channel,
  ) async {
    if (!gate.tryAcquire('history:$channel')) return;
    try {
      final cached = await store.readMessages(account, channel);
      final state = await store.readState(account, channel);
      final newest = MessageMerger.newestServerId(cached);
      final cursor = _laterId(state.baselineId, newest);
      final firstLoad = cursor == null;
      final incoming = await repository.fetchMessages(
        channel: channel,
        limit: pageSize,
        lastKnownId: cursor ?? latestCursor,
        reverse: firstLoad,
        token: token,
      );
      if (!_sameAccount(account)) return;
      final known = cached
          .map((message) => message.serverId)
          .whereType<String>()
          .toSet();
      final fresh = [
        for (final message in incoming)
          if (message.serverId != null && !known.contains(message.serverId))
            message,
      ];
      await store.saveMessages(account, channel, incoming);
      final already = await store.notifiedIds(account, channel);
      final muted = await store.isMuted(account, channel);
      final open = chat.channelName == channel;
      final atBottom = open && chat.isAtBottom(channel);
      final decision = NotificationPolicy.decide(
        fresh: fresh,
        self: account,
        channelOpen: open,
        muted: muted,
        // Первая страница тоже уведомляет о чужих сообщениях: иначе вход
        // другим аккаунтом не покажет сообщение, отправленное до входа.
        // Старые страницы сюда не попадают. Уже показанные id отсекаются.
        baselineEstablished: true,
        alreadyNotified: already,
      );
      final markRead = UnreadPolicy.shouldMarkRead(
        channelOpen: open,
        atBottom: atBottom,
      );
      final unread = UnreadPolicy.nextCount(
        current: state.unread,
        fresh: fresh,
        self: account,
        markRead: markRead,
      );
      final newestAfter = MessageMerger.newestServerId([
        ...cached,
        ...incoming,
      ]);
      await store.saveState(
        account,
        ReadState(
          channel: channel,
          unread: unread,
          lastReadId: markRead ? newestAfter : state.lastReadId,
          baselineId: state.baselineId ?? newestAfter,
        ),
      );
      channels.applyUnread(channel, unread);
      chat.ingestServerMessages(channel, incoming, scrollIfAtBottom: markRead);
      var shown = !decision.show;
      if (decision.show && notificationsAllowed) {
        await notifier.showDigest(
          account: account,
          channel: channel,
          count: decision.count,
          messageId: decision.newestId,
        );
        shown = true;
      }
      if (shown || muted || open) {
        await store.rememberNotified(
          account,
          channel,
          decision.idsToRemember,
        );
      }
    } on ApiException catch (error) {
      if (error.code == ApiErrorCode.unauthorized) {
        await session.handleUnauthorized();
      }
    } catch (_) {
      // Ошибка проверки не стирает кэш. Следующий цикл попробует снова.
    } finally {
      gate.release('history:$channel');
    }
  }

  bool _sameAccount(String account) {
    return session.isAuthenticated && session.session?.username == account;
  }

  static String? _laterId(String? left, String? right) {
    final leftValue = int.tryParse(left ?? '');
    final rightValue = int.tryParse(right ?? '');
    if (leftValue == null) return rightValue == null ? null : right;
    if (rightValue == null) return left;
    return leftValue >= rightValue ? left : right;
  }
}
