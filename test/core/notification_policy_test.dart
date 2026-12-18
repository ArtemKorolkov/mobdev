import 'package:channel_messenger/core/logic/notification_policy.dart';
import 'package:flutter_test/flutter_test.dart';

import 'unread_policy_test.dart';

void main() {
  test('чужие сообщения другого аккаунта дают одно уведомление', () {
    final decision = NotificationPolicy.decide(
      fresh: [message(1, 'anna'), message(2, 'boris')],
      self: 'demo',
      channelOpen: false,
      muted: false,
      baselineEstablished: true,
      alreadyNotified: {},
    );
    expect(decision.show, isTrue);
    expect(decision.count, 2);
    expect(decision.idsToRemember, ['1', '2']);
  });

  test('уже загруженная история и открытый канал не уведомляют', () {
    final old = NotificationPolicy.decide(
      fresh: [message(1, 'anna')],
      self: 'demo',
      channelOpen: false,
      muted: false,
      baselineEstablished: false,
      alreadyNotified: {},
    );
    final open = NotificationPolicy.decide(
      fresh: [message(2, 'anna')],
      self: 'demo',
      channelOpen: true,
      muted: false,
      baselineEstablished: true,
      alreadyNotified: {},
    );
    expect(old.show, isFalse);
    expect(open.show, isFalse);
  });

  test('несколько новых сообщений дают одно уведомление', () {
    final decision = NotificationPolicy.decide(
      fresh: [message(3, 'anna'), message(4, 'boris'), message(5, 'demo')],
      self: 'demo',
      channelOpen: false,
      muted: false,
      baselineEstablished: true,
      alreadyNotified: {},
    );
    expect(decision.show, isTrue);
    expect(decision.count, 2);
    expect(
      NotificationPolicy.digest('Новости', 5),
      'Новости — появилось 5 новых сообщений',
    );
  });

  test('открытый канал, свои сообщения и тихий режим молчат', () {
    final open = NotificationPolicy.decide(
      fresh: [message(6, 'anna')],
      self: 'demo',
      channelOpen: true,
      muted: false,
      baselineEstablished: true,
      alreadyNotified: {},
    );
    final muted = NotificationPolicy.decide(
      fresh: [message(7, 'anna')],
      self: 'demo',
      channelOpen: false,
      muted: true,
      baselineEstablished: true,
      alreadyNotified: {},
    );
    final own = NotificationPolicy.decide(
      fresh: [message(8, 'demo')],
      self: 'demo',
      channelOpen: false,
      muted: false,
      baselineEstablished: true,
      alreadyNotified: {},
    );
    expect(open.show, isFalse);
    expect(muted.show, isFalse);
    expect(own.show, isFalse);
    expect(muted.idsToRemember, ['7']);
  });

  test('уже обработанный id не уведомляет повторно', () {
    final decision = NotificationPolicy.decide(
      fresh: [message(9, 'anna')],
      self: 'demo',
      channelOpen: false,
      muted: false,
      baselineEstablished: true,
      alreadyNotified: {'9'},
    );
    expect(decision.show, isFalse);
    expect(decision.idsToRemember, isEmpty);
  });
}
