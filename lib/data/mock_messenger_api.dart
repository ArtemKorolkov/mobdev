import 'package:flutter/foundation.dart';

import '../core/network/api_exceptions.dart';
import '../models/chat_message.dart';
import 'messenger_api.dart';

/// Отдельный тестовый сервер. Включается только `--dart-define=USE_MOCK_API=true`.
class MockMessengerApi extends ChangeNotifier implements MessengerApi {
  MockMessengerApi({this.latency = const Duration(milliseconds: 250)}) {
    _seed();
  }

  final Duration latency;
  bool simulateOffline = false;
  bool dropSendResponse = false;
  int foreignTicks = 0;

  final Map<String, String> _passwords = {'demo': 'demo'};
  final Map<String, String> _tokens = {};
  final List<String> _channels = [
    'general@channel',
    'random@channel',
    'news@channel',
  ];
  final Map<String, List<ChatMessage>> _messages = {};
  int _nextId = 1;
  int _tokenSeq = 1;

  void toggleOffline(bool value) {
    simulateOffline = value;
    notifyListeners();
  }

  void toggleDropSendResponse(bool value) {
    dropSendResponse = value;
    notifyListeners();
  }

  /// Сообщение от другого пользователя. Нужно, чтобы проверить счётчик и уведомление.
  void pushForeignMessage({String channel = 'news@channel'}) {
    final id = _nextId++;
    final message = ChatMessage(
      localId: 'server-$id',
      sequence: id,
      serverId: '$id',
      from: 'anna',
      to: channel,
      body: MessageBody.text('Новое сообщение №$id от Анны'),
      sentAt: DateTime.now(),
    );
    _messages.putIfAbsent(channel, () => []).add(message);
    if (!_channels.contains(channel)) _channels.add(channel);
    foreignTicks++;
    notifyListeners();
  }

  void _seed() {
    final general = <ChatMessage>[];
    for (var id = 1; id <= 45; id++) {
      general.add(
        ChatMessage(
          localId: 'server-$id',
          sequence: id,
          serverId: '$id',
          from: id.isEven ? 'demo' : 'anna',
          to: 'general@channel',
          body: id % 17 == 0
              ? MessageBody.image('mock://photo/$id')
              : MessageBody.text('Сообщение №$id в общем канале'),
          sentAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: id)),
        ),
      );
      _nextId = id + 1;
    }
    _messages['general@channel'] = general;
    _messages['random@channel'] = [
      ChatMessage(
        localId: 'server-100',
        sequence: 100,
        serverId: '100',
        from: 'boris',
        to: 'random@channel',
        body: const MessageBody.text('Привет из случайного канала'),
        sentAt: DateTime.utc(2026, 2, 2, 12),
      ),
    ];
    _nextId = 101;
    _messages['news@channel'] = [
      ChatMessage(
        localId: 'server-200',
        sequence: 200,
        serverId: '200',
        from: 'editor',
        to: 'news@channel',
        body: const MessageBody.image('mock://broken'),
        sentAt: DateTime.utc(2026, 3, 3, 9),
      ),
    ];
    _nextId = 201;
  }

  Future<void> _pause() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (simulateOffline) {
      throw const ApiException(code: ApiErrorCode.network);
    }
  }

  @override
  Future<String> login({required String name, required String password}) async {
    await _pause();
    if (name == 'offline') {
      throw const ApiException(code: ApiErrorCode.network);
    }
    final expected = _passwords[name];
    if (expected == null || expected != password) {
      throw const ApiException(
        code: ApiErrorCode.invalidCredentials,
        statusCode: 401,
      );
    }
    final token = 'mock-token-${_tokenSeq++}';
    _tokens[token] = name;
    return token;
  }

  @override
  Future<void> logout({required String token}) async {
    await _pause();
    if (token == 'fail-logout') {
      throw const ApiException(code: ApiErrorCode.network);
    }
    _tokens.remove(token);
  }

  @override
  Future<List<String>> getChannels({String? token}) async {
    await _pause();
    _requireKnownToken(token);
    return List<String>.unmodifiable(_channels);
  }

  @override
  Future<List<ChatMessage>> getMessages({
    required String channel,
    required int limit,
    String? lastKnownId,
    required bool reverse,
    String? token,
  }) async {
    await _pause();
    _requireKnownToken(token);
    if (channel == 'error@channel') {
      throw const ApiException(code: ApiErrorCode.network);
    }
    final all = List<ChatMessage>.from(_messages[channel] ?? const []);
    all.sort(ChatMessage.compare);
    final cursor = int.tryParse(lastKnownId ?? '') ?? 0;
    final filtered = all.where((message) {
      final id = int.tryParse(message.serverId ?? '');
      if (id == null) return false;
      return reverse ? id < cursor : id > cursor;
    }).toList();
    if (reverse) {
      filtered.sort((a, b) => ChatMessage.compare(b, a));
    }
    final page = filtered.take(limit).toList();
    return page;
  }

  @override
  Future<String> sendText({
    required String from,
    required String to,
    required String text,
    required String token,
  }) async {
    await _pause();
    final owner = _tokens[token];
    if (owner == null || owner != from) {
      throw const ApiException(
        code: ApiErrorCode.unauthorized,
        statusCode: 401,
      );
    }
    if (to == 'error@channel') {
      throw const ApiException(code: ApiErrorCode.network);
    }
    final id = _nextId++;
    final message = ChatMessage(
      localId: 'server-$id',
      sequence: id,
      serverId: '$id',
      from: from,
      to: to,
      body: MessageBody.text(text),
      sentAt: DateTime.now(),
    );
    final list = _messages.putIfAbsent(to, () => []);
    list.add(message);
    if (!_channels.contains(to)) _channels.add(to);
    if (dropSendResponse) {
      throw const ApiException(code: ApiErrorCode.network, uncertain: true);
    }
    return '$id';
  }

  void _requireKnownToken(String? token) {
    if (token == null || token.isEmpty) return;
    if (token == 'expired-token') {
      throw const ApiException(
        code: ApiErrorCode.unauthorized,
        statusCode: 401,
      );
    }
  }
}
