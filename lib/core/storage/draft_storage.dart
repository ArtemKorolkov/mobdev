import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Черновики сообщений. Секреты здесь хранить нельзя.
abstract class DraftStorage {
  Future<String?> read(String username, String channel);

  Future<void> save(String username, String channel, String text);

  Future<Map<String, String>> readAll(String username);

  Future<void> clearUser(String username);
}

/// JSON-объект на пользователя: имя канала -> текст черновика.
///
/// Ключ зависит от имени, поэтому пользователь Б не читает черновики А.
class DraftStorageService implements DraftStorage {
  DraftStorageService({this._preferences});

  static const _prefix = 'drafts_v1_';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  String storageKey(String username) {
    final encoded = base64UrlEncode(utf8.encode(username)).replaceAll('=', '');
    return '$_prefix$encoded';
  }

  @override
  Future<Map<String, String>> readAll(String username) async {
    final prefs = await _prefs();
    final raw = prefs.getString(storageKey(username));
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return {};
    return decoded.map(
      (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
    );
  }

  @override
  Future<String?> read(String username, String channel) async {
    final all = await readAll(username);
    final text = all[channel];
    if (text == null || text.isEmpty) return null;
    return text;
  }

  @override
  Future<void> save(String username, String channel, String text) async {
    final prefs = await _prefs();
    final all = await readAll(username);
    if (text.isEmpty) {
      all.remove(channel);
    } else {
      all[channel] = text;
    }
    final key = storageKey(username);
    if (all.isEmpty) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, jsonEncode(all));
  }

  @override
  Future<void> clearUser(String username) async {
    final prefs = await _prefs();
    await prefs.remove(storageKey(username));
  }
}
