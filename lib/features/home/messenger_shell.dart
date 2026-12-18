import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../shared/context_l10n.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/mock_banner.dart';
import '../auth/auth_controller.dart';
import '../channels/channels_controller.dart';
import '../channels/channels_screen.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_screen.dart';
import '../notifications/notification_router.dart';

/// Оболочка после входа.
///
/// Список каналов запрашивается один раз в initState, а не в build().
/// Поворот меняет только дерево виджетов: контроллеры живут выше и не
/// перезагружают сеть.
class MessengerShell extends StatefulWidget {
  const MessengerShell({super.key});

  @override
  State<MessengerShell> createState() => _MessengerShellState();
}

class _MessengerShellState extends State<MessengerShell> {
  final _chatKey = GlobalKey();
  NotificationRouter? _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ChannelsController>().ensureLoaded();
      _openFromNotification();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = context.read<NotificationRouter>();
    if (!identical(_router, router)) {
      _router?.removeListener(_openFromNotification);
      _router = router;
      router.addListener(_openFromNotification);
    }
  }

  @override
  void dispose() {
    _router?.removeListener(_openFromNotification);
    super.dispose();
  }

  Future<void> _openFromNotification() async {
    if (!mounted) return;
    final request = context.read<NotificationRouter>().pending;
    final user = context.read<AuthController>().session?.username;
    if (request == null || user == null) return;
    if (request.account != user) {
      context.read<NotificationRouter>().clear();
      return;
    }
    context.read<NotificationRouter>().clear();
    final chat = context.read<ChatController>();
    await chat.prepareDraft(user, request.channel);
    if (!mounted) return;
    await chat.openChannel(request.channel);
    if (!mounted) return;
    context.read<ChannelsController>().select(request.channel);
  }

  @override
  Widget build(BuildContext context) {
    final selected = context.watch<ChannelsController>().selectedChannel;
    final mock = context.watch<AppConfig>().useMockApi;
    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.read<ChannelsController>().clearSelection();
      },
      child: Column(
        children: [
          if (mock) const MockBanner(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final landscape =
                    MediaQuery.orientationOf(context) == Orientation.landscape;
                if (!landscape) {
                  return _Portrait(chatKey: _chatKey, selected: selected);
                }
                return _Landscape(
                  chatKey: _chatKey,
                  selected: selected,
                  maxWidth: constraints.maxWidth,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.chatKey, required this.selected});

  final GlobalKey chatKey;
  final String? selected;

  @override
  Widget build(BuildContext context) {
    if (selected == null) return const ChannelsScreen();
    return ChatScreen(key: chatKey, channelName: selected!, landscape: false);
  }
}

class _Landscape extends StatelessWidget {
  const _Landscape({
    required this.chatKey,
    required this.selected,
    required this.maxWidth,
  });

  final GlobalKey chatKey;
  final String? selected;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final paneWidth = math.min(360.0, math.max(240.0, maxWidth * 0.38));
    return Row(
      children: [
        SizedBox(width: paneWidth, child: const ChannelsScreen(embedded: true)),
        const VerticalDivider(width: 1),
        Expanded(
          child: selected == null
              ? EmptyView(title: l10n.selectChat, icon: Icons.chat_outlined)
              : ChatScreen(
                  key: chatKey,
                  channelName: selected!,
                  landscape: true,
                ),
        ),
      ],
    );
  }
}
