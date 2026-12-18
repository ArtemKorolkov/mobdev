import 'package:channel_messenger/core/logic/send_policy.dart';
import 'package:channel_messenger/core/network/api_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('новый текст не стирается, когда старая отправка завершилась', () {
    final draft = DraftSendGuard.afterSuccess(
      snapshot: 'Привет',
      currentDraft: 'Как дела?',
    );
    expect(draft, 'Как дела?');
  });

  test('если текст не менялся, черновик очищается', () {
    expect(
      DraftSendGuard.afterSuccess(snapshot: 'Привет', currentDraft: 'Привет'),
      isEmpty,
    );
    expect(
      DraftSendGuard.afterSuccess(snapshot: 'Привет', currentDraft: ''),
      isEmpty,
    );
  });

  test('при ошибке пустой редактор получает текст обратно', () {
    expect(
      DraftSendGuard.afterFailure(snapshot: 'Привет', currentDraft: ''),
      'Привет',
    );
  });

  test('неопределённый запрос нельзя повторять автоматически', () {
    expect(SendRetryPolicy.allowAutomaticRetry(uncertain: true), isFalse);
    expect(SendRetryPolicy.needsConfirmation(uncertain: true), isTrue);
    expect(
      SendFailureClassifier.isUncertain(
        const ApiException(code: ApiErrorCode.network, uncertain: true),
      ),
      isTrue,
    );
    expect(
      SendFailureClassifier.isUncertain(
        const ApiException(code: ApiErrorCode.network),
      ),
      isFalse,
    );
  });
}
