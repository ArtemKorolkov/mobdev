import 'dart:async';

import 'package:channel_messenger/core/storage/draft_storage.dart';
import 'package:channel_messenger/core/storage/session_storage.dart';
import 'package:channel_messenger/features/auth/auth_controller.dart';
import 'package:channel_messenger/features/auth/auth_repository.dart';
import 'package:channel_messenger/features/chat/chat_repository.dart';
import 'package:channel_messenger/models/chat_message.dart';
import 'package:channel_messenger/models/user_session.dart';

class MemoryDraftStorage implements DraftStorage {
  final Map<String, Map<String, String>> data = {};

  @override
  Future<void> clearUser(String username) async {
    data.remove(username);
  }

  @override
  Future<String?> read(String username, String channel) async {
    return data[username]?[channel];
  }

  @override
  Future<Map<String, String>> readAll(String username) async {
    return Map<String, String>.from(data[username] ?? {});
  }

  @override
  Future<void> save(String username, String channel, String text) async {
    final all = data.putIfAbsent(username, () => {});
    if (text.isEmpty) {
      all.remove(channel);
    } else {
      all[channel] = text;
    }
  }
}

class MemorySessionStorage implements SessionStorage {
  UserSession? value;
  int clearCount = 0;

  @override
  Future<void> clear() async {
    value = null;
    clearCount++;
  }

  @override
  Future<UserSession?> read() async => value;

  @override
  Future<void> write(UserSession session) async {
    value = session;
  }
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this.storage);

  final MemorySessionStorage storage;
  Object? logoutError;
  int logoutCalls = 0;

  @override
  Future<void> clearSession() => storage.clear();

  @override
  Future<UserSession> login({
    required String name,
    required String password,
  }) async {
    final session = UserSession(username: name, token: 'test-token');
    await storage.write(session);
    return session;
  }

  @override
  Future<void> logout({required String token}) async {
    logoutCalls++;
    final error = logoutError;
    if (error != null) throw error;
  }

  @override
  Future<UserSession?> readSession() => storage.read();
}

class FakeSession implements SessionSource {
  UserSession? current = const UserSession(
    username: 'demo',
    token: 'test-token',
  );
  int epochValue = 1;
  int unauthorizedCalls = 0;

  @override
  int get epoch => epochValue;

  @override
  Future<void> handleUnauthorized() async {
    unauthorizedCalls++;
    epochValue++;
    current = null;
  }

  @override
  bool get isAuthenticated => current != null;

  @override
  UserSession? get session => current;
}

class FakeChatRepository implements ChatRepository {
  final List<Completer<List<ChatMessage>>> fetches = [];
  final List<Completer<String>> sends = [];
  int sendCount = 0;
  Object? sendError;

  @override
  Future<List<ChatMessage>> fetchMessages({
    required String channel,
    required int limit,
    String? lastKnownId,
    required bool reverse,
    String? token,
  }) {
    final completer = Completer<List<ChatMessage>>();
    fetches.add(completer);
    return completer.future;
  }

  @override
  Future<String> sendText({
    required String from,
    required String to,
    required String text,
    required String token,
  }) {
    sendCount++;
    final error = sendError;
    if (error != null) return Future<String>.error(error);
    final completer = Completer<String>();
    sends.add(completer);
    return completer.future;
  }
}
