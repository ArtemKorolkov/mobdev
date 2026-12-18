import 'package:channel_messenger/core/network/api_exceptions.dart';
import 'package:channel_messenger/features/auth/auth_controller.dart';
import 'package:channel_messenger/models/user_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  test(
    'несколько ответов 401 завершают сессию, но не стирают данные',
    () async {
      final storage = MemorySessionStorage()
        ..value = const UserSession(username: 'anna', token: 'test-token');
      final drafts = MemoryDraftStorage();
      await drafts.save('anna', 'a@channel', 'черновик');
      await drafts.save('boris', 'a@channel', 'чужой');
      final repository = FakeAuthRepository(storage);
      final controller = AuthController(repository: repository, drafts: drafts);
      await controller.restore();

      final first = controller.handleUnauthorized();
      final second = controller.handleUnauthorized();
      await Future.wait([first, second]);
      await controller.handleUnauthorized();

      expect(storage.clearCount, 1);
      expect(controller.isAuthenticated, isFalse);
      expect(controller.sessionEndedByServer, isTrue);
      expect(await drafts.read('anna', 'a@channel'), 'черновик');
      expect(await drafts.read('boris', 'a@channel'), 'чужой');
    },
  );

  test('выход удаляет локальные данные, даже если сервер недоступен', () async {
    final storage = MemorySessionStorage()
      ..value = const UserSession(username: 'anna', token: 'test-token');
    final drafts = MemoryDraftStorage();
    await drafts.save('anna', 'a@channel', 'черновик');
    final repository = FakeAuthRepository(storage)
      ..logoutError = const ApiException(code: ApiErrorCode.network);
    final controller = AuthController(repository: repository, drafts: drafts);
    await controller.restore();

    await controller.logout();

    expect(repository.logoutCalls, 1);
    expect(storage.clearCount, 1);
    expect(controller.status, AuthStatus.unauthenticated);
    expect(await drafts.read('anna', 'a@channel'), isNull);
  });

  test('повторное нажатие входа не запускает второй запрос', () async {
    final storage = MemorySessionStorage();
    final controller = AuthController(
      repository: _SlowAuthRepository(storage),
      drafts: MemoryDraftStorage(),
    );

    final first = controller.login('anna', 'secret');
    final second = controller.login('anna', 'secret');
    expect(await second, isFalse);
    expect(await first, isTrue);
    expect(storage.value?.username, 'anna');
  });
}

class _SlowAuthRepository extends FakeAuthRepository {
  _SlowAuthRepository(super.storage);

  @override
  Future<UserSession> login({
    required String name,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return super.login(name: name, password: password);
  }
}
