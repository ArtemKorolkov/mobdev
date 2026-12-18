import '../../core/network/api_exceptions.dart';
import '../../core/storage/session_storage.dart';
import '../../data/messenger_api.dart';
import '../../models/user_session.dart';

/// Вход, выход и чтение сохранённой сессии.
abstract class AuthRepository {
  Future<UserSession> login({required String name, required String password});

  Future<void> logout({required String token});

  Future<UserSession?> readSession();

  Future<void> clearSession();
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({required this.api, required this.storage});

  final MessengerApi api;
  final SessionStorage storage;

  @override
  Future<UserSession> login({
    required String name,
    required String password,
  }) async {
    try {
      final token = await api.login(name: name, password: password);
      final session = UserSession(username: name, token: token);
      if (!session.isValid) {
        throw const ApiException(code: ApiErrorCode.server);
      }
      await storage.write(session);
      return session;
    } on ApiException catch (error) {
      if (error.code == ApiErrorCode.unauthorized ||
          error.statusCode == 401 ||
          error.statusCode == 403) {
        throw ApiException(
          code: ApiErrorCode.invalidCredentials,
          statusCode: error.statusCode,
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> logout({required String token}) => api.logout(token: token);

  @override
  Future<UserSession?> readSession() => storage.read();

  @override
  Future<void> clearSession() => storage.clear();
}
