import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/chat_message.dart';
import '../../shared/context_l10n.dart';
import '../../shared/format_time.dart';
import '../media/media_image.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.imageUrl,
    this.onOpenImage,
    this.onRetry,
    this.onReturnToEditor,
    this.onEdit,
    this.onDelete,
  });

  final ChatMessage message;
  final bool isMine;
  final String? imageUrl;
  final VoidCallback? onOpenImage;
  final VoidCallback? onRetry;
  final VoidCallback? onReturnToEditor;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final background = isMine
        ? scheme.primaryContainer
        : scheme.surfaceContainerHighest;
    final foreground = isMine ? scheme.onPrimaryContainer : scheme.onSurface;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.78;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth.clamp(220, 520)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isMine ? 18 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 18),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isMine)
                  Text(
                    message.from,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                _Content(
                  message: message,
                  foreground: foreground,
                  imageUrl: imageUrl,
                  onOpenImage: onOpenImage,
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (message.sentAt != null)
                      Text(
                        formatMessageTime(message.sentAt!),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: foreground.withValues(alpha: 0.75),
                        ),
                      ),
                    if (isMine && message.status != SendStatus.sent) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _statusText(l10n, message),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: message.status == SendStatus.sent
                                    ? foreground
                                    : scheme.error,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (isMine && message.status == SendStatus.queued)
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton(
                        onPressed: onEdit,
                        child: Text(l10n.editQueued),
                      ),
                      TextButton(
                        onPressed: onDelete,
                        child: Text(l10n.deleteQueued),
                      ),
                    ],
                  ),
                if (isMine &&
                    (message.status == SendStatus.failed ||
                        message.status == SendStatus.unconfirmed))
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton(
                        onPressed: onRetry,
                        child: Text(l10n.retrySend),
                      ),
                      if (message.status == SendStatus.failed)
                        TextButton(
                          onPressed: onReturnToEditor,
                          child: Text(l10n.returnToEditor),
                        ),
                      TextButton(
                        onPressed: onDelete,
                        child: Text(l10n.deleteQueued),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _statusText(AppLocalizations l10n, ChatMessage message) {
    switch (message.status) {
      case SendStatus.queued:
        return l10n.queuedStatus;
      case SendStatus.sending:
        return l10n.sendingStatus;
      case SendStatus.sent:
        return l10n.sentStatus;
      case SendStatus.unconfirmed:
        return l10n.unconfirmedStatus;
      case SendStatus.failed:
        return l10n.failedStatus;
    }
  }
}

class _Content extends StatelessWidget {
  const _Content({
    required this.message,
    required this.foreground,
    required this.imageUrl,
    required this.onOpenImage,
  });

  final ChatMessage message;
  final Color foreground;
  final String? imageUrl;
  final VoidCallback? onOpenImage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (message.body.kind) {
      case MessageKind.text:
        return Text(
          message.body.text,
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: foreground),
        );
      case MessageKind.image:
        final url = imageUrl;
        if (url == null) {
          return Text(l10n.unsupportedMessage);
        }
        return Semantics(
          button: true,
          label: l10n.openImage,
          child: InkWell(
            onTap: onOpenImage,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: MediaImage(
                url: url,
                width: 220,
                height: 150,
                cacheThumbnail: true,
                cacheKey: message.body.imageLink,
              ),
            ),
          ),
        );
      case MessageKind.unsupported:
        return Text(l10n.unsupportedMessage);
    }
  }
}
