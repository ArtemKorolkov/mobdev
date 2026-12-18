import '../../models/chat_message.dart';

/// Считает непрочитанные сообщения, которые приложение уже получило.
///
/// Подгрузка старых страниц сюда не передаётся: она не увеличивает счётчик.
class UnreadPolicy {
  static int nextCount({
    required int current,
    required Iterable<ChatMessage> fresh,
    required String self,
    required bool markRead,
  }) {
    if (markRead) return 0;
    final added = fresh.where((message) {
      return message.serverId != null && message.from != self;
    }).length;
    return current + added;
  }

  /// Канал прочитан, только когда пользователь дошёл до конца загруженной истории.
  static bool shouldMarkRead({
    required bool channelOpen,
    required bool atBottom,
  }) {
    return channelOpen && atBottom;
  }
}
