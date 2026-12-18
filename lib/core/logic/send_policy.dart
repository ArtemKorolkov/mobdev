import '../network/api_exceptions.dart';

/// Решает, какой черновик оставить после завершения отправки.
///
/// Снимок — текст, который ушёл на сервер. Текущий черновик — то, что
/// пользователь успел набрать, пока запрос выполнялся.
class DraftSendGuard {
  static String afterSuccess({
    required String snapshot,
    required String currentDraft,
  }) {
    if (currentDraft == snapshot) return '';
    return currentDraft;
  }

  static String afterFailure({
    required String snapshot,
    required String currentDraft,
  }) {
    if (currentDraft.trim().isEmpty || currentDraft == snapshot) {
      return snapshot;
    }
    return currentDraft;
  }
}

/// Неопределённый POST нельзя повторять без явного согласия пользователя.
/// Автоматически не повторяется ни один исход: повтор всегда ручной.
class SendRetryPolicy {
  static bool allowAutomaticRetry({required bool uncertain}) {
    if (uncertain) return false;
    return false;
  }

  static bool needsConfirmation({required bool uncertain}) => uncertain;
}

class SendFailureClassifier {
  static bool isUncertain(Object error) {
    if (error is ApiException) return error.uncertain;
    return true;
  }
}
