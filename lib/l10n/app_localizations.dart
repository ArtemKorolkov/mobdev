import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ru')];

  /// Название приложения
  ///
  /// In ru, this message translates to:
  /// **'Каналы'**
  String get appTitle;

  /// Заголовок экрана авторизации
  ///
  /// In ru, this message translates to:
  /// **'Вход'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Войдите, чтобы читать каналы и отправлять сообщения'**
  String get loginSubtitle;

  /// No description provided for @usernameLabel.
  ///
  /// In ru, this message translates to:
  /// **'Логин'**
  String get usernameLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In ru, this message translates to:
  /// **'Пароль'**
  String get passwordLabel;

  /// No description provided for @loginButton.
  ///
  /// In ru, this message translates to:
  /// **'Войти'**
  String get loginButton;

  /// No description provided for @showPassword.
  ///
  /// In ru, this message translates to:
  /// **'Показать пароль'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть пароль'**
  String get hidePassword;

  /// No description provided for @fieldRequired.
  ///
  /// In ru, this message translates to:
  /// **'Заполните поле'**
  String get fieldRequired;

  /// No description provided for @invalidCredentials.
  ///
  /// In ru, this message translates to:
  /// **'Неверный логин или пароль'**
  String get invalidCredentials;

  /// No description provided for @networkError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось связаться с сервером'**
  String get networkError;

  /// No description provided for @serverError.
  ///
  /// In ru, this message translates to:
  /// **'Сервис временно недоступен'**
  String get serverError;

  /// No description provided for @unknownError.
  ///
  /// In ru, this message translates to:
  /// **'Произошла ошибка. Попробуйте ещё раз'**
  String get unknownError;

  /// No description provided for @sessionExpired.
  ///
  /// In ru, this message translates to:
  /// **'Сессия завершена. Войдите снова.'**
  String get sessionExpired;

  /// No description provided for @checkingSession.
  ///
  /// In ru, this message translates to:
  /// **'Проверка сессии'**
  String get checkingSession;

  /// No description provided for @registrationHint.
  ///
  /// In ru, this message translates to:
  /// **'Регистрация выполняется на сайте сервера'**
  String get registrationHint;

  /// No description provided for @channelsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каналы'**
  String get channelsTitle;

  /// No description provided for @refresh.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get refresh;

  /// No description provided for @retry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get retry;

  /// No description provided for @logout.
  ///
  /// In ru, this message translates to:
  /// **'Выйти'**
  String get logout;

  /// No description provided for @logoutTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выход'**
  String get logoutTitle;

  /// No description provided for @logoutMessage.
  ///
  /// In ru, this message translates to:
  /// **'Выйти из аккаунта? Локальные данные этого пользователя будут удалены с устройства.'**
  String get logoutMessage;

  /// No description provided for @cancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancel;

  /// No description provided for @emptyChannels.
  ///
  /// In ru, this message translates to:
  /// **'Каналов пока нет'**
  String get emptyChannels;

  /// No description provided for @emptyChannelsHint.
  ///
  /// In ru, this message translates to:
  /// **'Канал появится в списке после первого сообщения в него'**
  String get emptyChannelsHint;

  /// No description provided for @selectChat.
  ///
  /// In ru, this message translates to:
  /// **'Выберите чат'**
  String get selectChat;

  /// No description provided for @loadOlder.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить предыдущие сообщения'**
  String get loadOlder;

  /// No description provided for @loadingOlder.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка предыдущих сообщений'**
  String get loadingOlder;

  /// No description provided for @noOlderMessages.
  ///
  /// In ru, this message translates to:
  /// **'Более ранних сообщений нет'**
  String get noOlderMessages;

  /// No description provided for @emptyChat.
  ///
  /// In ru, this message translates to:
  /// **'В этом канале пока нет сообщений'**
  String get emptyChat;

  /// No description provided for @messageHint.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение'**
  String get messageHint;

  /// No description provided for @send.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get send;

  /// No description provided for @sendingStatus.
  ///
  /// In ru, this message translates to:
  /// **'Отправляется'**
  String get sendingStatus;

  /// No description provided for @sentStatus.
  ///
  /// In ru, this message translates to:
  /// **'Отправлено'**
  String get sentStatus;

  /// No description provided for @unconfirmedStatus.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подтвердить отправку'**
  String get unconfirmedStatus;

  /// No description provided for @failedStatus.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось отправить'**
  String get failedStatus;

  /// No description provided for @retrySend.
  ///
  /// In ru, this message translates to:
  /// **'Повторить отправку'**
  String get retrySend;

  /// No description provided for @returnToEditor.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть в редактор'**
  String get returnToEditor;

  /// No description provided for @unconfirmedDialogTitle.
  ///
  /// In ru, this message translates to:
  /// **'Повторная отправка'**
  String get unconfirmedDialogTitle;

  /// No description provided for @unconfirmedDialogBody.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подтвердить отправку. Возможно, сообщение уже было доставлено. При повторной отправке оно может появиться в чате дважды. Повторить?'**
  String get unconfirmedDialogBody;

  /// No description provided for @repeatSend.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get repeatSend;

  /// No description provided for @editorNotEmpty.
  ///
  /// In ru, this message translates to:
  /// **'В поле уже есть новый текст. Неотправленное сообщение осталось в списке.'**
  String get editorNotEmpty;

  /// No description provided for @imageLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить изображение'**
  String get imageLoadError;

  /// No description provided for @imageRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить загрузку'**
  String get imageRetry;

  /// No description provided for @close.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get close;

  /// No description provided for @imageViewerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Изображение'**
  String get imageViewerTitle;

  /// No description provided for @openImage.
  ///
  /// In ru, this message translates to:
  /// **'Открыть изображение'**
  String get openImage;

  /// No description provided for @mockBanner.
  ///
  /// In ru, this message translates to:
  /// **'Демонстрационный режим: тестовые данные'**
  String get mockBanner;

  /// No description provided for @mockOffline.
  ///
  /// In ru, this message translates to:
  /// **'Имитировать обрыв сети'**
  String get mockOffline;

  /// No description provided for @mockDropResponse.
  ///
  /// In ru, this message translates to:
  /// **'Терять ответ при отправке'**
  String get mockDropResponse;

  /// No description provided for @mockForeign.
  ///
  /// In ru, this message translates to:
  /// **'Чужое сообщение'**
  String get mockForeign;

  /// No description provided for @demoCredentials.
  ///
  /// In ru, this message translates to:
  /// **'Демо-вход: demo / demo'**
  String get demoCredentials;

  /// No description provided for @backToChannels.
  ///
  /// In ru, this message translates to:
  /// **'К списку каналов'**
  String get backToChannels;

  /// No description provided for @closeChat.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть чат'**
  String get closeChat;

  /// No description provided for @loading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка'**
  String get loading;

  /// No description provided for @you.
  ///
  /// In ru, this message translates to:
  /// **'Вы'**
  String get you;

  /// No description provided for @unsupportedMessage.
  ///
  /// In ru, this message translates to:
  /// **'Неподдерживаемое сообщение'**
  String get unsupportedMessage;

  /// No description provided for @historyKept.
  ///
  /// In ru, this message translates to:
  /// **'Уже загруженные сообщения сохранены'**
  String get historyKept;

  /// No description provided for @loggedInAs.
  ///
  /// In ru, this message translates to:
  /// **'Вы вошли как {name}'**
  String loggedInAs(String name);

  /// No description provided for @messageFrom.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение от {name}'**
  String messageFrom(String name);

  /// No description provided for @channelSemantics.
  ///
  /// In ru, this message translates to:
  /// **'Канал {name}'**
  String channelSemantics(String name);

  /// No description provided for @cachedChannelsBanner.
  ///
  /// In ru, this message translates to:
  /// **'Показаны сохранённые каналы. Нет связи с сервером.'**
  String get cachedChannelsBanner;

  /// No description provided for @cachedHistoryBanner.
  ///
  /// In ru, this message translates to:
  /// **'Показаны сохранённые сообщения.'**
  String get cachedHistoryBanner;

  /// No description provided for @chatNotLoaded.
  ///
  /// In ru, this message translates to:
  /// **'Этот чат ещё не загружен'**
  String get chatNotLoaded;

  /// No description provided for @chatNotLoadedHint.
  ///
  /// In ru, this message translates to:
  /// **'Откройте канал при наличии интернета, чтобы сохранить историю'**
  String get chatNotLoadedHint;

  /// No description provided for @newMessages.
  ///
  /// In ru, this message translates to:
  /// **'Новые сообщения'**
  String get newMessages;

  /// No description provided for @queuedStatus.
  ///
  /// In ru, this message translates to:
  /// **'В очереди'**
  String get queuedStatus;

  /// No description provided for @editQueued.
  ///
  /// In ru, this message translates to:
  /// **'Изменить'**
  String get editQueued;

  /// No description provided for @deleteQueued.
  ///
  /// In ru, this message translates to:
  /// **'Удалить из очереди'**
  String get deleteQueued;

  /// No description provided for @editQueuedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Текст сообщения'**
  String get editQueuedTitle;

  /// No description provided for @save.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get save;

  /// No description provided for @muteChannel.
  ///
  /// In ru, this message translates to:
  /// **'Отключить уведомления канала'**
  String get muteChannel;

  /// No description provided for @unmuteChannel.
  ///
  /// In ru, this message translates to:
  /// **'Включить уведомления канала'**
  String get unmuteChannel;

  /// No description provided for @savedHistory.
  ///
  /// In ru, this message translates to:
  /// **'История сохранена на устройстве'**
  String get savedHistory;

  /// No description provided for @unreadCount.
  ///
  /// In ru, this message translates to:
  /// **'{count} непрочитанных'**
  String unreadCount(int count);

  /// No description provided for @originalNeedsInternet.
  ///
  /// In ru, this message translates to:
  /// **'Для полноразмерной картинки нужен интернет'**
  String get originalNeedsInternet;

  /// No description provided for @notificationsDenied.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления не разрешены. Счётчики непрочитанных продолжают работать.'**
  String get notificationsDenied;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
