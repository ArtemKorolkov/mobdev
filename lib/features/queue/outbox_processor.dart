import 'dart:async';

import '../../core/app_activity.dart';
import '../../core/logic/outbox_policy.dart';
import '../../core/logic/send_policy.dart';
import '../../core/network/api_exceptions.dart';
import '../../core/network/connectivity_source.dart';
import '../../core/storage/local_store.dart';
import '../../models/chat_message.dart';
import '../../models/outbox_item.dart';
import '../auth/auth_controller.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_repository.dart';

/// Отправляет очередь, пока приложение на переднем плане и есть сеть.
class OutboxProcessor {
  OutboxProcessor({
    required this.session,
    required this.store,
    required this.repository,
    required this.chat,
    required this.activity,
    required this.connectivity,
  });

  final SessionSource session;
  final LocalStore store;
  final ChatRepository repository;
  final ChatController chat;
  final AppActivity activity;
  final ConnectivitySource connectivity;

  final Set<String> _active = {};
  bool _paused = false;

  void pause() {
    _paused = true;
  }

  void resume() {
    _paused = false;
  }

  Future<void> recoverAndKick() async {
    final account = session.session?.username;
    if (account == null) return;
    final recovered = OutboxPolicy.recoverAfterRestart(
      await store.readOutbox(account),
    );
    for (final item in recovered) {
      if (item.status == OutboxStatus.uncertain) {
        await store.upsertOutbox(item);
        chat.applyOutboxItem(item);
      }
    }
    await kick();
  }

  Future<void> kick() async {
    if (_paused || !activity.isActive || !session.isAuthenticated) return;
    if (!connectivity.isOnline) return;
    final account = session.session?.username;
    final token = session.session?.token;
    if (account == null || token == null) return;
    final items = await store.readOutbox(account);
    for (final head in OutboxPolicy.nextQueuedHeads(items)) {
      if (_active.contains(head.channel)) continue;
      unawaited(_send(head, token));
    }
  }

  Future<void> _send(OutboxItem head, String token) async {
    _active.add(head.channel);
    final sending = head.copyWith(
      status: OutboxStatus.sending,
      clearServerId: true,
    );
    try {
      await store.upsertOutbox(sending);
      chat.applyOutboxItem(sending);
      if (!session.isAuthenticated ||
          session.session?.username != head.account) {
        return;
      }
      final serverId = await repository.sendText(
        from: head.author,
        to: head.channel,
        text: head.text,
        token: token,
      );
      if (session.session?.username != head.account) return;
      final confirmed = ChatMessage(
        localId: head.localId,
        sequence: head.sequence,
        serverId: serverId,
        from: head.author,
        to: head.channel,
        body: MessageBody.text(head.text),
        sentAt: head.createdAt,
        status: SendStatus.sent,
      );
      await store.deleteOutbox(head.account, head.localId);
      await store.saveMessages(head.account, head.channel, [confirmed]);
      chat.replaceWithConfirmed(confirmed);
    } catch (error) {
      if (error is ApiException && error.code == ApiErrorCode.unauthorized) {
        await store.upsertOutbox(head.copyWith(status: OutboxStatus.queued));
        chat.applyOutboxItem(head.copyWith(status: OutboxStatus.queued));
        pause();
        await session.handleUnauthorized();
        return;
      }
      final uncertain = SendFailureClassifier.isUncertain(error);
      final failed = head.copyWith(
        status: uncertain ? OutboxStatus.uncertain : OutboxStatus.failed,
      );
      await store.upsertOutbox(failed);
      chat.applyOutboxItem(failed);
    } finally {
      _active.remove(head.channel);
    }
  }
}
