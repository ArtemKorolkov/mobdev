import 'package:channel_messenger/core/network/media_urls.dart';
import 'package:channel_messenger/core/network/post_id_parser.dart';
import 'package:channel_messenger/core/network/token_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('токен из text/plain не требует JSON', () {
    final token = TokenParser.parse(body: '3fake-token-value-12345678');
    expect(token, '3fake-token-value-12345678');
  });

  test('токен можно взять из JSON-объекта, если сервер так ответит', () {
    expect(
      TokenParser.parse(body: {'token': 'fake-json-token'}),
      'fake-json-token',
    );
  });

  test('id поста читается из простого текста', () {
    expect(PostIdParser.parse('11989'), '11989');
    expect(PostIdParser.parse({'id': 15}), '15');
  });

  test('пути картинок не получают второй thumb или img', () {
    const base = 'https://faerytea.name/';
    expect(
      MediaUrls.thumbnail(base, 'tool/tmp/scala-spiral.png'),
      'https://faerytea.name/thumb/tool/tmp/scala-spiral.png',
    );
    expect(
      MediaUrls.original(base, '/img/tool/tmp/scala-spiral.png'),
      'https://faerytea.name/img/tool/tmp/scala-spiral.png',
    );
    expect(
      MediaUrls.thumbnail(base, 'https://faerytea.name/thumb/a/b.png'),
      'https://faerytea.name/thumb/a/b.png',
    );
    expect(
      MediaUrls.build(base, 'img', 'BOOM#1/pic.png'),
      'https://faerytea.name/img/BOOM%231/pic.png',
    );
  });
}
