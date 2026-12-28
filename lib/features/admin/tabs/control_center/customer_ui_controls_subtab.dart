import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';

class CustomerUiControlsSubtab extends StatelessWidget {
  const CustomerUiControlsSubtab({
    super.key,
    required this.controls,
    required this.onChanged,
  });

  final CustomerUiControls controls;
  final ValueChanged<CustomerUiControls> onChanged;

  static const Map<String, String> _sectionLabels = <String, String>{
    'banners': 'Promo Banners Carousel',
    'categories': 'Category Grid',
    'spotlight': 'Shop & Product of the Day Spotlight',
    'stories': 'Seller Stories & Reels',
    'updates': 'Local Updates & Alerts',
    'shops': 'Approved Shops Directory',
  };

  void _moveSection(int index, int delta) {
    final next = List<String>.from(controls.homeSectionOrder);
    final target = index + delta;
    if (target < 0 || target >= next.length) return;
    final item = next.removeAt(index);
    next.insert(target, item);
    onChanged(controls.copyWith(homeSectionOrder: next));
  }

  void _setNotice(String key, String value) {
    final next = Map<String, String>.from(controls.disabledNotices);
    if (value.trim().isEmpty) {
      next.remove(key);
    } else {
      next[key] = value.trim();
    }
    onChanged(controls.copyWith(disabledNotices: next));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Home Screen Modules Visibility',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Promo Banners Carousel'),
                  value: controls.showPromoBanners,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showPromoBanners: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Built-in Default Hero Banner'),
                  subtitle: const Text(
                    'Turn off to show only your Admin-uploaded Promo Banners',
                  ),
                  value: controls.showDefaultHeroBanner,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showDefaultHeroBanner: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('"Upgrade Your Shop / Save 20%" Banner'),
                  value: controls.showSellerUpgradeBanner,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showSellerUpgradeBanner: v)),
                ),
                if (controls.showSellerUpgradeBanner) ...[
                  const SizedBox(height: 8),
                  TextFormField(
                    key: ValueKey(
                        'upgrade_banner_title_${controls.sellerUpgradeBannerTitle}'),
                    initialValue: controls.sellerUpgradeBannerTitle,
                    decoration: const InputDecoration(
                      labelText: 'Upgrade Banner Custom Title (Optional)',
                      hintText: 'Leave blank for default "Upgrade Your Shop"',
                    ),
                    onChanged: (v) => onChanged(
                      controls.copyWith(sellerUpgradeBannerTitle: v.trim()),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: ValueKey(
                        'upgrade_banner_sub_${controls.sellerUpgradeBannerSubtitle}'),
                    initialValue: controls.sellerUpgradeBannerSubtitle,
                    decoration: const InputDecoration(
                      labelText: 'Upgrade Banner Custom Subtitle (Optional)',
                    ),
                    onChanged: (v) => onChanged(
                      controls.copyWith(sellerUpgradeBannerSubtitle: v.trim()),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Categories Strip / Grid'),
                  value: controls.showCategories,
                  onChanged: (v) => onChanged(controls.copyWith(showCategories: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Shop / Product of the Day Spotlight'),
                  value: controls.showSpotlight,
                  onChanged: (v) => onChanged(controls.copyWith(showSpotlight: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Seller Stories / Feed'),
                  value: controls.showSellerStories,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showSellerStories: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Local Updates Strip'),
                  value: controls.showLocalUpdates,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showLocalUpdates: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Price Comparison Tab / Action'),
                  value: controls.showPriceComparison,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showPriceComparison: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Delivery ETA / Countdown'),
                  value: controls.showDeliveryCountdown,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showDeliveryCountdown: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Help & Support Chat FAB'),
                  value: controls.showHelpChatFab,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showHelpChatFab: v)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Home Section Display Order',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < controls.homeSectionOrder.length; i++)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 13,
                      child: Text('${i + 1}', style: const TextStyle(fontSize: 12)),
                    ),
                    title: Text(
                      _sectionLabels[controls.homeSectionOrder[i]] ??
                          controls.homeSectionOrder[i],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                          onPressed: i > 0 ? () => _moveSection(i, -1) : null,
                        ),
                        IconButton(
                          icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                          onPressed: i < controls.homeSectionOrder.length - 1
                              ? () => _moveSection(i, 1)
                              : null,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Customer Actions, Payments & Tabs',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cart & Checkout Tab'),
                  value: controls.enableCartCheckout,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(enableCartCheckout: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Order Placement'),
                  value: controls.enableOrderPlacement,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(enableOrderPlacement: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cash on Delivery (COD)'),
                  value: controls.enableCod,
                  onChanged: (v) => onChanged(controls.copyWith(enableCod: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('UPI Payments'),
                  value: controls.enableUpi,
                  onChanged: (v) => onChanged(controls.copyWith(enableUpi: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Customer Reviews & Ratings'),
                  value: controls.enableReviews,
                  onChanged: (v) => onChanged(controls.copyWith(enableReviews: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Area Switcher in Top Bar'),
                  value: controls.enableAreaSwitcher,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(enableAreaSwitcher: v)),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: ValueKey(
                      'cust_order_notice_${controls.disabledNotices['customer.order_placement'] ?? ''}'),
                  initialValue:
                      controls.disabledNotices['customer.order_placement'] ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Custom Notice When Ordering Is Disabled',
                  ),
                  onChanged: (v) => _setNotice('customer.order_placement', v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
