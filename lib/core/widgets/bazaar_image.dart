import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/cdn_cached_image.dart';

/// Lightweight image widget optimized for slow connections and low-end devices.
/// Supports both HTTPS URLs and compressed raster `data:image/...;base64,...`
/// images stored in Firestore, falling back cleanly to a vector icon.
class BazaarImage extends StatelessWidget {
  const BazaarImage({
    super.key,
    required this.imageUrl,
    this.fallbackIcon = Icons.storefront_rounded,
    this.width,
    this.height,
    this.borderRadius = 12,
    this.fit = BoxFit.cover,
  });

  final String imageUrl;
  final IconData fallbackIcon;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;

  static final Map<String, Uint8List> _decodedCache = <String, Uint8List>{};
  static const int _maxCacheEntries = 60;

  static Uint8List? decodeDataUri(String dataUri) {
    final trimmed = dataUri.trim();
    if (!trimmed.startsWith('data:image/')) return null;

    final cached = _decodedCache[trimmed];
    if (cached != null) return cached;

    final markerIndex = trimmed.indexOf(';base64,');
    if (markerIndex == -1) return null;
    final payload = trimmed.substring(markerIndex + 8);
    if (payload.isEmpty) return null;

    try {
      final bytes = base64Decode(payload);
      if (_decodedCache.length >= _maxCacheEntries) {
        _decodedCache.remove(_decodedCache.keys.first);
      }
      _decodedCache[trimmed] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl.trim();
    final placeholder = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: Icon(
          fallbackIcon,
          color: AppColors.primary.withValues(alpha: 0.72),
          size: 28,
        ),
      ),
    );

    if (trimmed.isEmpty) {
      return placeholder;
    }

    if (trimmed.startsWith('data:image/')) {
      final bytes = decodeDataUri(trimmed);
      if (bytes == null || bytes.isEmpty) {
        return placeholder;
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.memory(
          bytes,
          width: width,
          height: height,
          fit: fit,
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => placeholder,
        ),
      );
    }

    String resolved = trimmed;
    if (resolved.startsWith('/') && AppConfig.cdnBaseUrl.trim().isNotEmpty) {
      final base = AppConfig.cdnBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
      resolved = '$base$resolved';
    }

    if (!resolved.startsWith('http://') && !resolved.startsWith('https://')) {
      return placeholder;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CdnCachedImage(
        url: resolved,
        width: width,
        height: height,
        fit: fit,
        placeholder: placeholder,
        errorWidget: placeholder,
      ),
    );
  }
}

Future<void> showBazaarImagePreviewDialog(
  BuildContext context, {
  required String imageUrl,
  required String title,
  String? subtitle,
}) async {
  final trimmed = imageUrl.trim();
  if (trimmed.isEmpty) return;
  final fullResUrl = trimmed.replaceFirst('/images/thumb/', '/images/full/');
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860, maxHeight: 680),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (subtitle != null && subtitle.trim().isNotEmpty)
                            Text(
                              subtitle,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: Container(
                  width: double.infinity,
                  color: const Color(0xFF161311),
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Center(
                      child: BazaarImage(
                        imageUrl: fullResUrl,
                        fit: BoxFit.contain,
                        borderRadius: 0,
                        fallbackIcon: Icons.broken_image_outlined,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
