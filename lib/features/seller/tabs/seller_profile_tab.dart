import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/access_gates.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/core/widgets/delete_account_dialog.dart';
import 'package:naurangia_bazaar/features/customer/widgets/support_chat_sheet.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_history_tab.dart';
import 'package:url_launcher/url_launcher.dart';

class SellerProfileTab extends ConsumerStatefulWidget {
  const SellerProfileTab({
    super.key,
    required this.sellerUid,
    required this.shopId,
  });

  final String sellerUid;
  final String shopId;

  @override
  ConsumerState<SellerProfileTab> createState() => _SellerProfileTabState();
}

class _SellerProfileTabState extends ConsumerState<SellerProfileTab> {
  int _section = 0; // 0: Shop & UPI, 1: Sales Report, 2: Reviews, 3: History, 4: Support

  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _waCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _logoCtrl = TextEditingController();
  final _posterCtrl = TextEditingController();
  final _upiIdCtrl = TextEditingController();
  final _upiQrCtrl = TextEditingController();

  String _selectedAreaId = 'naurangia';
  bool _isOpen = true;
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _waCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _hoursCtrl.dispose();
    _descCtrl.dispose();
    _logoCtrl.dispose();
    _posterCtrl.dispose();
    _upiIdCtrl.dispose();
    _upiQrCtrl.dispose();
    super.dispose();
  }

  void _hydrateOnce(Shop shop) {
    if (_hydrated) return;
    _hydrated = true;
    _phoneCtrl.text = shop.phone;
    _waCtrl.text = shop.whatsapp;
    _addressCtrl.text = shop.address;
    _landmarkCtrl.text = shop.landmark;
    _hoursCtrl.text = shop.openingHours;
    _descCtrl.text = shop.description;
    _logoCtrl.text = shop.imageUrl;
    _posterCtrl.text = shop.posterUrl;
    _upiIdCtrl.text = shop.upiId;
    _upiQrCtrl.text = shop.upiQrUrl;
    _selectedAreaId = shop.areaId;
    _isOpen = shop.isOpen;
  }

  Future<void> _saveShop(Shop shop, List<MarketArea> areas, AppStrings strings) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final area = areas.where((a) => a.areaId == _selectedAreaId).firstOrNull;
      final updated = shop.copyWith(
        phone: _phoneCtrl.text.trim(),
        whatsapp: _waCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        landmark: _landmarkCtrl.text.trim(),
        openingHours: _hoursCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        imageUrl: _logoCtrl.text.trim(),
        posterUrl: _posterCtrl.text.trim(),
        upiId: _upiIdCtrl.text.trim(),
        upiQrUrl: _upiQrCtrl.text.trim(),
        areaId: area?.areaId ?? shop.areaId,
        areaName: area?.nameEn ?? shop.areaName,
        isOpen: _isOpen,
      );
      await ref.read(shopRepositoryProvider).updateShopBySeller(
            sellerUid: widget.sellerUid,
            shop: updated,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.isHindi
                ? 'दुकान व स्टोर सेटिंग्स सहेजी गईं!'
                : 'Shop profile & store settings saved!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update shop: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openReplyDialog(Review review) async {
    final replyCtrl = TextEditingController(text: review.sellerReply);
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Reply to ${review.customerName}'),
          content: TextField(
            controller: replyCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Your response to this review',
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        await ref.read(reviewRepositoryProvider).replyToReview(
                              sellerUid: widget.sellerUid,
                              review: review,
                              reply: replyCtrl.text.trim(),
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } finally {
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              child: const Text('Post Reply'),
            ),
          ],
        ),
      ),
    );
    replyCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final shopAsync = ref.watch(sellerShopProvider(widget.shopId));
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final orders =
        ref.watch(sellerOrdersProvider(widget.shopId)).value ?? const <BazaarOrder>[];
    final reviews =
        ref.watch(sellerReviewsProvider(widget.shopId)).value ?? const <Review>[];
    final settings = ref.watch(publicSettingsProvider).value;

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              for (final entry in [
                (0, strings.isHindi ? 'दुकान व UPI' : 'Shop & UPI', true),
                (
                  1,
                  strings.isHindi ? 'बिक्री रिपोर्ट' : 'Sales Report',
                  ref.watch(uiControlsProvider).value?.isFeatureEnabled(
                        'seller.sales_reports',
                        shopId: widget.shopId,
                      ) ??
                      true,
                ),
                (2, strings.isHindi ? 'समीक्षाएँ' : 'Reviews (${reviews.length})', true),
                (3, strings.isHindi ? 'इतिहास' : 'History', true),
                (4, strings.isHindi ? 'सहायता' : 'Support & Account', true),
              ])
                if (entry.$3)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.$2),
                      selected: _section == entry.$1,
                      onSelected: (_) => setState(() => _section = entry.$1),
                    ),
                  ),
            ],
          ),
        ),
        Expanded(
          child: switch (_section) {
            1 => _buildSalesReport(orders, strings),
            2 => _buildReviews(reviews),
            3 => SellerHistoryTab(shopId: widget.shopId),
            4 => _buildSupport(context, settings, strings),
            _ => shopAsync.when(
                loading: () => AppLoadingState(message: strings.loading),
                error: (e, _) => AppErrorState(message: '$e'),
                data: (shop) {
                  if (shop == null) {
                    return const AppEmptyState(
                      icon: Icons.storefront_outlined,
                      title: 'Shop not found',
                    );
                  }
                  _hydrateOnce(shop);
                  final effectiveAreaId =
                      areas.any((a) => a.areaId == _selectedAreaId)
                          ? _selectedAreaId
                          : (areas.isNotEmpty ? areas.first.areaId : 'naurangia');

                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  shop.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 10),
                                SwitchListTile(
                                  title: Text(
                                    strings.isHindi
                                        ? 'दुकान अभी खुली है'
                                        : 'Shop Currently Open',
                                  ),
                                  value: _isOpen,
                                  activeThumbColor: AppColors.secondary,
                                  onChanged: (v) =>
                                      setState(() => _isOpen = v),
                                ),
                                const SizedBox(height: 10),
                                if (areas.isNotEmpty)
                                  DropdownButtonFormField<String>(
                                    initialValue: effectiveAreaId,
                                    decoration: InputDecoration(
                                      labelText: strings.selectArea,
                                    ),
                                    items: areas
                                        .map(
                                          (a) => DropdownMenuItem(
                                            value: a.areaId,
                                            child: Text(
                                              a.localizedName(strings.languageCode),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() => _selectedAreaId = v);
                                      }
                                    },
                                  ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _phoneCtrl,
                                  decoration: InputDecoration(
                                    labelText: '${strings.callShop} Phone *',
                                  ),
                                  validator: (v) => (v?.trim().length ?? 0) < 7
                                      ? 'Valid phone required'
                                      : null,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _waCtrl,
                                  decoration: InputDecoration(
                                    labelText: '${strings.whatsappShop} Number',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _addressCtrl,
                                  decoration: InputDecoration(
                                    labelText: '${strings.address} *',
                                  ),
                                  validator: (v) => (v?.trim().length ?? 0) < 3
                                      ? 'Address required'
                                      : null,
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _landmarkCtrl,
                                  decoration: InputDecoration(
                                    labelText: strings.landmark,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _hoursCtrl,
                                  decoration: InputDecoration(
                                    labelText: strings.openingHours,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _descCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    labelText: 'Shop Description',
                                  ),
                                ),
                                const Divider(height: 24),
                                FeatureGate(
                                  featureKey: 'seller.upi_qr',
                                  shopId: widget.shopId,
                                  showDisabledNotice: true,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'UPI Payment Settings (Optional)',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                                fontWeight: FontWeight.w800),
                                      ),
                                      const SizedBox(height: 8),
                                      TextFormField(
                                        controller: _upiIdCtrl,
                                        decoration: const InputDecoration(
                                          labelText:
                                              'Shop UPI ID (e.g. myshop@ybl)',
                                          prefixIcon:
                                              Icon(Icons.qr_code_2_rounded),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      BazaarImagePickerField(
                                        slot: BazaarImageSlot.upiQr,
                                        controller: _upiQrCtrl,
                                        strings: strings,
                                        enabled: !_saving,
                                        onChanged: () => setState(() {}),
                                      ),
                                    ],
                                  ),
                                ),
                                const Divider(height: 24),
                                BazaarImagePickerField(
                                  slot: BazaarImageSlot.shopLogo,
                                  controller: _logoCtrl,
                                  strings: strings,
                                  enabled: !_saving,
                                  onChanged: () => setState(() {}),
                                ),
                                const SizedBox(height: 12),
                                BazaarImagePickerField(
                                  slot: BazaarImageSlot.shopPoster,
                                  controller: _posterCtrl,
                                  strings: strings,
                                  enabled: !_saving,
                                  onChanged: () => setState(() {}),
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: _saving
                                      ? null
                                      : () => _saveShop(shop, areas, strings),
                                  icon: const Icon(Icons.save_rounded),
                                  label: Text(
                                    _saving
                                        ? strings.loading
                                        : 'Save Store Settings',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
          },
        ),
      ],
    );
  }

  Widget _buildSalesReport(List<BazaarOrder> orders, AppStrings strings) {
    final now = DateTime.now();
    final validOrders =
        orders.where((o) => o.status != OrderStatus.cancelled).toList();
    double sumSince(Duration span) {
      return validOrders
          .where(
            (o) => o.createdAt != null && now.difference(o.createdAt!) <= span,
          )
          .fold<double>(0.0, (t, o) => t + o.totalAmount);
    }

    final daily = sumSince(const Duration(days: 1));
    final weekly = sumSince(const Duration(days: 7));
    final monthly = sumSince(const Duration(days: 30));
    final allTime =
        validOrders.fold<double>(0.0, (t, o) => t + o.totalAmount);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.8,
          children: [
            _MetricCard('Today (24h)', AppFormatters.formatPrice(daily)),
            _MetricCard('Last 7 Days', AppFormatters.formatPrice(weekly)),
            _MetricCard('Last 30 Days', AppFormatters.formatPrice(monthly)),
            _MetricCard('Total Sales (${validOrders.length})', AppFormatters.formatPrice(allTime)),
          ],
        ),
      ],
    );
  }

  Widget _buildReviews(List<Review> reviews) {
    if (reviews.isEmpty) {
      return const AppEmptyState(
        icon: Icons.rate_review_outlined,
        title: 'No customer reviews yet',
        subtitle: 'Customer ratings and reviews on your shop appear here.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: reviews.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final r = reviews[idx];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.customerName,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Row(
                      children: List.generate(
                        5,
                        (i) => Icon(
                          i < r.rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          size: 16,
                          color: AppColors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
                if (r.comment.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(r.comment),
                ],
                const SizedBox(height: 8),
                if (r.sellerReply.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('Your Reply: ${r.sellerReply}'),
                  ),
                FeatureGate(
                  featureKey: 'seller.review_replies',
                  shopId: widget.shopId,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _openReplyDialog(r),
                      icon: const Icon(Icons.reply_rounded, size: 17),
                      label: Text(r.sellerReply.isEmpty ? 'Reply' : 'Edit Reply'),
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

  Widget _buildSupport(
    BuildContext context,
    AppSettings? settings,
    AppStrings strings,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.support_agent_rounded, color: AppColors.primary),
                title: const Text('Seller Support Chat / Ticket'),
                subtitle: const Text('Message Market Admin directly in-app'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () =>
                    showSupportChatSheet(context, initialCategory: 'shop'),
              ),
              if (settings != null && settings.supportPhone.isNotEmpty) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.call_rounded, color: AppColors.primary),
                  title: Text('Call Market Admin (${settings.supportPhone})'),
                  onTap: () => ContactLauncher.callPhone(settings.supportPhone),
                ),
              ],
              if (settings != null && settings.supportWhatsapp.isNotEmpty) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.chat_rounded, color: AppColors.whatsapp),
                  title: const Text('WhatsApp Market Admin'),
                  onTap: () => ContactLauncher.openWhatsApp(
                    settings.supportWhatsapp,
                    message: 'Namaste Market Admin, Seller help needed.',
                  ),
                ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.textSecondary),
                title: Text(strings.privacyPolicy),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: () => launchUrl(
                  Uri.parse(AppConfig.privacyPolicyUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.password_rounded, color: AppColors.primary),
                title: Text(strings.changePassword),
                onTap: () => context.push('/change-password'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
                title: Text(
                  strings.deleteAccount,
                  style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  final authUser = ref.read(firebaseAuthStateProvider).value;
                  final hasPasswordProvider = authUser?.providerData.any(
                        (p) => p.providerId == 'password',
                      ) ??
                      false;
                  showDeleteAccountDialog(
                    context: context,
                    ref: ref,
                    requiresPassword: hasPasswordProvider,
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout_rounded, color: AppColors.red),
                title: Text(
                  strings.signOut,
                  style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w700),
                ),
                onTap: () async {
                  await ref.read(authRepositoryProvider).signOut();
                  if (context.mounted) context.go('/');
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
