import 'package:flutter/foundation.dart';

import 'notification_payload.dart';

/// Куда перейти после нажатия на уведомление.
///
/// Запрос хранится, пока нет сессии. Чужой аккаунт его не выполняет.
class NotificationRouter extends ChangeNotifier {
  NotificationLaunch? pending;

  void request(NotificationLaunch launch) {
    pending = launch;
    notifyListeners();
  }

  void clear() {
    if (pending == null) return;
    pending = null;
    notifyListeners();
  }
}
