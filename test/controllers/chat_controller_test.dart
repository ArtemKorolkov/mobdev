import 'package:channel_messenger/core/network/api_exceptions.dart';
import 'package:channel_messenger/features/chat/chat_controller.dart';
import 'package:channel_messenger/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

ChatMessage serverMessage(int id) {
  return ChatMessage(
    localId: 'server-$id',
    sequence: id,
    serverId: '$id',
    from: 'anna',
    to: 'a@channel',
    body: MessageBody.text('сообщение $id'),
  );
}

void main() {
  test('повторное открытие канала не запрашивает сеть снова', () async {
    final repository = FakeChatRepository();
    final controller = ChatController(
      repository: repository,
      drafts: MemoryDraftStorage(),
      sessionSource: FakeSession(),
    );

    final opening = controller.openChannel('a@channel');
    repository.fetches.single.complete([serverMessage(2), serverMessage(1)]);
    await opening;
    await controller.openChannel('a@channel');

    expect(repository.fetches, hasLength(1));
    expect(controller.messages.map((m) => m.serverId), ['1', '2']);
  });

  test('ответ старого канала не подменяет текущий', () async {
    final repository = FakeChatRepository();
    final controller = ChatController(
      repository: repository,
      drafts: MemoryDraftStorage(),
      sessionSource: FakeSession(),
    );

    final first = controller.openChannel('a@channel');
    final second = controller.openChannel('b@channel');
    repository.fetches[0].complete([
      serverMessage(1).copyWith(body: const MessageBody.text('из A')),
    ]);
    repository.fetches[1].complete([
      ChatMessage(
        localId: 'server-9',
        sequence: 9,
        serverId: '9',
        from: 'boris',
        to: 'b@channel',
        body: const MessageBody.text('из B'),
      ),
    ]);
    await Future.wait([first, second]);

    expect(controller.channelName, 'b@channel');
    expect(controller.messages.single.body.text, 'из B');
  });

  test(
    'старые страницы добавляются без дубликатов, ошибка не стирает историю',
    () async {
      final repository = FakeChatRepository();
      final controller = ChatController(
        repository: repository,
        drafts: MemoryDraftStorage(),
        sessionSource: FakeSession(),
        pageSize: 2,
      );
      final opening = controller.openChannel('a@channel');
      repository.fetches.single.complete([serverMessage(4), serverMessage(3)]);
      await opening;

      final older = controller.loadOlder();
      repository.fetches[1].complete([serverMessage(2), serverMessage(3)]);
      expect(await older, isTrue);
      expect(controller.messages.map((m) => m.serverId), ['2', '3', '4']);

      final failed = controller.loadOlder();
      repository.fetches[2].completeError(
        const ApiException(code: ApiErrorCode.network),
      );
      expect(await failed, isFalse);
      expect(controller.messages.map((m) => m.serverId), ['2', '3', '4']);
      expect(controller.olderError, ApiErrorCode.network);
    },
  );

  test(
    'успешная отправка обновляет ту же карточку и сохраняет новый текст',
    () async {
      final repository = FakeChatRepository();
      final drafts = MemoryDraftStorage();
      final controller = ChatController(
        repository: repository,
        drafts: drafts,
        sessionSource: FakeSession(),
      );
      final opening = controller.openChannel('a@channel');
      repository.fetches.single.complete(const []);
      await opening;
      controller.updateDraft('demo', 'a@channel', 'Привет');

      expect(controller.startSend('Привет'), isTrue);
      controller.updateDraft('demo', 'a@channel', 'Как дела?');
      repository.sends.single.complete('55');
      await Future<void>.delayed(Duration.zero);

      expect(repository.sendCount, 1);
      expect(controller.messages, hasLength(1));
      expect(controller.messages.single.serverId, '55');
      expect(controller.messages.single.status, SendStatus.sent);
      expect(controller.draftFor('demo', 'a@channel'), 'Как дела?');
      expect(await drafts.read('demo', 'a@channel'), 'Как дела?');
    },
  );

  test(
    'неопределённый запрос не повторяется сам и без подтверждения',
    () async {
      final repository = FakeChatRepository()
        ..sendError = const ApiException(
          code: ApiErrorCode.network,
          uncertain: true,
        );
      final controller = ChatController(
        repository: repository,
        drafts: MemoryDraftStorage(),
        sessionSource: FakeSession(),
      );
      final opening = controller.openChannel('a@channel');
      repository.fetches.single.complete(const []);
      await opening;

      expect(controller.startSend('Привет'), isTrue);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(repository.sendCount, 1);
      expect(controller.messages.single.status, SendStatus.unconfirmed);
      expect(controller.messages.single.uncertain, isTrue);
      expect(
        controller.retry(controller.messages.single.localId, confirmed: false),
        isFalse,
      );
      expect(repository.sendCount, 1);

      expect(
        controller.retry(controller.messages.single.localId, confirmed: true),
        isTrue,
      );
      await Future<void>.delayed(Duration.zero);
      expect(repository.sendCount, 2);
      expect(controller.messages, hasLength(1));
    },
  );
}
