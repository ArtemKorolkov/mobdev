import 'dart:io';

import 'package:channel_messenger/core/app_activity.dart';
import 'package:channel_messenger/core/network/connectivity_source.dart';
import 'package:channel_messenger/core/storage/sqlite_local_store.dart';
import 'package:channel_messenger/core/sync/channel_sync_gate.dart';
import 'package:channel_messenger/features/channels/channels_controller.dart';
import 'package:channel_messenger/features/channels/channels_repository.dart';
import 'package:channel_messenger/features/chat/chat_controller.dart';
import 'package:channel_messenger/features/chat/chat_repository.dart';
import 'package:channel_messenger/features/notifications/local_notifier.dart';
import 'package:channel_messenger/features/notifications/message_poller.dart';
import 'package:channel_messenger/features/notifications/notification_payload.dart';
import 'package:channel_messenger/models/chat_message.dart';
import 'package:channel_messenger/models/user_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fakes.dart';

class _ScriptedChat implements ChatRepository {
  List<ChatMessage> page = const [];

  @override
  Future<List<ChatMessage>> fetchMessages({
    required String channel,
    required int limit,
    String? lastKnownId,
    required bool reverse,
    String? token,
  }) async {
    return page;
  }

  @override
  Future<String> sendText({
    required String from,
    required String to,
    required String text,
    required String token,
  }) async {
    return '1';
  }
}

class _Channels implements ChannelsRepository {
  @override
  Future<List<String>> fetchChannels({String? token}) async => ['news@channel'];
}

class _Notifier implements LocalNotifier {
  int shown = 0;
  String? lastChannel;

  @override
  Future<void> cancelAll() async {}

  @override
  Future<NotificationLaunch?> launchDetails() async => null;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> showDigest({
    required String account,
    required String channel,
    required int count,
    String? messageId,
  }) async {
    shown++;
    lastChannel = channel;
  }
}

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'вход другим аккаунтом видит чужое сообщение, тихий режим переживает выход',
    () async {
      final path =
          '${Directory.systemTemp.path}${Platform.pathSeparator}lr4_sync_${DateTime.now().microsecondsSinceEpoch}.db';
      final store = await SqliteLocalStore.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      await store.saveChannels('boris', ['news@channel']);
      await store.setMuted('boris', 'news@channel', true);
      await store.deleteAccount('boris');
      expect(await store.isMuted('boris', 'news@channel'), isTrue);

      final session = FakeSession()
        ..current = const UserSession(username: 'boris', token: 'token');
      final repository = _ScriptedChat()
        ..page = [
          ChatMessage(
            localId: 'server-15',
            sequence: 15,
            serverId: '15',
            from: 'artem2006123',
            to: 'news@channel',
            body: const MessageBody.text('привет от другого аккаунта'),
          ),
        ];
      final channels = ChannelsController(
        repository: _Channels(),
        sessionSource: session,
        store: store,
      )..channels = ['news@channel'];
      final chat = ChatController(
        repository: repository,
        drafts: MemoryDraftStorage(),
        sessionSource: session,
        store: store,
      );
      final notifier = _Notifier();
      final poller = MessagePoller(
        session: session,
        store: store,
        repository: repository,
        chat: chat,
        channels: channels,
        notifier: notifier,
        activity: AppActivity(),
        connectivity: FixedConnectivity(true),
        gate: ChannelSyncGate(),
      );

      await poller.check();

      expect(channels.unread['news@channel'], 1);
      expect(notifier.shown, 0);
      expect(notifier.lastChannel, isNull);

      await store.setMuted('boris', 'news@channel', false);
      repository.page = [
        ChatMessage(
          localId: 'server-16',
          sequence: 16,
          serverId: '16',
          from: 'artem2006123',
          to: 'news@channel',
          body: const MessageBody.text('ещё одно'),
        ),
      ];
      await poller.check();

      expect(channels.unread['news@channel'], 2);
      expect(notifier.shown, 1);
      expect(notifier.lastChannel, 'news@channel');
    },
  );
}
