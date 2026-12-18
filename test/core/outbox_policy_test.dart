import 'package:channel_messenger/core/logic/outbox_policy.dart';
import 'package:channel_messenger/models/outbox_item.dart';
import 'package:flutter_test/flutter_test.dart';

OutboxItem item({
  required String channel,
  required int order,
  OutboxStatus status = OutboxStatus.queued,
  String account = 'demo',
}) {
  return OutboxItem(
    localId: '$channel-$order',
    account: account,
    channel: channel,
    author: account,
    text: 'текст $order',
    createdAt: DateTime.utc(2026, 1, 1, 0, order),
    status: status,
    sequence: order,
  );
}

void main() {
  test('после запуска незавершённая отправка становится неопределённой', () {
    final recovered = OutboxPolicy.recoverAfterRestart([
      item(channel: 'a@channel', order: 1, status: OutboxStatus.sending),
      item(channel: 'a@channel', order: 2),
    ]);
    expect(recovered.first.status, OutboxStatus.uncertain);
    expect(recovered.last.status, OutboxStatus.queued);
  });

  test('неопределённый результат останавливает только свой канал', () {
    final heads = OutboxPolicy.nextQueuedHeads([
      item(channel: 'a@channel', order: 1, status: OutboxStatus.uncertain),
      item(channel: 'a@channel', order: 2),
      item(channel: 'b@channel', order: 1),
      item(channel: 'b@channel', order: 2),
    ]);
    expect(heads.map((item) => item.localId), ['b@channel-1']);
  });

  test('в одном канале отправляется только самое раннее сообщение', () {
    final heads = OutboxPolicy.nextQueuedHeads([
      item(channel: 'a@channel', order: 2),
      item(channel: 'a@channel', order: 1),
    ]);
    expect(heads.single.localId, 'a@channel-1');
  });
}
