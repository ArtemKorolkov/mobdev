import 'dart:io';

import 'package:dio/dio.dart';

import 'api_exceptions.dart';

/// Превращает ошибку Dio в [ApiException] без секретов.
///
/// Потеря ответа (таймаут уже после отправки) помечается как uncertain:
/// сервер мог принять сообщение, поэтому POST нельзя повторять самому.
ApiException mapDioException(DioException error, {bool login = false}) {
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.connectionError:
    case DioExceptionType.badCertificate:
      return const ApiException(code: ApiErrorCode.network);
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const ApiException(code: ApiErrorCode.network, uncertain: true);
    case DioExceptionType.cancel:
      return const ApiException(code: ApiErrorCode.unknown);
    case DioExceptionType.badResponse:
      return _fromStatus(error.response?.statusCode, login: login);
    case DioExceptionType.unknown:
      if (_isSocketFailure(error)) {
        return const ApiException(code: ApiErrorCode.network);
      }
      if (error.response == null) {
        return const ApiException(code: ApiErrorCode.network, uncertain: true);
      }
      return _fromStatus(error.response?.statusCode, login: login);
  }
}

ApiException _fromStatus(int? status, {required bool login}) {
  if (status == 401 || status == 403) {
    return ApiException(
      code: login ? ApiErrorCode.invalidCredentials : ApiErrorCode.unauthorized,
      statusCode: status,
    );
  }
  if (login && status == 400) {
    return ApiException(
      code: ApiErrorCode.invalidCredentials,
      statusCode: status,
    );
  }
  if (status != null && status >= 500) {
    return ApiException(code: ApiErrorCode.server, statusCode: status);
  }
  return ApiException(code: ApiErrorCode.server, statusCode: status);
}

bool _isSocketFailure(DioException error) {
  final cause = error.error;
  return cause is SocketException ||
      cause is HandshakeException ||
      cause is TlsException;
}
