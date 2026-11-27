/// Вид ошибки, который интерфейс умеет показать пользователю.
///
/// Тексты живут в ARB, а не здесь: контроллеры не должны знать русский язык.
enum ApiErrorCode { invalidCredentials, network, server, unauthorized, unknown }

/// Ошибка API без пароля, токена и тела ответа.
///
/// Сервер при неверном входе возвращает пароль в тексте ответа. Поэтому
/// исключение намеренно не хранит тело и не добавляет [DioException] как cause:
/// его `toString()` печатает заголовки и JSON запроса.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    this.statusCode,
    this.uncertain = false,
  });

  final ApiErrorCode code;
  final int? statusCode;

  /// true, если запрос мог дойти до сервера, а ответ потерялся.
  /// Такой запрос нельзя повторять автоматически.
  final bool uncertain;

  @override
  String toString() =>
      'ApiException(${code.name}, status=$statusCode, uncertain=$uncertain)';
}
