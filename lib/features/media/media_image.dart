import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/connectivity_source.dart';
import '../../core/network/media_urls.dart';
import '../../core/storage/thumbnail_cache.dart';
import '../../shared/context_l10n.dart';
import '../auth/auth_controller.dart';

class MediaImage extends StatelessWidget {
  const MediaImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.attempt = 0,
    this.onError,
    this.cacheThumbnail = false,
    this.cacheKey,
  });

  final String url;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int attempt;
  final VoidCallback? onError;
  final bool cacheThumbnail;
  final String? cacheKey;

  @override
  Widget build(BuildContext context) {
    if (cacheThumbnail && cacheKey != null && !MediaUrls.isMock(url)) {
      return _CachedThumb(
        url: url,
        link: cacheKey!,
        fit: fit,
        width: width,
        height: height,
        attempt: attempt,
        onError: onError,
      );
    }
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

class _CachedThumb extends StatefulWidget {
  const _CachedThumb({
    required this.url,
    required this.link,
    required this.fit,
    required this.attempt,
    this.width,
    this.height,
    this.onError,
  });

  final String url;
  final String link;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int attempt;
  final VoidCallback? onError;

  @override
  State<_CachedThumb> createState() => _CachedThumbState();
}

class _CachedThumbState extends State<_CachedThumb> {
  File? _file;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_CachedThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.attempt != widget.attempt) {
      _load();
    }
  }

  Future<void> _load() async {
    final account = context.read<AuthController>().session?.username;
    final cache = context.read<ThumbnailCache>();
    final online = context.read<ConnectivitySource>().isOnline;
    if (account == null) return;
    final existing = await cache.existing(account, widget.link);
    if (!mounted) return;
    if (existing != null) {
      setState(() {
        _file = existing;
        _failed = false;
      });
      return;
    }
    if (!online) {
      setState(() => _failed = true);
      widget.onError?.call();
      return;
    }
    final downloaded = await cache.download(account, widget.link, widget.url);
    if (!mounted) return;
    if (downloaded == null) {
      setState(() => _failed = true);
      widget.onError?.call();
      return;
    }
    setState(() {
      _file = downloaded;
      _failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    if (file != null) {
      return Image.file(
        file,
        key: ValueKey('${file.path}#${widget.attempt}'),
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        errorBuilder: (context, error, stackTrace) {
          return _ImageError(width: widget.width, height: widget.height);
        },
      );
    }
    if (_failed) {
      return _ImageError(width: widget.width, height: widget.height);
    }
    return SizedBox(
      width: widget.width,
      height: widget.height ?? 120,
      child: const Center(child: CircularProgressIndicator()),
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
