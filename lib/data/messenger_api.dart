import '../models/chat_message.dart';

/// Контракт сервера. UI не знает, настоящий это сервер или мок.
abstract class MessengerApi {
  Future<String> login({required String name, required String password});

  Future<void> logout({required String token});

  Future<List<String>> getChannels({String? token});

  Future<List<ChatMessage>> getMessages({
    required String channel,
    required int limit,
    String? lastKnownId,
    required bool reverse,
    String? token,
  });

  Future<String> sendText({
    required String from,
    required String to,
    required String text,
    required String token,
  });
}
