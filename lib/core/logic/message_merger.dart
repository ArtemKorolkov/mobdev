import '../../models/chat_message.dart';

/// Склеивает страницы истории по серверному id и убирает дубликаты.
class MessageMerger {
  static List<ChatMessage> merge(
    List<ChatMessage> existing,
    List<ChatMessage> incoming,
  ) {
    final byId = <String, ChatMessage>{};
    final pending = <ChatMessage>[];

    for (final message in existing) {
      final id = message.serverId;
      if (id == null) {
        pending.add(message);
      } else {
        byId[id] = message;
      }
    }

    for (final message in incoming) {
      final id = message.serverId;
      if (id == null) continue;
      final previous = byId[id];
      if (previous == null) {
        byId[id] = message;
        continue;
      }
      byId[id] = previous.copyWith(
        body: message.body,
        sentAt: message.sentAt ?? previous.sentAt,
        status: SendStatus.sent,
        uncertain: false,
      );
    }

    final merged = <ChatMessage>[
      ...byId.values,
      ...pending.where((message) => message.status != SendStatus.sent),
    ]..sort(ChatMessage.compare);
    return merged;
  }

  static String? oldestServerId(List<ChatMessage> messages) {
    String? oldest;
    int? oldestValue;
    for (final message in messages) {
      final id = message.serverId;
      final value = id == null ? null : int.tryParse(id);
      if (value == null) continue;
      if (oldestValue == null || value < oldestValue) {
        oldestValue = value;
        oldest = id;
      }
    }
    return oldest;
  }

  static String? newestServerId(List<ChatMessage> messages) {
    String? newest;
    int? newestValue;
    for (final message in messages) {
      final id = message.serverId;
      final value = id == null ? null : int.tryParse(id);
      if (value == null) continue;
      if (newestValue == null || value > newestValue) {
        newestValue = value;
        newest = id;
      }
    }
    return newest;
  }
}
