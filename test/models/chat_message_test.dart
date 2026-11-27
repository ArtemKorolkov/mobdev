import 'package:channel_messenger/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('разбирает текстовое сообщение сервера', () {
    final message = ChatMessage.fromJson({
      'id': 3,
      'from': 'curl',
      'to': '1@channel',
      'data': {
        'Text': {'text': 'hello there'},
      },
      'time': 1665413035600,
    });

    expect(message.serverId, '3');
    expect(message.from, 'curl');
    expect(message.to, '1@channel');
    expect(message.body.kind, MessageKind.text);
    expect(message.body.text, 'hello there');
    expect(message.sentAt, isNotNull);
    expect(message.status, SendStatus.sent);
  });

  test('разбирает сообщение с изображением', () {
    final message = ChatMessage.fromJson({
      'id': 2,
      'from': 'tool',
      'to': '1@channel',
      'data': {
        'Image': {'link': 'tool/tmp/scala-spiral.png'},
      },
      'time': 1665412956487,
    });

    expect(message.serverId, '2');
    expect(message.body.kind, MessageKind.image);
    expect(message.body.imageLink, 'tool/tmp/scala-spiral.png');
  });

  test('неподдерживаемые данные не роняют разбор', () {
    final message = ChatMessage.fromJson({
      'id': '9',
      'from': 'a',
      'data': {'Other': 'x'},
    });
    expect(message.body.kind, MessageKind.unsupported);
    expect(message.serverId, '9');
  });
}
