import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/connectivity_source.dart';
import '../../core/network/media_urls.dart';
import '../../shared/context_l10n.dart';
import 'media_image.dart';

/// Полноэкранный оригинал. Закрытие — системная кнопка «назад» или крестик.
class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({super.key, required this.imageUrl});

  final String imageUrl;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  int _attempt = 0;
  bool _failed = false;

  Future<void> _retry() async {
    if (!MediaUrls.isMock(widget.imageUrl)) {
      await NetworkImage(widget.imageUrl).evict();
    }
    if (!mounted) return;
    setState(() {
      _attempt++;
      _failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final online = context.watch<DeviceConnectivity>().isOnline;
    final needsNetwork = !online && !MediaUrls.isMock(widget.imageUrl);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l10n.imageViewerTitle),
        leading: IconButton(
          tooltip: l10n.close,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            if (needsNetwork)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.originalNeedsInternet,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              )
            else
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(
                    child: MediaImage(
                      url: widget.imageUrl,
                      fit: BoxFit.contain,
                      attempt: _attempt,
                      width: MediaQuery.sizeOf(context).width,
                      height: MediaQuery.sizeOf(context).height * 0.75,
                      onError: () {
                        if (!_failed && mounted) setState(() => _failed = true);
                      },
                    ),
                  ),
                ),
              ),
            if (_failed)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.imageRetry),
                  ),
                ),
              ),
            if (!MediaUrls.isMock(widget.imageUrl))
              Positioned(
                right: 12,
                bottom: 12,
                child: IconButton.filledTonal(
                  tooltip: l10n.imageRetry,
                  onPressed: _retry,
                  icon: const Icon(Icons.refresh),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
