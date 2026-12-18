import 'dart:convert';

/// Разбирает ответ POST `/login`.
///
/// Документация говорит только «в ответ придёт токен» и не фиксирует формат.
/// Парсер принимает проверенные на практике варианты и не включает значение
/// токена в текст ошибки.
class TokenParser {
  static const headerName = 'x-auth-token';

  static const _objectKeys = <String>[
    'token',
    'Token',
    'access_token',
    'auth_token',
    'authToken',
    'X-Auth-Token',
  ];

  static String parse({
    required dynamic body,
    Map<String, List<String>>? headers,
  }) {
    final fromBody = _fromBody(body);
    if (fromBody != null) return fromBody;
    final fromHeader = _fromHeaders(headers);
    if (fromHeader != null) return fromHeader;
    throw const FormatException('Login response does not contain a token');
  }

  static String? _fromHeaders(Map<String, List<String>>? headers) {
    if (headers == null) return null;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() != headerName) continue;
      for (final value in entry.value) {
        final token = _clean(value);
        if (token != null) return token;
      }
    }
    return null;
  }

  static String? _fromBody(dynamic body) {
    if (body == null) return null;
    if (body is Map) {
      return _fromMap(Map<String, dynamic>.from(body));
    }
    final text = body.toString().trim();
    if (text.isEmpty) return null;
    if (text.startsWith('{') || text.startsWith('[')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          return _fromMap(Map<String, dynamic>.from(decoded));
        }
        if (decoded is String) return _clean(decoded);
      } on FormatException {
        return _clean(text);
      }
    }
    if (text.startsWith('"') && text.endsWith('"') && text.length >= 2) {
      return _clean(text.substring(1, text.length - 1));
    }
    return _clean(text);
  }

  static String? _fromMap(Map<String, dynamic> map) {
    for (final key in _objectKeys) {
      final token = _clean(map[key]?.toString());
      if (token != null) return token;
    }
    return null;
  }

  static String? _clean(String? raw) {
    if (raw == null) return null;
    final value = raw.trim();
    if (value.isEmpty || value == 'null') return null;
    return value;
  }
}
