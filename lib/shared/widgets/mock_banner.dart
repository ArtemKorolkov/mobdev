import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/mock_messenger_api.dart';
import '../../features/channels/channels_controller.dart';
import '../context_l10n.dart';

/// Видно только в демонстрационном режиме. Настоящий API так не помечается.
class MockBanner extends StatelessWidget {
  const MockBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final api = context.watch<MockMessengerApi>();
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.science_outlined, color: scheme.onTertiaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.mockBanner,
                    style: TextStyle(color: scheme.onTertiaryContainer),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: Text(l10n.mockOffline),
                  selected: api.simulateOffline,
                  onSelected: api.toggleOffline,
                ),
                FilterChip(
                  label: Text(l10n.mockDropResponse),
                  selected: api.dropSendResponse,
                  onSelected: api.toggleDropSendResponse,
                ),
                ActionChip(
                  label: Text(l10n.mockForeign),
                  onPressed: () {
                    final selected = context
                        .read<ChannelsController>()
                        .selectedChannel;
                    final channel = selected == 'news@channel'
                        ? 'general@channel'
                        : 'news@channel';
                    api.pushForeignMessage(channel: channel);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
