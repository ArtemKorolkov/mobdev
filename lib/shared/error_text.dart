import '../core/network/api_exceptions.dart';
import '../l10n/app_localizations.dart';

String errorText(AppLocalizations l10n, ApiErrorCode code) {
  switch (code) {
    case ApiErrorCode.invalidCredentials:
      return l10n.invalidCredentials;
    case ApiErrorCode.network:
      return l10n.networkError;
    case ApiErrorCode.server:
      return l10n.serverError;
    case ApiErrorCode.unauthorized:
      return l10n.sessionExpired;
    case ApiErrorCode.unknown:
      return l10n.unknownError;
  }
}
