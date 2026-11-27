import 'package:flutter/material.dart';

import '../../core/network/media_urls.dart';
import '../../shared/context_l10n.dart';

class MediaImage extends StatelessWidget {
  const MediaImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.attempt = 0,
    this.onError,
  });

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int attempt;
  final VoidCallback? onError;

  @override
  Widget build(BuildContext context) {
    if (MediaUrls.isMock(url)) {
      final broken = url == 'mock://broken';
      if (broken) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onError?.call());
      }
      return _MockPicture(
        url: url,
        width: width,
        height: height,
        broken: broken,
      );
    }
    return Image.network(
      url,
      key: ValueKey('$url#$attempt'),
      width: width,
      height: height,
      fit: fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: width,
          height: height ?? 120,
          child: const Center(child: CircularProgressIndicator()),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onError?.call());
        return _ImageError(width: width, height: height);
      },
    );
  }
}

class _MockPicture extends StatelessWidget {
  const _MockPicture({
    required this.url,
    required this.broken,
    this.width,
    this.height,
  });

  final String url;
  final bool broken;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (broken) return _ImageError(width: width, height: height);
    return Container(
      width: width,
      height: height,
      color: scheme.secondaryContainer,
      alignment: Alignment.center,
      child: Icon(
        Icons.landscape_outlined,
        size: 56,
        color: scheme.onSecondaryContainer,
      ),
    );
  }
}

class _ImageError extends StatelessWidget {
  const _ImageError({this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      width: width,
      height: height ?? 120,
      color: Theme.of(context).colorScheme.errorContainer,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Text(l10n.imageLoadError, textAlign: TextAlign.center),
    );
  }
}
