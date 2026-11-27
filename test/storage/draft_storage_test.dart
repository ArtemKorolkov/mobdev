import 'package:channel_messenger/core/storage/draft_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'черновик сохраняется и читается после нового экземпляра хранилища',
    () async {
      final first = DraftStorageService();
      await first.save('anna', 'a@channel', 'Привет');
      await first.save('anna', 'b@channel', 'Как дела?');

      final second = DraftStorageService();
      expect(await second.read('anna', 'a@channel'), 'Привет');
      expect(await second.read('anna', 'b@channel'), 'Как дела?');
    },
  );

  test('черновики разных пользователей не смешиваются', () async {
    final storage = DraftStorageService();
    await storage.save('anna', 'a@channel', 'секрет Анны');
    await storage.save('boris', 'a@channel', 'текст Бориса');

    expect(await storage.read('anna', 'a@channel'), 'секрет Анны');
    expect(await storage.read('boris', 'a@channel'), 'текст Бориса');
    expect(
      (await storage.readAll('anna')).containsValue('текст Бориса'),
      isFalse,
    );
  });

  test('очистка удаляет только данные текущего пользователя', () async {
    final storage = DraftStorageService();
    await storage.save('anna', 'a@channel', 'Привет');
    await storage.save('boris', 'a@channel', 'Как дела?');

    await storage.clearUser('anna');

    expect(await storage.read('anna', 'a@channel'), isNull);
    expect(await storage.read('boris', 'a@channel'), 'Как дела?');
  });
}
