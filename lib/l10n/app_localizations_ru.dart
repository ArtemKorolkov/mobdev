// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Каналы';

  @override
  String get loginTitle => 'Вход';

  @override
  String get loginSubtitle =>
      'Войдите, чтобы читать каналы и отправлять сообщения';

  @override
  String get usernameLabel => 'Логин';

  @override
  String get passwordLabel => 'Пароль';

  @override
  String get loginButton => 'Войти';

  @override
  String get showPassword => 'Показать пароль';

  @override
  String get hidePassword => 'Скрыть пароль';

  @override
  String get fieldRequired => 'Заполните поле';

  @override
  String get invalidCredentials => 'Неверный логин или пароль';

  @override
  String get networkError => 'Не удалось связаться с сервером';

  @override
  String get serverError => 'Сервис временно недоступен';

  @override
  String get unknownError => 'Произошла ошибка. Попробуйте ещё раз';

  @override
  String get sessionExpired => 'Сессия завершена. Войдите снова.';

  @override
  String get checkingSession => 'Проверка сессии';

  @override
  String get registrationHint => 'Регистрация выполняется на сайте сервера';

  @override
  String get channelsTitle => 'Каналы';

  @override
  String get refresh => 'Обновить';

  @override
  String get retry => 'Повторить';

  @override
  String get logout => 'Выйти';

  @override
  String get logoutTitle => 'Выход';

  @override
  String get logoutMessage =>
      'Выйти из аккаунта? Локальные данные этого пользователя будут удалены с устройства.';

  @override
  String get cancel => 'Отмена';

  @override
  String get emptyChannels => 'Каналов пока нет';

  @override
  String get emptyChannelsHint =>
      'Канал появится в списке после первого сообщения в него';

  @override
  String get selectChat => 'Выберите чат';

  @override
  String get loadOlder => 'Загрузить предыдущие сообщения';

  @override
  String get loadingOlder => 'Загрузка предыдущих сообщений';

  @override
  String get noOlderMessages => 'Более ранних сообщений нет';

  @override
  String get emptyChat => 'В этом канале пока нет сообщений';

  @override
  String get messageHint => 'Сообщение';

  @override
  String get send => 'Отправить';

  @override
  String get sendingStatus => 'Отправляется';

  @override
  String get sentStatus => 'Отправлено';

  @override
  String get unconfirmedStatus => 'Не удалось подтвердить отправку';

  @override
  String get failedStatus => 'Не удалось отправить';

  @override
  String get retrySend => 'Повторить отправку';

  @override
  String get returnToEditor => 'Вернуть в редактор';

  @override
  String get unconfirmedDialogTitle => 'Повторная отправка';

  @override
  String get unconfirmedDialogBody =>
      'Не удалось подтвердить отправку. Возможно, сообщение уже было доставлено. При повторной отправке оно может появиться в чате дважды. Повторить?';

  @override
  String get repeatSend => 'Повторить';

  @override
  String get editorNotEmpty =>
      'В поле уже есть новый текст. Неотправленное сообщение осталось в списке.';

  @override
  String get imageLoadError => 'Не удалось загрузить изображение';

  @override
  String get imageRetry => 'Повторить загрузку';

  @override
  String get close => 'Закрыть';

  @override
  String get imageViewerTitle => 'Изображение';

  @override
  String get openImage => 'Открыть изображение';

  @override
  String get mockBanner => 'Демонстрационный режим: тестовые данные';

  @override
  String get mockOffline => 'Имитировать обрыв сети';

  @override
  String get mockDropResponse => 'Терять ответ при отправке';

  @override
  String get mockForeign => 'Чужое сообщение';

  @override
  String get demoCredentials => 'Демо-вход: demo / demo';

  @override
  String get backToChannels => 'К списку каналов';

  @override
  String get closeChat => 'Закрыть чат';

  @override
  String get loading => 'Загрузка';

  @override
  String get you => 'Вы';

  @override
  String get unsupportedMessage => 'Неподдерживаемое сообщение';

  @override
  String get historyKept => 'Уже загруженные сообщения сохранены';

  @override
  String loggedInAs(String name) {
    return 'Вы вошли как $name';
  }

  @override
  String messageFrom(String name) {
    return 'Сообщение от $name';
  }

  @override
  String channelSemantics(String name) {
    return 'Канал $name';
  }

  @override
  String get cachedChannelsBanner =>
      'Показаны сохранённые каналы. Нет связи с сервером.';

  @override
  String get cachedHistoryBanner => 'Показаны сохранённые сообщения.';

  @override
  String get chatNotLoaded => 'Этот чат ещё не загружен';

  @override
  String get chatNotLoadedHint =>
      'Откройте канал при наличии интернета, чтобы сохранить историю';

  @override
  String get newMessages => 'Новые сообщения';

  @override
  String get queuedStatus => 'В очереди';

  @override
  String get editQueued => 'Изменить';

  @override
  String get deleteQueued => 'Удалить из очереди';

  @override
  String get editQueuedTitle => 'Текст сообщения';

  @override
  String get save => 'Сохранить';

  @override
  String get muteChannel => 'Отключить уведомления канала';

  @override
  String get unmuteChannel => 'Включить уведомления канала';

  @override
  String get savedHistory => 'История сохранена на устройстве';

  @override
  String unreadCount(int count) {
    return '$count непрочитанных';
  }

  @override
  String get originalNeedsInternet =>
      'Для полноразмерной картинки нужен интернет';

  @override
  String get notificationsDenied =>
      'Уведомления не разрешены. Счётчики непрочитанных продолжают работать.';
}
