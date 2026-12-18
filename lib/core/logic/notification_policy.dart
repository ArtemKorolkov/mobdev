import '../../models/chat_message.dart';

class NotificationDecision {
  const NotificationDecision({
    required this.show,
    required this.count,
    required this.idsToRemember,
    this.newestId,
  });

  final bool show;
  final int count;
  final List<String> idsToRemember;
  final String? newestId;
}

/// Решает, нужно ли локальное уведомление.
///
/// Первая загрузка истории только запоминает id и ничего не показывает.
/// Свои сообщения, открытый канал и тихий режим уведомление не создают,
/// но id всё равно запоминаются, чтобы не прислать их позже.
class NotificationPolicy {
  static NotificationDecision decide({
    required List<ChatMessage> fresh,
    required String self,
    required bool channelOpen,
    required bool muted,
    required bool baselineEstablished,
    required Set<String> alreadyNotified,
  }) {
    final remembered = <String>[];
    final notify = <ChatMessage>[];
    String? newestId;
    var newestValue = -1;
    for (final message in fresh) {
      final id = message.serverId;
      if (id == null || alreadyNotified.contains(id)) continue;
      remembered.add(id);
      final value = int.tryParse(id) ?? -1;
      if (value > newestValue) {
        newestValue = value;
        newestId = id;
      }
      if (message.from == self) continue;
      notify.add(message);
    }
    final show =
        baselineEstablished && notify.isNotEmpty && !channelOpen && !muted;
    return NotificationDecision(
      show: show,
      count: show ? notify.length : 0,
      idsToRemember: remembered,
      newestId: newestId,
    );
  }

  /// «Новости — появилось 5 новых сообщений».
  static String digest(String channel, int count) {
    return '$channel — появилось $count ${_word(count)}';
  }

  static String _word(int count) {
    final mod100 = count % 100;
    final mod10 = count % 10;
    if (mod100 >= 11 && mod100 <= 14) return 'новых сообщений';
    if (mod10 == 1) return 'новое сообщение';
    if (mod10 >= 2 && mod10 <= 4) return 'новых сообщения';
    return 'новых сообщений';
  }
}
