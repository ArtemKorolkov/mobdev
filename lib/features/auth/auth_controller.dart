import 'package:flutter/foundation.dart';

import '../../core/network/api_exceptions.dart';
import '../../core/storage/draft_storage.dart';
import '../../models/user_session.dart';
import 'auth_repository.dart';

enum AuthStatus { checking, authenticated, unauthenticated }

/// Источник сессии для остальных контроллеров.
///
/// [epoch] увеличивается при входе, выходе и ответе 401. Запоздавший ответ
/// сравнивает эпоху и не записывает старые данные на экран.
abstract class SessionSource {
  UserSession? get session;
  int get epoch;
  bool get isAuthenticated;
  Future<void> handleUnauthorized();
}

class AuthController extends ChangeNotifier implements SessionSource {
  AuthController({
    required this.repository,
    required this.drafts,
    this.onAccountWipe,
  });

  final AuthRepository repository;
  final DraftStorage drafts;

  /// Явный выход удаляет локальные данные аккаунта. Ответ 401 сюда не попадает.
  final Future<void> Function(String username)? onAccountWipe;

  AuthStatus status = AuthStatus.checking;
  UserSession? _session;
  ApiErrorCode? errorCode;
  bool isSubmitting = false;
  bool sessionEndedByServer = false;
  int _epoch = 0;
  bool _handlingUnauthorized = false;

  @override
  UserSession? get session => _session;

  @override
  int get epoch => _epoch;

  @override
  bool get isAuthenticated =>
      status == AuthStatus.authenticated && _session != null;

  Future<void> restore() async {
    status = AuthStatus.checking;
    notifyListeners();
    try {
      final saved = await repository.readSession();
      _session = saved != null && saved.isValid ? saved : null;
      status = _session == null
          ? AuthStatus.unauthenticated
          : AuthStatus.authenticated;
    } catch (_) {
      _session = null;
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  /// Повторное нажатие во время запроса игнорируется.
  Future<bool> login(String name, String password) async {
    if (isSubmitting) return false;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || password.isEmpty) {
      errorCode = ApiErrorCode.invalidCredentials;
      notifyListeners();
      return false;
    }
    isSubmitting = true;
    errorCode = null;
    sessionEndedByServer = false;
    notifyListeners();
    try {
      final next = await repository.login(
        name: trimmedName,
        password: password,
      );
      _session = next;
      status = AuthStatus.authenticated;
      _epoch++;
      errorCode = null;
      return true;
    } on ApiException catch (error) {
      errorCode = error.code;
      return false;
    } catch (_) {
      errorCode = ApiErrorCode.unknown;
      return false;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }

  /// Локальная сессия удаляется даже если сервер не ответил на `/logout`.
  Future<void> logout() async {
    if (!isAuthenticated && _session == null) return;
    final token = _session?.token;
    final username = _session?.username;
    _endSession(endedByServer: false);
    if (token != null && token.isNotEmpty) {
      try {
        await repository.logout(token: token);
      } catch (_) {
        // Выход не должен зависеть от доступности сервера.
      }
    }
    await _clearLocal(username);
    if (username != null && username.isNotEmpty) {
      await onAccountWipe?.call(username);
    }
  }

  @override
  Future<void> handleUnauthorized() async {
    if (_handlingUnauthorized || !isAuthenticated) return;
    _handlingUnauthorized = true;
    _endSession(endedByServer: true);
    try {
      await repository.clearSession();
    } finally {
      _handlingUnauthorized = false;
    }
  }

  void clearError() {
    if (errorCode == null && !sessionEndedByServer) return;
    errorCode = null;
    sessionEndedByServer = false;
    notifyListeners();
  }

  void _endSession({required bool endedByServer}) {
    _epoch++;
    _session = null;
    status = AuthStatus.unauthenticated;
    sessionEndedByServer = endedByServer;
    errorCode = null;
    notifyListeners();
  }

  Future<void> _clearLocal(String? username) async {
    await repository.clearSession();
    if (username != null && username.isNotEmpty) {
      await drafts.clearUser(username);
    }
  }
}
