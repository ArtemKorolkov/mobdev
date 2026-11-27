import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/user_session.dart';
import 'session_storage.dart';

/// Токен и логин лежат в шифрованном хранилище Android, не в SharedPreferences.
class SecureStorageService implements SessionStorage {
  SecureStorageService({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  static const tokenKey = 'auth_token';
  static const userKey = 'auth_username';

  final FlutterSecureStorage _storage;

  @override
  Future<UserSession?> read() async {
    final token = await _storage.read(key: tokenKey);
    final username = await _storage.read(key: userKey);
    if (token == null ||
        token.isEmpty ||
        username == null ||
        username.isEmpty) {
      return null;
    }
    return UserSession(username: username, token: token);
  }

  @override
  Future<void> write(UserSession session) async {
    await _storage.write(key: tokenKey, value: session.token);
    await _storage.write(key: userKey, value: session.username);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: tokenKey);
    await _storage.delete(key: userKey);
  }
}
