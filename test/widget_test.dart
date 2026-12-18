import 'package:channel_messenger/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('страница истории не больше 20 сообщений', () {
    expect(AppConfig.pageSize, 20);
  });
}
