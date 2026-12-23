import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class SellerMyShopTab extends ConsumerStatefulWidget {
  const SellerMyShopTab({
    super.key,
    required this.sellerUid,
    required this.shopId,
  });

  final String sellerUid;
  final String shopId;

  @override
  ConsumerState<SellerMyShopTab> createState() => _SellerMyShopTabState();
}

class _SellerMyShopTabState extends ConsumerState<SellerMyShopTab> {
  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _waCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _imageCtrl = TextEditingController();
  final _posterCtrl = TextEditingController();
  bool _isOpen = true;
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _waCtrl.dispose();
    _addrCtrl.dispose();
    _landmarkCtrl.dispose();
    _hoursCtrl.dispose();
    _descCtrl.dispose();
    _imageCtrl.dispose();
    _posterCtrl.dispose();
    super.dispose();
  }

  void _hydrateOnce(Shop shop) {
    if (_hydrated) return;
    _hydrated = true;
    _phoneCtrl.text = shop.phone;
    _waCtrl.text = shop.whatsapp;
    _addrCtrl.text = shop.address;
    _landmarkCtrl.text = shop.landmark;
    _hoursCtrl.text = shop.openingHours;
    _descCtrl.text = shop.description;
    _imageCtrl.text = shop.imageUrl;
    _posterCtrl.text = shop.posterUrl;
    _isOpen = shop.isOpen;
  }

  Future<void> _saveShop(Shop currentShop) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final updated = currentShop.copyWith(
        phone: _phoneCtrl.text.trim(),
        whatsapp: _waCtrl.text.trim(),
        address: _addrCtrl.text.trim(),
        landmark: _landmarkCtrl.text.trim(),
        openingHours: _hoursCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        imageUrl: _imageCtrl.text.trim(),
        posterUrl: _posterCtrl.text.trim(),
        isOpen: _isOpen,
      );
      await ref.read(shopRepositoryProvider).updateShopBySeller(
            sellerUid: widget.sellerUid,
            shop: updated,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shop profile updated.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update shop: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopAsync = ref.watch(sellerShopProvider(widget.shopId));
    final settings = ref.watch(publicSettingsProvider).value;
    final strings = ref.watch(appStringsProvider);

    return shopAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (e, _) => AppErrorState(
        message: '${strings.errorGeneric}\n$e',
        onRetry: () => ref.invalidate(sellerShopProvider(widget.shopId)),
      ),
      data: (shop) {
        if (shop == null) {
          return const AppEmptyState(
            icon: Icons.storefront_outlined,
            title: 'Shop record not found',
            subtitle: 'Please contact the Naurangia Bazaar Market Admin.',
          );
        }
        _hydrateOnce(shop);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (shop.posterUrl.isNotEmpty)
                          InkWell(
                            onTap: () => showBazaarImagePreviewDialog(
                              context,
                              imageUrl: shop.posterUrl,
                              title: shop.localizedName(strings.languageCode),
                              subtitle: strings.isHindi
                                  ? 'दुकान का पोस्टर'
                                  : 'Shop Poster',
                            ),
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: BazaarImage(
                                imageUrl: shop.posterUrl,
                                borderRadius: 0,
                                fallbackIcon: Icons.panorama_outlined,
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  BazaarImage(
                                    imageUrl: shop.imageUrl,
                                    width: 56,
                                    height: 56,
                                    fallbackIcon: Icons.storefront_rounded,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          shop.localizedName(
                                              strings.languageCode),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge
                                              ?.copyWith(
                                                  fontWeight: FontWeight.w800),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${strings.owner}: ${shop.ownerName}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                  color:
                                                      AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  Chip(
                                    label: Text(
                                      shop.isPubliclyVisible
                                          ? (strings.isHindi
                                              ? 'स्वीकृत व सक्रिय'
                                              : 'Approved & Live')
                                          : (strings.isHindi
                                              ? 'प्रशासक समीक्षा लंबित'
                                              : 'Pending / Suspended'),
                                    ),
                                  ),
                                  ActionChip(
                                    avatar: const Icon(Icons.password_rounded,
                                        size: 18),
                                    label: Text(
                                      strings.isHindi
                                          ? 'पासवर्ड बदलें'
                                          : 'Change Password',
                                    ),
                                    onPressed: () =>
                                        context.push('/change-password'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              strings.isHindi
                                  ? 'दुकान विवरण अपडेट करें'
                                  : 'Update Shop Profile',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                strings.isHindi
                                    ? 'दुकान अभी खुली है'
                                    : 'Shop is Currently Open',
                              ),
                              value: _isOpen,
                              onChanged: (v) => setState(() => _isOpen = v),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: strings.isHindi
                                    ? 'फ़ोन नंबर *'
                                    : 'Phone Number *',
                              ),
                              validator: (v) => (v?.trim().length ?? 0) < 7
                                  ? 'Valid phone required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _waCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: InputDecoration(
                                labelText: strings.isHindi
                                    ? 'व्हाट्सऐप नंबर'
                                    : 'WhatsApp Number',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _hoursCtrl,
                              decoration: InputDecoration(
                                labelText: strings.openingHours,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _addrCtrl,
                              decoration: InputDecoration(
                                labelText: '${strings.address} *',
                              ),
                              validator: (v) => (v?.trim().length ?? 0) < 3
                                  ? 'Required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _landmarkCtrl,
                              decoration: InputDecoration(
                                labelText: strings.landmark,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _descCtrl,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: strings.isHindi
                                    ? 'दुकान का परिचय'
                                    : 'Shop Description',
                              ),
                            ),
                            const SizedBox(height: 14),
                            BazaarImagePickerField(
                              slot: BazaarImageSlot.shopLogo,
                              controller: _imageCtrl,
                              strings: strings,
                              enabled: shop.isPubliclyVisible && !_saving,
                              onChanged: () => setState(() {}),
                            ),
                            const SizedBox(height: 12),
                            BazaarImagePickerField(
                              slot: BazaarImageSlot.shopPoster,
                              controller: _posterCtrl,
                              strings: strings,
                              enabled: shop.isPubliclyVisible && !_saving,
                              onChanged: () => setState(() {}),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: (!shop.isPubliclyVisible || _saving)
                                  ? null
                                  : () => _saveShop(shop),
                              icon: const Icon(Icons.save_outlined),
                              label: Text(
                                _saving
                                    ? (strings.isHindi
                                        ? 'सहेजा जा रहा है...'
                                        : 'Saving...')
                                    : (strings.isHindi
                                        ? 'बदलाव सहेजें'
                                        : 'Save Changes'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.isHindi
                                ? 'एडमिन से संपर्क करें'
                                : 'Contact Market Admin',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            strings.isHindi
                                ? 'दुकान का नाम बदलने, नई श्रेणी जोड़ने या खाते की सहायता के लिए एडमिन से संपर्क करें।'
                                : 'Need to update shop ownership, add a new category, or reactivate a listing? Contact the Market Admin.',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          if (settings == null ||
                              (settings.supportPhone.isEmpty &&
                                  settings.supportWhatsapp.isEmpty))
                            const Text(
                              'Admin support contact has not been configured in settings yet.',
                              style: TextStyle(color: AppColors.textSecondary),
                            )
                          else
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                if (settings.supportPhone.isNotEmpty)
                                  OutlinedButton.icon(
                                    onPressed: () => ContactLauncher.callPhone(
                                      settings.supportPhone,
                                    ),
                                    icon: const Icon(Icons.call_rounded),
                                    label: Text(
                                      '${strings.callShop}: ${settings.supportPhone}',
                                    ),
                                  ),
                                if (settings.supportWhatsapp.isNotEmpty)
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.whatsapp,
                                    ),
                                    onPressed: () =>
                                        ContactLauncher.openWhatsApp(
                                      settings.supportWhatsapp,
                                      message:
                                          'Namaste Admin, query from ${shop.name}',
                                    ),
                                    icon: const Icon(Icons.chat_rounded),
                                    label: Text(strings.whatsappShop),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
