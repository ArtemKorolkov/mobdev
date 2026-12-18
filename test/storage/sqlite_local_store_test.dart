import 'dart:io';

import 'package:channel_messenger/core/cache/cache_policy.dart';
import 'package:channel_messenger/core/storage/sqlite_local_store.dart';
import 'package:channel_messenger/models/chat_message.dart';
import 'package:channel_messenger/models/outbox_item.dart';
import 'package:channel_messenger/models/read_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ChatMessage serverMessage(int id, {String channel = 'news@channel'}) {
  return ChatMessage(
    localId: 'server-$id',
    sequence: id,
    serverId: '$id',
    from: 'anna',
    to: channel,
    body: MessageBody.text('сообщение $id'),
    sentAt: DateTime.utc(2026, 1, 1, 0, id),
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  Future<SqliteLocalStore> open() {
    final path =
        '${Directory.systemTemp.path}${Platform.pathSeparator}lr4_store_${DateTime.now().microsecondsSinceEpoch}.db';
    return SqliteLocalStore.open(
      factory: databaseFactoryFfi,
      path: path,
      policy: const CachePolicy(maxMessagesPerChannel: 2),
    );
  }

  test(
    'список каналов и страницы сообщений переживают повторное чтение',
    () async {
      final store = await open();
      await store.saveChannels('demo', ['news@channel', 'talk@channel']);
      await store.saveMessages('demo', 'news@channel', [
        serverMessage(1),
        serverMessage(2),
      ]);
      await store.saveMessages('demo', 'news@channel', [
        serverMessage(2),
        serverMessage(3),
      ]);

      expect(await store.readChannels('demo'), [
        'news@channel',
        'talk@channel',
      ]);
      expect(
        (await store.readMessages(
          'demo',
          'news@channel',
        )).map((m) => m.serverId),
        ['2', '3'],
      );
      expect(await store.readMessages('boris', 'news@channel'), isEmpty);
    },
  );

  test('прочтение, тихий режим и очередь разделены по аккаунтам', () async {
    final store = await open();
    await store.saveState(
      'demo',
      const ReadState(channel: 'news@channel', unread: 5, baselineId: '10'),
    );
    await store.setMuted('demo', 'news@channel', true);
    await store.rememberNotified('demo', 'news@channel', ['10', '11']);
    await store.upsertOutbox(
      OutboxItem(
        localId: 'local-1',
        account: 'demo',
        channel: 'news@channel',
        author: 'demo',
        text: 'в очереди',
        createdAt: DateTime.utc(2026, 4, 1),
        status: OutboxStatus.queued,
        sequence: 1,
      ),
    );

    expect((await store.readState('demo', 'news@channel')).unread, 5);
    expect(await store.isMuted('demo', 'news@channel'), isTrue);
    expect(await store.isMuted('boris', 'news@channel'), isFalse);
    expect(await store.notifiedIds('demo', 'news@channel'), {'10', '11'});
    expect((await store.readOutbox('demo')).single.text, 'в очереди');

    await store.deleteAccount('demo');
    expect(await store.readChannels('demo'), isEmpty);
    expect((await store.readOutbox('demo')), isEmpty);
    expect(await store.readMessages('demo', 'news@channel'), isEmpty);
    expect((await store.readState('demo', 'news@channel')).unread, 5);
    expect(await store.isMuted('demo', 'news@channel'), isTrue);
    expect(await store.notifiedIds('demo', 'news@channel'), {'10', '11'});
  });
}
