/// Собирает адреса `/thumb/{path}` и `/img/{path}` без двойного префикса.
class MediaUrls {
  static String? thumbnail(String baseUrl, String? link) {
    return build(baseUrl, 'thumb', link);
  }

  static String? original(String baseUrl, String? link) {
    return build(baseUrl, 'img', link);
  }

  static bool isMock(String? link) =>
      link != null && link.trim().startsWith('mock://');

  static String? build(String baseUrl, String prefix, String? link) {
    if (link == null) return null;
    final raw = link.trim();
    if (raw.isEmpty) return null;
    if (isMock(raw)) return raw;

    var path = raw;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      path = Uri.parse(path).path;
    }
    path = path.replaceAll('\\', '/');
    while (path.startsWith('/')) {
      path = path.substring(1);
    }
    path = _stripMediaPrefix(path);

    final segments = path
        .split('/')
        .where(
          (segment) => segment.isNotEmpty && segment != '.' && segment != '..',
        )
        .map(_decodeOnce)
        .toList();
    if (segments.isEmpty) return null;

    final base = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/');
    return base.replace(pathSegments: [prefix, ...segments]).toString();
  }

  static String _stripMediaPrefix(String path) {
    var current = path;
    while (true) {
      final lower = current.toLowerCase();
      if (lower.startsWith('thumb/')) {
        current = current.substring('thumb/'.length);
        continue;
      }
      if (lower.startsWith('img/')) {
        current = current.substring('img/'.length);
        continue;
      }
      return current;
    }
  }

  static String _decodeOnce(String segment) {
    try {
      return Uri.decodeComponent(segment);
    } on ArgumentError {
      return segment;
    }
  }
}
