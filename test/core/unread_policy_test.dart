import 'package:channel_messenger/core/logic/unread_policy.dart';
import 'package:channel_messenger/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

ChatMessage message(int id, String from) {
  return ChatMessage(
    localId: 'server-$id',
    sequence: id,
    serverId: '$id',
    from: from,
    to: 'news@channel',
    body: MessageBody.text('текст $id'),
  );
}

void main() {
  test('счётчик растёт только из-за чужих новых сообщений', () {
    final count = UnreadPolicy.nextCount(
      current: 1,
      fresh: [message(2, 'anna'), message(3, 'demo')],
      self: 'demo',
      markRead: false,
    );
    expect(count, 2);
  });

  test('конец истории сбрасывает счётчик', () {
    final count = UnreadPolicy.nextCount(
      current: 4,
      fresh: [message(8, 'anna')],
      self: 'demo',
      markRead: true,
    );
    expect(count, 0);
    expect(
      UnreadPolicy.shouldMarkRead(channelOpen: true, atBottom: true),
      isTrue,
    );
    expect(
      UnreadPolicy.shouldMarkRead(channelOpen: true, atBottom: false),
      isFalse,
    );
  });
}
