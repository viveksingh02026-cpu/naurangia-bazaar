import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/stock_status.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

class StockBadge extends StatelessWidget {
  const StockBadge({
    super.key,
    required this.status,
    required this.strings,
  });

  final StockStatus status;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      StockStatus.inStock => (
          AppColors.inStockBg,
          AppColors.inStock,
          Icons.check_circle_outline_rounded,
        ),
      StockStatus.lowStock => (
          AppColors.lowStockBg,
          AppColors.lowStock,
          Icons.timelapse_rounded,
        ),
      StockStatus.outOfStock => (
          AppColors.outOfStockBg,
          AppColors.outOfStock,
          Icons.remove_circle_outline_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            strings.stockLabel(status),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

IconData categoryIconForKey(String key) {
  switch (key.trim().toLowerCase()) {
    case 'grocery':
    case 'kirana':
      return Icons.shopping_basket_rounded;
    case 'mobiles':
    case 'mobile':
    case 'phones':
      return Icons.smartphone_rounded;
    case 'fashion':
    case 'clothing':
    case 'garments':
      return Icons.checkroom_rounded;
    case 'home':
    case 'kitchen':
    case 'home_kitchen':
      return Icons.kitchen_rounded;
    case 'vegetables':
    case 'produce':
      return Icons.eco_rounded;
    case 'dairy':
      return Icons.local_drink_rounded;
    case 'bakery':
    case 'snacks':
      return Icons.bakery_dining_rounded;
    case 'pharmacy':
    case 'medical':
      return Icons.medical_services_rounded;
    case 'hardware':
    case 'tools':
      return Icons.handyman_rounded;
    case 'electronics':
      return Icons.electrical_services_rounded;
    case 'beauty':
    case 'cosmetics':
      return Icons.face_retouching_natural_rounded;
    case 'stationery':
    case 'books':
      return Icons.menu_book_rounded;
    case 'agriculture':
    case 'seeds':
      return Icons.agriculture_rounded;
    default:
      return Icons.category_rounded;
  }
}
