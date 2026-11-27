/// Общие настройки приложения.
///
/// Адрес сервера и режим моков задаются при сборке через `--dart-define`,
/// поэтому их нельзя случайно переключить из интерфейса после ошибки сети.
class AppConfig {
  const AppConfig({required this.baseUrl, required this.useMockApi});

  final String baseUrl;
  final bool useMockApi;

  /// Сервер отдаёт не больше 20 сообщений за один запрос.
  static const pageSize = 20;

  /// Курсор «новее этого id не бывает». Подтверждён запросом к серверу:
  /// `reverse=true&lastKnownId=999999999999` возвращает самые новые сообщения.
  static const latestMessageCursor = '999999999999';

  static const defaultBaseUrl = 'https://faerytea.name/';

  factory AppConfig.fromEnvironment() {
    const raw = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: defaultBaseUrl,
    );
    const mock = bool.fromEnvironment('USE_MOCK_API');
    return AppConfig(baseUrl: normalizeBaseUrl(raw), useMockApi: mock);
  }

  static String normalizeBaseUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    return trimmed.endsWith('/') ? trimmed : '$trimmed/';
  }
}
