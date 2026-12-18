import 'dart:convert';

/// Достаёт id созданного сообщения из ответа POST `/messages`.
///
/// Документация говорит «200 OK и id поста», но не описывает JSON-схему.
/// Поэтому принимаются число, строка, объект с полем `id` и текст вида `id: 12`.
class PostIdParser {
  static String parse(dynamic body) {
    final id = _extract(body);
    if (id == null || id.isEmpty) {
      throw const FormatException('Message id is missing');
    }
    return id;
  }

  static String? _extract(dynamic body) {
    if (body == null) return null;
    if (body is int) return body.toString();
    if (body is double) return body.toInt().toString();
    if (body is Map) {
      return _extract(body['id'] ?? body['Id']);
    }
    final text = body.toString().trim();
    if (text.isEmpty) return null;
    if (text.startsWith('{') || text.startsWith('[')) {
      try {
        return _extract(jsonDecode(text));
      } on FormatException {
        return _fromPlain(text);
      }
    }
    return _fromPlain(text);
  }

  static String? _fromPlain(String text) {
    final trimmed = text.trim();
    if (RegExp(r'^\d+$').hasMatch(trimmed)) return trimmed;
    final labeled = RegExp(
      r'id\s*[:=]\s*"?(\d+)"?',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (labeled != null) return labeled.group(1);
    if (trimmed.length <= 64 && !trimmed.contains(' ')) return trimmed;
    return null;
  }
}
