import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../data/messenger_api.dart';
import '../data/mock_messenger_api.dart';
import '../data/remote_messenger_api.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/auth_repository.dart';
import '../features/channels/channels_controller.dart';
import '../features/channels/channels_repository.dart';
import '../features/chat/chat_controller.dart';
import '../features/chat/chat_repository.dart';
import '../features/notifications/local_notifier.dart';
import '../features/notifications/message_poller.dart';
import '../features/notifications/notification_router.dart';
import '../features/queue/outbox_processor.dart';
import 'app_activity.dart';
import 'config/app_config.dart';
import 'network/api_client.dart';
import 'network/connectivity_source.dart';
import 'storage/draft_storage.dart';
import 'storage/local_store.dart';
import 'storage/secure_storage_service.dart';
import 'storage/sqlite_local_store.dart';
import 'storage/thumbnail_cache.dart';
import 'sync/channel_sync_gate.dart';

/// Собирает зависимости один раз при запуске.
class AppScope {
  AppScope({
    required this.config,
    required this.api,
    required this.auth,
    required this.channels,
    required this.chat,
    required this.store,
    required this.thumbs,
    required this.connectivity,
    required this.router,
    required this.notifier,
    required this.poller,
    required this.outbox,
    required this.activity,
  });

  final AppConfig config;
  final MessengerApi api;
  final AuthController auth;
  final ChannelsController channels;
  final ChatController chat;
  final LocalStore store;
  final ThumbnailCache thumbs;
  final ConnectivitySource connectivity;
  final NotificationRouter router;
  final LocalNotifier notifier;
  final MessagePoller poller;
  final OutboxProcessor outbox;
  final AppActivity activity;

  static Future<AppScope> create() async {
    final config = AppConfig.fromEnvironment();
    final drafts = DraftStorageService();
    final client = ApiClient(baseUrl: config.baseUrl);
    final MessengerApi api = config.useMockApi
        ? MockMessengerApi()
        : RemoteMessengerApi(client: client, baseUrl: config.baseUrl);
    final store = await SqliteLocalStore.open();
    final thumbs = await ThumbnailCache.open(dio: client.dio);
    final connectivity = DeviceConnectivity(
      mock: api is MockMessengerApi ? api : null,
    );
    await connectivity.start();
    final router = NotificationRouter();
    final notifier = PluginLocalNotifier(
      FlutterLocalNotificationsPlugin(),
      onTap: router.request,
    );
    late final MessagePoller poller;
    late final OutboxProcessor outbox;
    final auth = AuthController(
      repository: ApiAuthRepository(api: api, storage: SecureStorageService()),
      drafts: drafts,
      onAccountWipe: (username) async {
        await store.deleteAccount(username);
        await thumbs.deleteAccount(username);
        await notifier.cancelAll();
      },
    );
    client.onUnauthorized = auth.handleUnauthorized;
    final gate = ChannelSyncGate();
    final channels = ChannelsController(
      repository: ApiChannelsRepository(api: api),
      sessionSource: auth,
      store: store,
      connectivity: connectivity,
    );
    final chat = ChatController(
      repository: ApiChatRepository(api: api),
      drafts: drafts,
      sessionSource: auth,
      store: store,
      connectivity: connectivity,
      syncGate: gate,
      onUnreadChanged: channels.applyUnread,
    );
    final activity = AppActivity();
    poller = MessagePoller(
      session: auth,
      store: store,
      repository: ApiChatRepository(api: api),
      chat: chat,
      channels: channels,
      notifier: notifier,
      activity: activity,
      connectivity: connectivity,
      gate: gate,
    );
    outbox = OutboxProcessor(
      session: auth,
      store: store,
      repository: ApiChatRepository(api: api),
      chat: chat,
      activity: activity,
      connectivity: connectivity,
    );
    chat.onQueueChanged = outbox.kick;
    channels.onListReady = poller.check;
    if (api is MockMessengerApi) {
      var seenForeign = api.foreignTicks;
      api.addListener(() {
        if (api.foreignTicks == seenForeign) return;
        seenForeign = api.foreignTicks;
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 400), poller.check),
        );
      });
    }
    var preparedFor = '';
    auth.addListener(() {
      if (!auth.isAuthenticated) {
        channels.reset();
        chat.reset();
        poller.stop();
        outbox.pause();
        preparedFor = '';
        return;
      }
      outbox.resume();
      poller.start();
      final user = auth.session?.username ?? '';
      if (preparedFor == user) return;
      preparedFor = user;
      unawaited(() async {
        poller.notificationsAllowed = await notifier.requestPermission();
        await outbox.recoverAndKick();
        await poller.check();
      }());
    });
    activity.onResumed = () {
      if (!auth.isAuthenticated) return;
      poller.start();
      unawaited(poller.check());
      unawaited(outbox.kick());
    };
    activity.onPaused = poller.stop;
    activity.start();
    connectivity.changes.listen((online) {
      channels.onConnectivityChanged();
      if (!online || !auth.isAuthenticated) return;
      unawaited(poller.check());
      unawaited(channels.load());
      if (chat.channelName != null) unawaited(chat.refresh());
      unawaited(outbox.kick());
    });
    return AppScope(
      config: config,
      api: api,
      auth: auth,
      channels: channels,
      chat: chat,
      store: store,
      thumbs: thumbs,
      connectivity: connectivity,
      router: router,
      notifier: notifier,
      poller: poller,
      outbox: outbox,
      activity: activity,
    );
  }

  /// Уведомления не должны задерживать первое окно: плагин иногда долго отвечает.
  Future<void> prepareNotifications() async {
    final plugin = notifier;
    if (plugin is! PluginLocalNotifier) return;
    try {
      await plugin.initialize().timeout(const Duration(seconds: 8));
      final launch = await plugin.launchDetails().timeout(
        const Duration(seconds: 3),
      );
      if (launch != null) router.request(launch);
    } catch (_) {
      poller.notificationsAllowed = false;
    }
  }
}
