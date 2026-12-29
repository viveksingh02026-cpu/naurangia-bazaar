import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

/// Official Naurangia Bazaar raster brand logo backed by
/// `assets/images/app_logo.png`, with crisp vector fallback.
class NaurangiaAppLogo extends StatelessWidget {
  const NaurangiaAppLogo({
    super.key,
    this.size = 44,
    this.borderRadius = 12,
    this.fit = BoxFit.contain,
    this.backgroundColor = Colors.white,
  });

  final double size;
  final double borderRadius;
  final BoxFit fit;
  final Color backgroundColor;

  static const String assetPath = 'assets/images/app_logo.png';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: fit,
        errorBuilder: (_, _, _) => Center(
          child: NaurangiaBagIcon(size: size * 0.78),
        ),
      ),
    );
  }
}

/// Custom-painted Naurangia Bazaar shopping bag icon with bold italic 'N'
/// and green curved swoosh, matching the reference brand mark.
class NaurangiaBagIcon extends StatelessWidget {
  const NaurangiaBagIcon({
    super.key,
    this.size = 40,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 1.15,
      height: size,
      child: CustomPaint(
        painter: _NaurangiaBagPainter(),
      ),
    );
  }
}

class _NaurangiaBagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Bag handle loop at top
    final handlePaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = (h * 0.068).clamp(2.0, 4.5)
      ..strokeCap = StrokeCap.round;

    final handleRect = Rect.fromCenter(
      center: Offset(w * 0.50, h * 0.24),
      width: w * 0.34,
      height: h * 0.32,
    );
    canvas.drawArc(handleRect, 3.14159, 3.14159, false, handlePaint);

    // 2. Shopping bag body (slightly tapered rounded trapezoid)
    final bagPath = Path()
      ..moveTo(w * 0.23, h * 0.24)
      ..lineTo(w * 0.77, h * 0.24)
      ..quadraticBezierTo(w * 0.81, h * 0.24, w * 0.82, h * 0.29)
      ..lineTo(w * 0.87, h * 0.79)
      ..quadraticBezierTo(w * 0.88, h * 0.87, w * 0.80, h * 0.87)
      ..lineTo(w * 0.20, h * 0.87)
      ..quadraticBezierTo(w * 0.12, h * 0.87, w * 0.13, h * 0.79)
      ..lineTo(w * 0.18, h * 0.29)
      ..quadraticBezierTo(w * 0.19, h * 0.24, w * 0.23, h * 0.24)
      ..close();

    final bagPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF47099A), Color(0xFF6B18DF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(bagPath, bagPaint);

    // Subtle top cuff highlight on bag
    final cuffPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    final cuffRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.20, h * 0.255, w * 0.60, h * 0.08),
      Radius.circular(h * 0.04),
    );
    canvas.drawRRect(cuffRect, cuffPaint);

    // Handle grommet dots
    final dotPaint = Paint()..color = Colors.white.withValues(alpha: 0.9);
    canvas.drawCircle(Offset(w * 0.33, h * 0.30), h * 0.025, dotPaint);
    canvas.drawCircle(Offset(w * 0.67, h * 0.30), h * 0.025, dotPaint);

    // 3. Bold italic white 'N' inside the bag
    final nPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final nPath = Path()
      ..moveTo(w * 0.30, h * 0.73)
      ..lineTo(w * 0.37, h * 0.40)
      ..lineTo(w * 0.47, h * 0.40)
      ..lineTo(w * 0.56, h * 0.61)
      ..lineTo(w * 0.61, h * 0.40)
      ..lineTo(w * 0.70, h * 0.40)
      ..lineTo(w * 0.63, h * 0.73)
      ..lineTo(w * 0.53, h * 0.73)
      ..lineTo(w * 0.44, h * 0.52)
      ..lineTo(w * 0.39, h * 0.73)
      ..close();
    canvas.drawPath(nPath, nPaint);

    // 4. Dynamic green curved swoosh wrapping around bottom-left & mid-right
    final swooshPath = Path()
      ..moveTo(w * 0.92, h * 0.37)
      ..cubicTo(
        w * 0.66,
        h * 0.48,
        w * 0.25,
        h * 0.68,
        w * 0.14,
        h * 0.87,
      )
      ..cubicTo(
        w * 0.04,
        h * 0.96,
        w * 0.03,
        h * 0.74,
        w * 0.12,
        h * 0.60,
      )
      ..cubicTo(
        w * 0.07,
        h * 0.75,
        w * 0.09,
        h * 0.85,
        w * 0.18,
        h * 0.79,
      )
      ..cubicTo(
        w * 0.34,
        h * 0.66,
        w * 0.68,
        h * 0.48,
        w * 0.92,
        h * 0.37,
      )
      ..close();

    final swooshPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF28B414), Color(0xFF7BE818)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(swooshPath, swooshPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Centered brand header lockup: bag icon + two-tone 'Naurangia Bazaar' + italic tagline.
class NaurangiaHeaderLogo extends StatelessWidget {
  const NaurangiaHeaderLogo({
    super.key,
    required this.strings,
    this.compact = false,
  });

  final AppStrings strings;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 30.0 : 38.0;
    final titleFontSize = compact ? 15.0 : 18.5;

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              NaurangiaAppLogo(
                size: iconSize,
                borderRadius: compact ? 8 : 10,
              ),
              SizedBox(width: compact ? 6 : 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.brandTitleFirst,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: titleFontSize,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                      height: 0.98,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Text(
                    strings.brandTitleSecond,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: titleFontSize,
                      fontWeight: FontWeight.w800,
                      color: AppColors.secondary,
                      height: 1.02,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 2),
            Text(
              strings.tagline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.2,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
                color: AppColors.primaryDark,
                height: 1.1,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
