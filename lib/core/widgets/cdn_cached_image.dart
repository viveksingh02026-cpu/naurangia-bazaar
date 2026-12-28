import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:material_ui/material_ui.dart';

/// Bounded disk cache manager for Cloudflare Pages static photos on Android.
///
/// - Never uses `SharedPreferences`.
/// - Stores files on disk via `flutter_cache_manager` with strict limits:
///   up to [maxCacheObjects] files (default 300) and [stalePeriod] (default 7 days).
/// - On Web, the browser HTTP cache is used directly via `Image.network`.
class BazaarImageCacheManager {
  BazaarImageCacheManager._();

  static const String cacheKey = 'naurangiaBazaarCdnImages';
  static const int maxCacheObjects = 300;
  static const Duration stalePeriod = Duration(days: 7);

  static CacheManager? _instance;

  static CacheManager get instance {
    return _instance ??= CacheManager(
      Config(
        cacheKey,
        stalePeriod: stalePeriod,
        maxNrOfCacheObjects: maxCacheObjects,
      ),
    );
  }
}

/// Lazy-loading cached image widget for Cloudflare Pages static photos.
///
/// - On **Android**: disk-backed file cache via `CachedNetworkImage` +
///   [BazaarImageCacheManager] (serves images offline after first load).
/// - On **Web**: browser HTTP cache via `Image.network`.
/// - For legacy inline `data:image/...` URIs: renders via `Image.memory`.
class CdnCachedImage extends StatelessWidget {
  const CdnCachedImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
    this.cacheManager,
    this.memCacheWidth,
    this.memCacheHeight,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;

  /// Optional override used by tests to verify offline disk cache behavior.
  final BaseCacheManager? cacheManager;

  /// Optional decode size hints to keep RAM usage low on budget Android phones.
  final int? memCacheWidth;
  final int? memCacheHeight;

  Widget _defaultPlaceholder() {
    return placeholder ??
        Container(
          width: width,
          height: height,
          color: const Color(0xFFEDE7F6),
        );
  }

  Widget _defaultError() {
    return errorWidget ??
        Container(
          width: width,
          height: height,
          color: const Color(0xFFF3F0F7),
          alignment: Alignment.center,
          child: const Icon(
            Icons.storefront_rounded,
            color: Color(0xFF9E9E9E),
          ),
        );
  }

  Uint8List? _decodeDataUri(String raw) {
    final commaIdx = raw.indexOf(',');
    if (commaIdx == -1) return null;
    try {
      return base64Decode(raw.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = url.trim();
    Widget child;

    if (trimmed.isEmpty) {
      child = _defaultError();
    } else if (trimmed.startsWith('data:image/')) {
      final bytes = _decodeDataUri(trimmed);
      child = bytes != null
          ? Image.memory(
              bytes,
              width: width,
              height: height,
              fit: fit,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _defaultError(),
            )
          : _defaultError();
    } else if (kIsWeb) {
      // On Web, rely on the browser's built-in HTTP cache (zero SharedPreferences).
      child = Image.network(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, img, progress) =>
            progress == null ? img : _defaultPlaceholder(),
        errorBuilder: (_, _, _) => _defaultError(),
      );
    } else {
      // On Android / native, use bounded disk file cache (works offline).
      child = CachedNetworkImage(
        imageUrl: trimmed,
        cacheManager: cacheManager ?? BazaarImageCacheManager.instance,
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: memCacheWidth,
        memCacheHeight: memCacheHeight,
        placeholder: (_, _) => _defaultPlaceholder(),
        errorWidget: (_, _, _) => _defaultError(),
        useOldImageOnUrlChange: true,
      );
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: child,
      );
    }
    return child;
  }
}
