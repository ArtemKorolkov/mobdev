/// Ограничения локального кэша. Черновики сюда не входят и не удаляются.
class CachePolicy {
  const CachePolicy({
    this.maxMessagesPerChannel = 500,
    this.maxThumbnailBytes = 50 * 1024 * 1024,
  });

  /// Самые новые сообщения канала, которые оставляем в SQLite.
  final int maxMessagesPerChannel;

  /// Суммарный размер миниатюр одного аккаунта.
  final int maxThumbnailBytes;

  /// [newestFirst] уже отсортирован от нового id к старому.
  /// Возвращает id, которые нужно удалить.
  List<String> messageIdsToDrop(List<String> newestFirst) {
    if (newestFirst.length <= maxMessagesPerChannel) return const [];
    return newestFirst.sublist(maxMessagesPerChannel);
  }

  /// LRU: давно не открытые файлы удаляются первыми, пока сумма не влезет в лимит.
  List<ThumbRecord> thumbnailVictims(List<ThumbRecord> records) {
    final total = records.fold<int>(0, (sum, record) => sum + record.bytes);
    if (total <= maxThumbnailBytes) return const [];
    final oldestFirst = [...records]
      ..sort((a, b) => a.lastUsedMillis.compareTo(b.lastUsedMillis));
    final victims = <ThumbRecord>[];
    var used = total;
    for (final record in oldestFirst) {
      if (used <= maxThumbnailBytes) break;
      victims.add(record);
      used -= record.bytes;
    }
    return victims;
  }
}

class ThumbRecord {
  const ThumbRecord({
    required this.link,
    required this.bytes,
    required this.lastUsedMillis,
  });

  final String link;
  final int bytes;
  final int lastUsedMillis;
}
