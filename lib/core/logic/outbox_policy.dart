import '../../models/outbox_item.dart';

/// Правила очереди: порядок, блокировка канала и восстановление после запуска.
class OutboxPolicy {
  /// Незавершённый HTTP нельзя повторять самому: ответ мог потеряться.
  static List<OutboxItem> recoverAfterRestart(List<OutboxItem> items) {
    return [
      for (final item in items)
        if (item.status == OutboxStatus.sending)
          item.copyWith(status: OutboxStatus.uncertain)
        else
          item,
    ];
  }

  /// По одному головному сообщению на канал.
  ///
  /// Канал с «Отправляется» или «Не удалось подтвердить» не двигается дальше.
  /// Другие каналы в этот список попадают независимо.
  static List<OutboxItem> nextQueuedHeads(List<OutboxItem> items) {
    final grouped = <String, List<OutboxItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.channel, () => []).add(item);
    }
    final heads = <OutboxItem>[];
    for (final group in grouped.values) {
      group.sort((a, b) {
        final byTime = a.createdAt.compareTo(b.createdAt);
        if (byTime != 0) return byTime;
        return a.sequence.compareTo(b.sequence);
      });
      final blocked = group.any(
        (item) =>
            item.status == OutboxStatus.sending ||
            item.status == OutboxStatus.uncertain ||
            item.status == OutboxStatus.failed,
      );
      if (blocked) continue;
      for (final item in group) {
        if (item.status == OutboxStatus.queued) {
          heads.add(item);
          break;
        }
      }
    }
    return heads;
  }

  static bool channelBlocked(List<OutboxItem> channelItems) {
    return channelItems.any(
      (item) =>
          item.status == OutboxStatus.sending ||
          item.status == OutboxStatus.uncertain ||
          item.status == OutboxStatus.failed,
    );
  }
}
