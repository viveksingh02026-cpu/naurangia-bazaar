import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/customer/widgets/support_chat_sheet.dart';
import 'package:naurangia_bazaar/features/seller/ai/seller_ai_assistant_screen.dart';
import 'package:naurangia_bazaar/features/seller/seller_product_form_dialog.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class SellerDashboardTab extends ConsumerWidget {
  const SellerDashboardTab({
    super.key,
    required this.sellerUid,
    required this.shopId,
    required this.onSwitchTab,
  });

  final String sellerUid;
  final String shopId;
  final ValueChanged<int> onSwitchTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final shopAsync = ref.watch(sellerShopProvider(shopId));
    final productsAsync = ref.watch(sellerProductsProvider(shopId));
    final ordersAsync = ref.watch(sellerOrdersProvider(shopId));
    final reviewsAsync = ref.watch(sellerReviewsProvider(shopId));
    final categories =
        ref.watch(activeCategoriesProvider).value ?? const <MarketCategory>[];

    if (shopAsync.isLoading && productsAsync.isLoading) {
      return AppLoadingState(message: strings.loading);
    }

    final shop = shopAsync.value;
    final products = productsAsync.value ?? const <Product>[];
    final orders = ordersAsync.value ?? const <BazaarOrder>[];
    final reviews = reviewsAsync.value ?? const <Review>[];

    final nonCancelledOrders =
        orders.where((o) => o.status != OrderStatus.cancelled).toList();
    final totalEarnings = nonCancelledOrders.fold<double>(
      0.0,
      (total, o) => total + o.totalAmount,
    );
    final avgRating = reviews.isEmpty
        ? (shop?.ratingAvg ?? 0.0)
        : reviews.map((r) => r.rating).reduce((a, b) => a + b) / reviews.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Shop Summary Card
        if (shop != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Stack(
                        children: [
                          BazaarImage(
                            imageUrl: shop.imageUrl,
                            width: 58,
                            height: 58,
                            borderRadius: 16,
                            fallbackIcon: Icons.storefront_rounded,
                          ),
                          if (shop.isApproved)
                            const Positioned(
                              right: -1,
                              bottom: -1,
                              child: CircleAvatar(
                                radius: 10,
                                backgroundColor: AppColors.secondary,
                                child: Icon(
                                  Icons.check,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              shop.localizedName(strings.languageCode),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '📍 ${shop.areaName} • ${shop.isApproved ? "Verified Shop" : "Pending Verification"}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: shop.isOpen,
                        activeThumbColor: AppColors.secondary,
                        onChanged: (v) {
                          ref.read(shopRepositoryProvider).updateShopBySeller(
                                sellerUid: sellerUid,
                                shop: shop.copyWith(isOpen: v),
                              );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: shop.isOpen
                                ? AppColors.secondarySoft
                                : AppColors.redSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            shop.isOpen ? strings.openNow : strings.closedNow,
                            style: TextStyle(
                              color: shop.isOpen
                                  ? AppColors.inStock
                                  : AppColors.red,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => onSwitchTab(3),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: Text(
                            strings.isHindi
                                ? 'दुकान विवरण बदलें'
                                : 'Edit Shop Details',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF3ECFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.schedule_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    strings.isHindi
                        ? 'यहाँ आपको तुरंत ताज़ा डेटा दिखता है। ग्राहक ऐप में आपके बदलाव (नया सामान, भाव या फ़ोटो) लगभग 3 घंटे में दिखेंगे।'
                        : 'You always see live data here. Changes to products, prices, or photos appear to customers in about 3 hours.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 14),
        // 4 Live KPI Cards
        FeatureGate(
          featureKey: 'seller.kpis',
          shopId: shopId,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 700 ? 4 : 2;
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: cols == 4 ? 1.5 : 1.75,
                children: [
                  _SellerKpiTile(
                    icon: Icons.inventory_2_rounded,
                    accent: AppColors.primary,
                    label: strings.isHindi ? 'कुल उत्पाद' : 'Total Products',
                    value: '${products.length}',
                  ),
                  _SellerKpiTile(
                    icon: Icons.receipt_long_rounded,
                    accent: AppColors.secondaryDark,
                    label: strings.isHindi ? 'कुल ऑर्डर' : 'Total Orders',
                    value: '${orders.length}',
                  ),
                  _SellerKpiTile(
                    icon: Icons.currency_rupee_rounded,
                    accent: AppColors.blue,
                    label: strings.isHindi ? 'कुल कमाई' : 'Total Earnings',
                    value: AppFormatters.formatPrice(totalEarnings),
                  ),
                  _SellerKpiTile(
                    icon: Icons.star_rounded,
                    accent: AppColors.orangeDark,
                    label: strings.isHindi ? 'दुकान रेटिंग' : 'Shop Rating',
                    value: reviews.isEmpty
                        ? 'New'
                        : '${avgRating.toStringAsFixed(1)} ★',
                  ),
                ],
              );
            },
          ),
        ),

        const SizedBox(height: 14),
        // Naurangia AI Product Assistant Entry Card
        FeatureGate(
          featureKey: 'seller.ai_assist',
          shopId: shopId,
          child: Card(
            color: AppColors.primarySoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.25)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primary,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.isHindi
                              ? 'नौरंगिया AI उत्पाद सहायक'
                              : 'Naurangia AI Product Assistant',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          strings.isHindi
                              ? 'Excel, CSV, PDF, ZIP या फ़ोटो से मिनटों में उत्पाद जोड़ें।'
                              : 'Bulk list products from Excel, CSV, PDF, ZIP or photos with AI.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SellerAiAssistantScreen(
                          overrideSellerUid: sellerUid,
                          overrideShopId: shopId,
                        ),
                      ),
                    ),
                    child: Text(strings.isHindi ? 'खोलें' : 'Launch AI'),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 14),
        // Grow Business Banner
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: AppColors.purpleGradient,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.trending_up_rounded, color: Colors.white, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.isHindi
                          ? 'अपनी दुकान ऑनलाइन बढ़ाएँ!'
                          : 'Grow Your Local Shop!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.isHindi
                          ? 'साफ फ़ोटो व MRP छूट जोड़ने से ग्राहक तेजी से ऑर्डर करते हैं।'
                          : 'Add clear product photos, MRP discounts & UPI QR to boost customer trust.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        // Dashed Add New Product CTA
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => showSellerProductFormDialog(
            context: context,
            ref: ref,
            sellerUid: sellerUid,
            shopId: shopId,
            categories: categories,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.add_circle_outline_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  strings.isHindi ? 'नया उत्पाद जोड़ें' : 'Add New Product',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                strings.isHindi
                    ? 'मेरे उत्पाद (${products.length})'
                    : 'Recent Products',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              onPressed: () => onSwitchTab(1),
              child: Text(strings.viewAll),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (products.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                strings.isHindi
                    ? 'अभी कोई उत्पाद नहीं जोड़ा गया है।'
                    : 'No products added yet. Tap "Add New Product" above.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          for (final p in products.take(3))
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: BazaarImage(
                  imageUrl: p.imageUrl,
                  width: 48,
                  height: 48,
                  borderRadius: 10,
                  fallbackIcon: Icons.inventory_2_outlined,
                ),
                title: Text(
                  '${p.brand} ${p.localizedName(strings.languageCode)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${AppFormatters.formatPrice(p.price)} • ${strings.approvalLabel(p.approvalStatus)}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
                  onPressed: () => showSellerProductFormDialog(
                    context: context,
                    ref: ref,
                    sellerUid: sellerUid,
                    shopId: shopId,
                    categories: categories,
                    existing: p,
                  ),
                ),
              ),
            ),

        const SizedBox(height: 16),
        Text(
          strings.isHindi ? 'त्वरित विकल्प' : 'Quick Actions',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            _QuickActionCard(
              icon: Icons.shopping_bag_outlined,
              label: strings.isHindi ? 'मेरे ऑर्डर' : 'My Orders',
              onTap: () => onSwitchTab(2),
            ),
            _QuickActionCard(
              icon: Icons.bar_chart_rounded,
              label: strings.isHindi ? 'बिक्री रिपोर्ट' : 'Sales Report',
              onTap: () => onSwitchTab(3),
            ),
            _QuickActionCard(
              icon: Icons.settings_outlined,
              label: strings.isHindi ? 'स्टोर सेटिंग्स' : 'Store Settings',
              onTap: () => onSwitchTab(3),
            ),
            _QuickActionCard(
              icon: Icons.support_agent_rounded,
              label: strings.isHindi ? 'सहायता' : 'Seller Support',
              onTap: () => showSupportChatSheet(context, initialCategory: 'shop'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SellerKpiTile extends StatelessWidget {
  const _SellerKpiTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: accent.withValues(alpha: 0.12),
                  child: Icon(icon, size: 17, color: accent),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primarySoft,
                child: Icon(icon, size: 19, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
