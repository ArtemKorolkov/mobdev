import '../../models/user_session.dart';

/// Хранилище токена и имени. Реализация — защищённое хранилище, не файл.
abstract class SessionStorage {
  Future<UserSession?> read();

  Future<void> write(UserSession session);

  Future<void> clear();
}
