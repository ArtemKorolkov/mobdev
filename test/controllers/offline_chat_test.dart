import 'dart:io';

import 'package:channel_messenger/core/app_activity.dart';
import 'package:channel_messenger/core/network/connectivity_source.dart';
import 'package:channel_messenger/core/storage/sqlite_local_store.dart';
import 'package:channel_messenger/features/chat/chat_controller.dart';
import 'package:channel_messenger/features/queue/outbox_processor.dart';
import 'package:channel_messenger/models/chat_message.dart';
import 'package:channel_messenger/models/outbox_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fakes.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  Future<SqliteLocalStore> openStore() {
    final path =
        '${Directory.systemTemp.path}${Platform.pathSeparator}lr4_${DateTime.now().microsecondsSinceEpoch}.db';
    return SqliteLocalStore.open(factory: databaseFactoryFfi, path: path);
  }

  test(
    'без сети показывается кэш, а пустой чат не притворяется пустым',
    () async {
      final store = await openStore();
      await store.saveMessages('demo', 'a@channel', [
        ChatMessage(
          localId: 'server-4',
          sequence: 4,
          serverId: '4',
          from: 'anna',
          to: 'a@channel',
          body: const MessageBody.text('сохранённое'),
        ),
      ]);
      final connectivity = FixedConnectivity(false);
      final controller = ChatController(
        repository: FakeChatRepository(),
        drafts: MemoryDraftStorage(),
        sessionSource: FakeSession(),
        store: store,
        connectivity: connectivity,
      );

      await controller.openChannel('a@channel');
      expect(controller.messages.single.body.text, 'сохранённое');
      expect(controller.viewingSaved, isTrue);
      expect(controller.repository, isA<FakeChatRepository>());
      expect((controller.repository as FakeChatRepository).fetches, isEmpty);

      await controller.openChannel('empty@channel');
      expect(controller.notLoadedOffline, isTrue);
      expect(controller.messages, isEmpty);
    },
  );

  test(
    'сообщение без интернета остаётся в очереди после перезапуска',
    () async {
      final store = await openStore();
      var kicks = 0;
      final controller = ChatController(
        repository: FakeChatRepository(),
        drafts: MemoryDraftStorage(),
        sessionSource: FakeSession(),
        store: store,
        connectivity: FixedConnectivity(false),
        onQueueChanged: () async => kicks++,
      );
      final opening = controller.openChannel('a@channel');
      await opening;

      expect(controller.startSend('черновик очереди'), isTrue);
      expect(controller.messages.single.status, SendStatus.queued);
      for (var i = 0; i < 30 && kicks == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(kicks, 1);
      expect((await store.readOutbox('demo')).single.text, 'черновик очереди');

      final restarted = ChatController(
        repository: FakeChatRepository(),
        drafts: MemoryDraftStorage(),
        sessionSource: FakeSession(),
        store: store,
        connectivity: FixedConnectivity(false),
      );
      await restarted.openChannel('a@channel');
      expect(restarted.messages.single.status, SendStatus.queued);
      expect(restarted.messages.single.body.text, 'черновик очереди');
    },
  );

  test('незавершённая отправка не повторяется сама', () async {
    final store = await openStore();
    await store.upsertOutbox(
      OutboxItem(
        localId: 'local-1',
        account: 'demo',
        channel: 'a@channel',
        author: 'demo',
        text: 'могло дойти',
        createdAt: DateTime.utc(2026, 5, 1),
        status: OutboxStatus.sending,
        sequence: 1,
      ),
    );
    final repository = FakeChatRepository();
    final session = FakeSession();
    final controller = ChatController(
      repository: repository,
      drafts: MemoryDraftStorage(),
      sessionSource: session,
      store: store,
      connectivity: FixedConnectivity(true),
    );
    final processor = OutboxProcessor(
      session: session,
      store: store,
      repository: repository,
      chat: controller,
      activity: AppActivity(),
      connectivity: FixedConnectivity(true),
    );

    await processor.recoverAndKick();

    expect(
      (await store.readOutbox('demo')).single.status,
      OutboxStatus.uncertain,
    );
    expect(repository.sendCount, 0);
    final opening = controller.openChannel('a@channel');
    while (repository.fetches.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    repository.fetches.single.complete(const []);
    await opening;
    expect(controller.messages.single.status, SendStatus.unconfirmed);
    expect(controller.retry('local-1', confirmed: false), isFalse);
    expect(repository.sendCount, 0);
  });
}
