import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/logic/notification_policy.dart';
import 'notification_payload.dart';

abstract class LocalNotifier {
  Future<bool> requestPermission();

  Future<void> showDigest({
    required String account,
    required String channel,
    required int count,
    String? messageId,
  });

  Future<void> cancelAll();

  Future<NotificationLaunch?> launchDetails();
}

class PluginLocalNotifier implements LocalNotifier {
  PluginLocalNotifier(this._plugin, {required this.onTap});

  final FlutterLocalNotificationsPlugin _plugin;
  final void Function(NotificationLaunch launch) onTap;
  static const _channelId = 'channel_messages';

  Future<void> initialize() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (response) {
        final launch = NotificationPayload.decode(response.payload);
        if (launch != null) onTap(launch);
      },
    );
  }

  @override
  Future<bool> requestPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? true;
  }

  @override
  Future<void> showDigest({
    required String account,
    required String channel,
    required int count,
    String? messageId,
  }) async {
    final text = NotificationPolicy.digest(channel, count);
    await _plugin.show(
      _idFor(account, channel),
      channel,
      text,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Новые сообщения',
          channelDescription:
              'Локальные уведомления о новых сообщениях каналов',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: NotificationPayload.encode(
        account: account,
        channel: channel,
        messageId: messageId,
      ),
    );
  }

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<NotificationLaunch?> launchDetails() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return NotificationPayload.decode(details.notificationResponse?.payload);
  }

  static int _idFor(String account, String channel) {
    return Object.hash(account, channel) & 0x7fffffff;
  }
}
