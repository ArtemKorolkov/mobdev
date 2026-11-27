import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exceptions.dart';
import '../core/network/dio_error_mapper.dart';
import '../core/network/post_id_parser.dart';
import '../core/network/token_parser.dart';
import '../models/chat_message.dart';
import 'messenger_api.dart';

/// Настоящий сервер https://faerytea.name/. Моки сюда не подмешиваются.
class RemoteMessengerApi implements MessengerApi {
  RemoteMessengerApi({required this.client, required this.baseUrl});

  final ApiClient client;
  final String baseUrl;

  @override
  Future<String> login({required String name, required String password}) async {
    try {
      final response = await client.dio.post<dynamic>(
        'login',
        data: <String, String>{'name': name, 'pwd': password},
        options: ApiClient.requestOptions(
          protected: false,
          responseType: ResponseType.plain,
          contentType: Headers.jsonContentType,
        ),
      );
      return TokenParser.parse(
        body: response.data,
        headers: response.headers.map,
      );
    } on DioException catch (error) {
      throw mapDioException(error, login: true);
    } on FormatException {
      throw const ApiException(code: ApiErrorCode.server);
    }
  }

  @override
  Future<void> logout({required String token}) async {
    try {
      await client.dio.post<dynamic>(
        'logout',
        options: ApiClient.requestOptions(
          token: token,
          protected: true,
          responseType: ResponseType.plain,
        ),
      );
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  @override
  Future<List<String>> getChannels({String? token}) async {
    try {
      final response = await client.dio.get<dynamic>(
        'channels',
        options: ApiClient.requestOptions(
          token: token,
          protected: token != null && token.isNotEmpty,
        ),
      );
      return parseChannelNames(response.data);
    } on DioException catch (error) {
      throw mapDioException(error);
    } on FormatException {
      throw const ApiException(code: ApiErrorCode.server);
    }
  }

  @override
  Future<List<ChatMessage>> getMessages({
    required String channel,
    required int limit,
    String? lastKnownId,
    required bool reverse,
    String? token,
  }) async {
    final safeLimit = limit > AppConfig.pageSize ? AppConfig.pageSize : limit;
    final uri = Uri.parse(baseUrl).replace(
      pathSegments: ['channel', channel],
      queryParameters: <String, String>{
        'limit': '$safeLimit',
        'lastKnownId': ?lastKnownId,
        'reverse': reverse ? 'true' : 'false',
      },
    );
    try {
      final response = await client.dio.getUri<dynamic>(
        uri,
        options: ApiClient.requestOptions(
          token: token,
          protected: token != null && token.isNotEmpty,
        ),
      );
      return parseMessages(response.data);
    } on DioException catch (error) {
      throw mapDioException(error);
    } on FormatException {
      throw const ApiException(code: ApiErrorCode.server);
    }
  }

  @override
  Future<String> sendText({
    required String from,
    required String to,
    required String text,
    required String token,
  }) async {
    try {
      final response = await client.dio.post<dynamic>(
        'messages',
        data: <String, Object>{
          'from': from,
          'to': to,
          'data': <String, Object>{
            'Text': <String, String>{'text': text},
          },
        },
        options: ApiClient.requestOptions(
          token: token,
          protected: true,
          responseType: ResponseType.plain,
          contentType: Headers.jsonContentType,
        ),
      );
      try {
        return PostIdParser.parse(response.data);
      } on FormatException {
        // 200 без понятного id: сообщение могло быть принято.
        throw const ApiException(code: ApiErrorCode.unknown, uncertain: true);
      }
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }
}

List<String> parseChannelNames(dynamic data) {
  final decoded = data is String ? jsonDecode(data) : data;
  if (decoded is! List) {
    throw const FormatException('Channels response must be a JSON array');
  }
  return decoded
      .whereType<String>()
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .toList();
}

List<ChatMessage> parseMessages(dynamic data) {
  final decoded = data is String ? jsonDecode(data) : data;
  if (decoded is! List) {
    throw const FormatException('Messages response must be a JSON array');
  }
  final messages = <ChatMessage>[];
  for (final item in decoded) {
    if (item is! Map) continue;
    messages.add(ChatMessage.fromJson(Map<String, dynamic>.from(item)));
  }
  return messages;
}
