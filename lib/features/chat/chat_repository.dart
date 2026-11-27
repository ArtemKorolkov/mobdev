import '../../data/messenger_api.dart';
import '../../models/chat_message.dart';

abstract class ChatRepository {
  Future<List<ChatMessage>> fetchMessages({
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

class ApiChatRepository implements ChatRepository {
  ApiChatRepository({required this.api});

  final MessengerApi api;

  @override
  Future<List<ChatMessage>> fetchMessages({
    required String channel,
    required int limit,
    String? lastKnownId,
    required bool reverse,
    String? token,
  }) {
    return api.getMessages(
      channel: channel,
      limit: limit,
      lastKnownId: lastKnownId,
      reverse: reverse,
      token: token,
    );
  }

  @override
  Future<String> sendText({
    required String from,
    required String to,
    required String text,
    required String token,
  }) {
    return api.sendText(from: from, to: to, text: text, token: token);
  }
}
