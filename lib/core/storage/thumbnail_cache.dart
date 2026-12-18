import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../cache/cache_policy.dart';

/// Файловый кэш миниатюр. Оригиналы сюда не кладутся.
class ThumbnailCache {
  ThumbnailCache({
    required this.root,
    required this.dio,
    this.policy = const CachePolicy(),
  });

  final Directory root;
  final Dio dio;
  final CachePolicy policy;
  final Map<String, _ThumbMeta> _index = {};
  bool _loaded = false;

  static Future<ThumbnailCache> open({
    required Dio dio,
    Directory? root,
    CachePolicy policy = const CachePolicy(),
  }) async {
    final directory =
        root ??
        Directory(
          p.join((await getApplicationSupportDirectory()).path, 'thumb_cache'),
        );
    await directory.create(recursive: true);
    return ThumbnailCache(root: directory, dio: dio, policy: policy);
  }

  Future<File?> existing(String account, String link) async {
    await _ensureIndex();
    final meta = _index[_key(account, link)];
    if (meta == null) return null;
    final file = File(p.join(root.path, meta.relativePath));
    if (!await file.exists()) {
      _index.remove(_key(account, link));
      await _saveIndex();
      return null;
    }
    meta.lastUsedMillis = DateTime.now().millisecondsSinceEpoch;
    await _saveIndex();
    return file;
  }

  Future<File?> download(String account, String link, String url) async {
    final cached = await existing(account, link);
    if (cached != null) return cached;
    try {
      final response = await dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) return null;
      return await storeBytes(account, link, bytes);
    } on DioException {
      return null;
    }
  }

  Future<File> storeBytes(String account, String link, List<int> bytes) async {
    await _ensureIndex();
    final relative = p.join(_safeAccount(account), _fileName(link));
    final file = File(p.join(root.path, relative));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    _index[_key(account, link)] = _ThumbMeta(
      account: account,
      link: link,
      relativePath: relative,
      bytes: bytes.length,
      lastUsedMillis: DateTime.now().millisecondsSinceEpoch,
    );
    await _evict(account);
    await _saveIndex();
    return file;
  }

  Future<void> deleteAccount(String account) async {
    await _ensureIndex();
    _index.removeWhere((key, meta) => meta.account == account);
    final dir = Directory(p.join(root.path, _safeAccount(account)));
    if (await dir.exists()) await dir.delete(recursive: true);
    await _saveIndex();
  }

  Future<int> totalBytes(String account) async {
    await _ensureIndex();
    var sum = 0;
    for (final meta in _index.values) {
      if (meta.account == account) sum += meta.bytes;
    }
    return sum;
  }

  Future<void> _evict(String account) async {
    final records = [
      for (final meta in _index.values)
        if (meta.account == account)
          ThumbRecord(
            link: meta.link,
            bytes: meta.bytes,
            lastUsedMillis: meta.lastUsedMillis,
          ),
    ];
    for (final victim in policy.thumbnailVictims(records)) {
      final key = _key(account, victim.link);
      final meta = _index.remove(key);
      if (meta == null) continue;
      final file = File(p.join(root.path, meta.relativePath));
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> _ensureIndex() async {
    if (_loaded) return;
    final file = File(p.join(root.path, 'index.json'));
    if (await file.exists()) {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          final value = entry.value;
          if (value is! Map) continue;
          final meta = _ThumbMeta(
            account: value['account'] as String? ?? '',
            link: value['link'] as String? ?? '',
            relativePath: value['path'] as String? ?? '',
            bytes: value['bytes'] as int? ?? 0,
            lastUsedMillis: value['used'] as int? ?? 0,
          );
          if (meta.account.isEmpty || meta.link.isEmpty) continue;
          _index[_key(meta.account, meta.link)] = meta;
        }
      }
    }
    _loaded = true;
  }

  Future<void> _saveIndex() async {
    final file = File(p.join(root.path, 'index.json'));
    final encoded = {
      for (final meta in _index.values)
        _key(meta.account, meta.link): {
          'account': meta.account,
          'link': meta.link,
          'path': meta.relativePath,
          'bytes': meta.bytes,
          'used': meta.lastUsedMillis,
        },
    };
    await file.writeAsString(jsonEncode(encoded));
  }

  static String _key(String account, String link) => '$account\u0000$link';

  static String _safeAccount(String account) {
    return base64Url.encode(utf8.encode(account)).replaceAll('=', '');
  }

  static String _fileName(String link) {
    var hash = 0xcbf29ce484222325;
    for (final unit in utf8.encode(link)) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash.toRadixString(16);
  }
}

class _ThumbMeta {
  _ThumbMeta({
    required this.account,
    required this.link,
    required this.relativePath,
    required this.bytes,
    required this.lastUsedMillis,
  });

  final String account;
  final String link;
  final String relativePath;
  final int bytes;
  int lastUsedMillis;
}
