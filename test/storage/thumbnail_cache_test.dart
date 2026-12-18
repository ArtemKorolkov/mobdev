import 'dart:io';

import 'package:channel_messenger/core/cache/cache_policy.dart';
import 'package:channel_messenger/core/storage/thumbnail_cache.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('миниатюра читается с диска и старая удаляется по LRU', () async {
    final root = await Directory.systemTemp.createTemp('thumbs');
    final cache = ThumbnailCache(
      root: root,
      dio: Dio(),
      policy: const CachePolicy(maxThumbnailBytes: 4),
    );
    await cache.storeBytes('demo', 'old.png', [1, 2, 3]);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final fresh = await cache.storeBytes('demo', 'new.png', [4, 5, 6]);

    expect(await fresh.exists(), isTrue);
    expect(await cache.existing('demo', 'old.png'), isNull);
    expect(await cache.existing('demo', 'new.png'), isNotNull);
    expect(await cache.totalBytes('demo'), lessThanOrEqualTo(4));

    await cache.deleteAccount('demo');
    expect(await cache.existing('demo', 'new.png'), isNull);
    await root.delete(recursive: true);
  });
}
