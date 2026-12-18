/// Сессия пользователя. Пароль сюда не входит и нигде не хранится.
class UserSession {
  const UserSession({required this.username, required this.token});

  final String username;
  final String token;

  bool get isValid => username.trim().isNotEmpty && token.trim().isNotEmpty;
}
