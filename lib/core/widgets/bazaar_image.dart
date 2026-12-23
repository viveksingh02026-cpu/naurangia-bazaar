import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

/// Lightweight image widget optimized for slow connections and low-end devices.
/// Falls back immediately to a clean vector icon if [imageUrl] is empty or fails.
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

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.network(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.low,
        errorBuilder: (context, error, stackTrace) => placeholder,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return placeholder;
        },
      ),
    );
  }
}
