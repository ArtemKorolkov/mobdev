import 'package:channel_messenger/core/cache/cache_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('в канале остаются 500 самых новых сообщений', () {
    const policy = CachePolicy(maxMessagesPerChannel: 3);
    final drop = policy.messageIdsToDrop(['5', '4', '3', '2', '1']);
    expect(drop, ['2', '1']);
  });

  test('LRU удаляет давно не открытые миниатюры', () {
    const policy = CachePolicy(maxThumbnailBytes: 10);
    final victims = policy.thumbnailVictims(const [
      ThumbRecord(link: 'old', bytes: 6, lastUsedMillis: 1),
      ThumbRecord(link: 'new', bytes: 6, lastUsedMillis: 9),
    ]);
    expect(victims.map((item) => item.link), ['old']);
  });
}
