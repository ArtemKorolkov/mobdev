import 'package:dio/dio.dart';

/// Единая точка HTTP-запросов.
///
/// Здесь нет LogInterceptor: он печатает заголовок `X-Auth-Token` и тело
/// логина, то есть пароль. Токен подставляется в запрос и сразу забывается.
class ApiClient {
  ApiClient({required String baseUrl, Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 12),
              sendTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 20),
              responseType: ResponseType.json,
              validateStatus: (status) =>
                  status != null && status >= 200 && status < 300,
            ),
          ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = options.extra['token'];
          if (token is String && token.isNotEmpty) {
            options.headers['X-Auth-Token'] = token;
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final protected = error.requestOptions.extra['protected'] == true;
          if (protected && error.response?.statusCode == 401) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;

  /// Вызывается один раз на каждый ответ 401 защищённого запроса.
  /// Повторные вызовы гасит [AuthController].
  void Function()? onUnauthorized;

  static Options requestOptions({
    String? token,
    bool protected = false,
    ResponseType? responseType,
    String? contentType,
  }) {
    return Options(
      contentType: contentType,
      responseType: responseType,
      extra: <String, Object?>{'token': ?token, 'protected': protected},
    );
  }
}
