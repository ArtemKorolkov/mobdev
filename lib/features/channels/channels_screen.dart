import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../shared/context_l10n.dart';
import '../../shared/error_text.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../auth/auth_controller.dart';
import '../chat/chat_controller.dart';
import 'channels_controller.dart';

class ChannelsScreen extends StatelessWidget {
  const ChannelsScreen({super.key, this.embedded = false});

  final bool embedded;

  Future<void> _open(BuildContext context, String name) async {
    final auth = context.read<AuthController>();
    final chat = context.read<ChatController>();
    final user = auth.session?.username;
    if (user != null) await chat.prepareDraft(user, name);
    if (!context.mounted) return;
    await chat.openChannel(name);
    if (!context.mounted) return;
    context.read<ChannelsController>().select(name);
  }

  Future<void> _logout(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.logoutTitle),
        content: Text(l10n.logoutMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.logout),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<AuthController>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final auth = context.watch<AuthController>();
    final channels = context.watch<ChannelsController>();
    final username = auth.session?.username;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.channelsTitle),
            if (username != null)
              Text(
                l10n.loggedInAs(username),
                style: Theme.of(context).textTheme.labelMedium,
              ),
          ],
        ),
        actions: [
          if (channels.isRefreshing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: l10n.refresh,
              onPressed: channels.load,
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            tooltip: l10n.logout,
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _Body(embedded: embedded, onOpen: (name) => _open(context, name)),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.embedded, required this.onOpen});

  final bool embedded;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final channels = context.watch<ChannelsController>();
    if (channels.isLoading && channels.channels.isEmpty) {
      return const LoadingView();
    }
    if (channels.errorCode != null && channels.channels.isEmpty) {
      return ErrorView(
        message: errorText(l10n, channels.errorCode!),
        onRetry: channels.load,
      );
    }
    if (channels.channels.isEmpty) {
      return EmptyView(
        title: l10n.emptyChannels,
        hint: l10n.emptyChannelsHint,
        icon: Icons.tag,
      );
    }
    return RefreshIndicator(
      onRefresh: channels.load,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(12, 12, 12, embedded ? 12 : 24),
        itemCount: channels.channels.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final name = channels.channels[index];
          final selected = name == channels.selectedChannel;
          return _ChannelCard(
            name: name,
            selected: selected,
            onTap: () => onOpen(name),
          );
        },
      ),
    );
  }
}

class _ChannelCard extends StatelessWidget {
  const _ChannelCard({
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      label: l10n.channelSemantics(name),
      child: Material(
        color: selected
            ? scheme.secondaryContainer
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  child: const Icon(Icons.tag),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (selected) Icon(Icons.check, color: scheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
