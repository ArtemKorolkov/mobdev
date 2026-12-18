import 'package:channel_messenger/features/notifications/notification_payload.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('payload хранит аккаунт и канал', () {
    final raw = NotificationPayload.encode(
      account: 'demo',
      channel: 'news@channel',
      messageId: '15',
    );
    final launch = NotificationPayload.decode(raw);
    expect(launch?.account, 'demo');
    expect(launch?.channel, 'news@channel');
    expect(launch?.messageId, '15');
    expect(NotificationPayload.decode('не json'), isNull);
  });
}
