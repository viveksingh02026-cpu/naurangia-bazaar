import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';

class SellerUiControlsSubtab extends StatelessWidget {
  const SellerUiControlsSubtab({
    super.key,
    required this.controls,
    required this.onChanged,
  });

  final SellerUiControls controls;
  final ValueChanged<SellerUiControls> onChanged;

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
                  'Seller Dashboard Modules',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dashboard KPIs & Summary Cards'),
                  value: controls.showKpis,
                  onChanged: (v) => onChanged(controls.copyWith(showKpis: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Add / Edit Products'),
                  value: controls.allowAddEditProducts,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(allowAddEditProducts: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Quick Price & Stock Editing'),
                  value: controls.allowPriceStockEdit,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(allowPriceStockEdit: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Seller Orders Tab'),
                  value: controls.allowOrders,
                  onChanged: (v) => onChanged(controls.copyWith(allowOrders: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('UPI / QR Payment Settings'),
                  value: controls.allowUpiQrSettings,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(allowUpiQrSettings: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sales Reports & History'),
                  value: controls.allowSalesReports,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(allowSalesReports: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Seller Stories'),
                  value: controls.allowSellerStories,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(allowSellerStories: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Review Replies'),
                  value: controls.allowReviewReplies,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(allowReviewReplies: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Naurangia AI Product Assistant'),
                  subtitle: const Text(
                    'Allow sellers to use AI Chat & Bulk Upload to create draft products.',
                  ),
                  value: controls.showAiAssist,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(showAiAssist: v)),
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
                  'Onboarding & Moderation Policies',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Allow New Seller Self-Registrations'),
                  value: controls.allowNewSellerRegistrations,
                  onChanged: (v) => onChanged(
                      controls.copyWith(allowNewSellerRegistrations: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto-Approve New Seller Products'),
                  subtitle: const Text(
                    'When OFF, all new seller products require manual Admin/Area Manager approval.',
                  ),
                  value: controls.autoApproveProducts,
                  onChanged: (v) =>
                      onChanged(controls.copyWith(autoApproveProducts: v)),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  key: ValueKey(
                      'seller_prod_notice_${controls.disabledNotices['seller.add_edit_products'] ?? ''}'),
                  initialValue:
                      controls.disabledNotices['seller.add_edit_products'] ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Custom Notice When Product Editing Is Disabled',
                  ),
                  onChanged: (v) => _setNotice('seller.add_edit_products', v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
