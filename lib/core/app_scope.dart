import '../data/messenger_api.dart';
import '../data/mock_messenger_api.dart';
import '../data/remote_messenger_api.dart';
import '../features/auth/auth_controller.dart';
import '../features/auth/auth_repository.dart';
import '../features/channels/channels_controller.dart';
import '../features/channels/channels_repository.dart';
import '../features/chat/chat_controller.dart';
import '../features/chat/chat_repository.dart';
import 'config/app_config.dart';
import 'network/api_client.dart';
import 'storage/draft_storage.dart';
import 'storage/secure_storage_service.dart';

/// Собирает зависимости один раз при запуске.
class AppScope {
  AppScope({
    required this.config,
    required this.api,
    required this.auth,
    required this.channels,
    required this.chat,
  });

  final AppConfig config;
  final MessengerApi api;
  final AuthController auth;
  final ChannelsController channels;
  final ChatController chat;

  static Future<AppScope> create() async {
    final config = AppConfig.fromEnvironment();
    final drafts = DraftStorageService();
    final client = ApiClient(baseUrl: config.baseUrl);
    final MessengerApi api = config.useMockApi
        ? MockMessengerApi()
        : RemoteMessengerApi(client: client, baseUrl: config.baseUrl);
    final auth = AuthController(
      repository: ApiAuthRepository(api: api, storage: SecureStorageService()),
      drafts: drafts,
    );
    client.onUnauthorized = auth.handleUnauthorized;
    final channels = ChannelsController(
      repository: ApiChannelsRepository(api: api),
      sessionSource: auth,
    );
    final chat = ChatController(
      repository: ApiChatRepository(api: api),
      drafts: drafts,
      sessionSource: auth,
    );
    auth.addListener(() {
      if (!auth.isAuthenticated) {
        channels.reset();
        chat.reset();
      }
    });
    return AppScope(
      config: config,
      api: api,
      auth: auth,
      channels: channels,
      chat: chat,
    );
  }
}
