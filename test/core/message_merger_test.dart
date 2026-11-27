import 'package:channel_messenger/core/logic/message_merger.dart';
import 'package:channel_messenger/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

ChatMessage server(int id, {String text = 't'}) {
  return ChatMessage(
    localId: 'server-$id',
    sequence: id,
    serverId: '$id',
    from: 'a',
    to: 'c@channel',
    body: MessageBody.text('$text $id'),
  );
}

void main() {
  test('пагинация склеивает страницы без дубликатов и в порядке id', () {
    final latest = [server(30), server(28), server(29)];
    final older = [server(27), server(28), server(26)];
    final merged = MessageMerger.merge(latest, older);

    expect(merged.map((m) => m.serverId).toList(), [
      '26',
      '27',
      '28',
      '29',
      '30',
    ]);
    expect(merged.where((m) => m.serverId == '28').length, 1);
  });

  test('обновление не создаёт вторую копию уже известного id', () {
    final existing = [
      server(1),
      ChatMessage(
        localId: 'local-1',
        sequence: 99,
        from: 'me',
        to: 'c@channel',
        body: const MessageBody.text('ещё не отправлено'),
        status: SendStatus.sending,
      ),
    ];
    final incoming = [server(1, text: 'обновлено'), server(2)];
    final merged = MessageMerger.merge(existing, incoming);

    expect(merged.map((m) => m.serverId ?? m.localId).toList(), [
      '1',
      '2',
      'local-1',
    ]);
    expect(merged.first.body.text, 'обновлено 1');
    expect(merged.last.status, SendStatus.sending);
  });

  test('самый старый и новый id считаются по числу, а не по строке', () {
    final messages = [server(9), server(10), server(8)];
    expect(MessageMerger.oldestServerId(messages), '8');
    expect(MessageMerger.newestServerId(messages), '10');
  });
}
