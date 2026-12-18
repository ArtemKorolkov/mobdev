import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/app_scope.dart';
import 'core/config/app_config.dart';
import 'core/network/connectivity_source.dart';
import 'core/storage/local_store.dart';
import 'core/storage/thumbnail_cache.dart';
import 'data/messenger_api.dart';
import 'data/mock_messenger_api.dart';
import 'features/notifications/notification_router.dart';
import 'features/auth/auth_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/channels/channels_controller.dart';
import 'features/chat/chat_controller.dart';
import 'features/home/messenger_shell.dart';
import 'l10n/app_localizations.dart';
import 'shared/context_l10n.dart';
import 'shared/widgets/loading_view.dart';

class ChannelMessengerApp extends StatelessWidget {
  const ChannelMessengerApp({super.key, required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppConfig>.value(value: scope.config),
        // Мок реализует и API, и ChangeNotifier. Обычный Provider.value
        // в отладке считает это ошибкой и рисует красный экран.
        InheritedProvider<MessengerApi>(
          create: (_) => scope.api,
          dispose: (_, _) {},
        ),
        ChangeNotifierProvider<AuthController>.value(value: scope.auth),
        ChangeNotifierProvider<ChannelsController>.value(value: scope.channels),
        ChangeNotifierProvider<ChatController>.value(value: scope.chat),
        Provider<LocalStore>.value(value: scope.store),
        Provider<ThumbnailCache>.value(value: scope.thumbs),
        ChangeNotifierProvider<DeviceConnectivity>.value(
          value: scope.connectivity as DeviceConnectivity,
        ),
        InheritedProvider<ConnectivitySource>(
          create: (_) => scope.connectivity,
          dispose: (_, _) {},
        ),
        ChangeNotifierProvider<NotificationRouter>.value(value: scope.router),
        if (scope.api is MockMessengerApi)
          ChangeNotifierProvider<MockMessengerApi>.value(
            value: scope.api as MockMessengerApi,
          ),
      ],
      child: const _AppView(),
    );
  }
}

class _AppView extends StatelessWidget {
  const _AppView();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: switch (auth.status) {
        AuthStatus.checking => const _Splash(),
        AuthStatus.authenticated => const MessengerShell(),
        AuthStatus.unauthenticated => const LoginScreen(),
      },
    );
  }

  ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0E6B62),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: LoadingView(message: context.l10n.checkingSession));
  }
}
