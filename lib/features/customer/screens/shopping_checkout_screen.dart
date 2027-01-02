import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/providers/checkout_preferences_provider.dart';
import 'package:naurangia_bazaar/core/providers/shopping_list_provider.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';

/// 1-page simple checkout screen for Naurangia Bazaar Shopping List orders.
class ShoppingCheckoutScreen extends ConsumerStatefulWidget {
  const ShoppingCheckoutScreen({super.key});

  @override
  ConsumerState<ShoppingCheckoutScreen> createState() =>
      _ShoppingCheckoutScreenState();
}

class _ShoppingCheckoutScreenState
    extends ConsumerState<ShoppingCheckoutScreen> {
  final _landmarkCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  String? _selectedAreaId;
  String? _selectedSlot;
  PaymentMethod _paymentMethod = PaymentMethod.cod;
  bool _submitting = false;
  bool _prefilledPhone = false;
  bool _autoFilledFromSaved = false;
  bool _userEditedLandmark = false;
  bool _userEditedMobile = false;
  bool _userEditedArea = false;
  bool _userEditedSlot = false;
  bool _userEditedPayment = false;
  String? _loadedPrefsForUid;

  @override
  void initState() {
    super.initState();
    final selected = ref.read(selectedAreaIdProvider);
    if (selected.isNotEmpty && selected != 'all') {
      _selectedAreaId = selected;
    }
    final profile = ref.read(currentUserProfileProvider).value;
    if (profile != null && profile.phone.trim().isNotEmpty) {
      _mobileCtrl.text = profile.phone.trim();
      _prefilledPhone = true;
    }
    final slots = ref.read(appDeliveryConfigProvider).effectiveDeliverySlots;
    _selectedSlot = slots.first;
    _loadSavedPrefs(profile?.uid);
  }

  Future<void> _loadSavedPrefs(String? uid) async {
    final key = (uid ?? '').trim().isNotEmpty ? uid!.trim() : 'guest';
    if (_loadedPrefsForUid == key) return;
    _loadedPrefsForUid = key;
    final saved = await CheckoutPreferencesStorage.load(uid);
    if (!mounted || saved == null) return;
    final slots = ref.read(appDeliveryConfigProvider).effectiveDeliverySlots;
    var appliedAny = false;
    setState(() {
      if (!_userEditedArea && saved.areaId.isNotEmpty) {
        _selectedAreaId = saved.areaId;
        appliedAny = true;
      }
      if (!_userEditedLandmark && saved.landmark.isNotEmpty) {
        _landmarkCtrl.text = saved.landmark;
        appliedAny = true;
      }
      if (!_userEditedMobile && saved.mobileNumber.isNotEmpty) {
        _mobileCtrl.text = saved.mobileNumber;
        _prefilledPhone = true;
        appliedAny = true;
      }
      if (!_userEditedSlot &&
          saved.deliverySlot.isNotEmpty &&
          slots.contains(saved.deliverySlot)) {
        _selectedSlot = saved.deliverySlot;
        appliedAny = true;
      }
      if (!_userEditedPayment) {
        _paymentMethod = saved.paymentMethod;
        appliedAny = true;
      }
      if (appliedAny) {
        _autoFilledFromSaved = true;
      }
    });
  }

  Future<void> _persistCheckoutPrefs({
    required String? uid,
    required String areaId,
    required String areaName,
    required String landmark,
    required String mobile,
    required String slot,
    required PaymentMethod paymentMethod,
  }) async {
    await CheckoutPreferencesStorage.save(
      uid,
      SavedCheckoutPreferences(
        areaId: areaId,
        areaName: areaName,
        landmark: landmark,
        mobileNumber: mobile,
        deliverySlot: slot,
        paymentMethod: paymentMethod,
      ),
    );
  }

  @override
  void dispose() {
    _landmarkCtrl.dispose();
    _mobileCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmOrder({
    required List<ShoppingListItem> items,
    required List<MarketArea> areas,
    required AppDeliveryConfig config,
    required double subtotal,
    required double grandTotal,
  }) async {
    final landmark = _landmarkCtrl.text.trim();
    final rawPhone = _mobileCtrl.text.trim();
    final normalizedPhone = AppConfig.normalizeMobile10(rawPhone);

    if (landmark.length < 3) {
      _showError('Kripya Landmark / Pata zaroor likhein.');
      return;
    }
    if (normalizedPhone.length < 10) {
      _showError('Kripya sahi 10-digit mobile number dalein.');
      return;
    }
    if (subtotal < config.minOrderAmount) {
      _showError(
        'Min. Order ${AppFormatters.formatPrice(config.minOrderAmount)} zaroori hai.',
      );
      return;
    }

    final profile = ref.read(currentUserProfileProvider).value;
    if (profile == null || !profile.isActive) {
      _showError('Order confirm karne ke liye pehle Login karein.');
      context.push('/login?next=%2Fcheckout');
      return;
    }

    final effectiveAreaId = _selectedAreaId ??
        (areas.isNotEmpty ? areas.first.areaId : 'naurangia');
    final selectedArea =
        areas.where((a) => a.areaId == effectiveAreaId).firstOrNull;
    final areaName = selectedArea?.nameEn ?? 'Naurangia';
    final slot = _selectedSlot ?? config.effectiveDeliverySlots.first;

    final shops = ref.read(publicShopsProvider).value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};
    final products =
        ref.read(publicProductsProvider).value ?? const <Product>[];
    final productsById = {for (final p in products) p.productId: p};

    setState(() => _submitting = true);
    try {
      final orderId = await ref
          .read(orderRepositoryProvider)
          .placeShoppingListOrder(
            customer: profile,
            items: items,
            liveProductsById: productsById,
            liveShopsById: shopsById,
            deliveryAreaId: effectiveAreaId,
            deliveryAreaName: areaName,
            landmark: landmark,
            deliverySlot: slot,
            contactPhone: normalizedPhone,
            deliveryFee: config.deliveryFee,
            paymentMethod: _paymentMethod,
            estimatedDeliveryMinutes: selectedArea?.deliveryMinutes ?? 45,
          );

      // Save customer checkout & payment details for 1-tap repeat orders.
      await _persistCheckoutPrefs(
        uid: profile.uid,
        areaId: effectiveAreaId,
        areaName: areaName,
        landmark: landmark,
        mobile: normalizedPhone,
        slot: slot,
        paymentMethod: _paymentMethod,
      );

      ref.read(shoppingListProvider.notifier).clear();
      if (!mounted) return;
      context.go(
        '/order-confirmation',
        extra: OrderConfirmationArgs(
          orderId: orderId,
          deliverySlot: slot,
          areaName: areaName,
          landmark: landmark,
          phone: normalizedPhone,
          grandTotal: grandTotal,
          paymentMethod: _paymentMethod,
          paymentMethodLabel: _paymentMethod == PaymentMethod.upi
              ? 'Pay via UPI (QR / UPI App)'
              : 'Cash on Delivery',
        ),
      );
    } on ShopOrderCheckoutException catch (e) {
      if (mounted) setState(() => _submitting = false);
      _showError(e.message);
    } catch (e) {
      if (mounted) setState(() => _submitting = false);
      _showError('Order save nahi ho saka: $e');
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.redDark,
          content: Text(msg),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final items = ref.watch(shoppingListProvider);
    final config = ref.watch(appDeliveryConfigProvider);
    final subtotal = ref.watch(shoppingListSubtotalProvider);
    final grandTotal = ref.watch(shoppingListGrandTotalProvider);
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final profile = ref.watch(currentUserProfileProvider).value;

    if (!_prefilledPhone &&
        profile != null &&
        profile.phone.trim().isNotEmpty &&
        _mobileCtrl.text.trim().isEmpty) {
      _mobileCtrl.text = profile.phone.trim();
      _prefilledPhone = true;
    }
    if (profile != null && _loadedPrefsForUid != profile.uid.trim()) {
      Future<void>.microtask(() => _loadSavedPrefs(profile.uid));
    }

    final slots = config.effectiveDeliverySlots;
    final activeSlot =
        slots.contains(_selectedSlot) ? _selectedSlot! : slots.first;
    final areaValue = areas.any((a) => a.areaId == _selectedAreaId)
        ? _selectedAreaId!
        : (areas.isNotEmpty ? areas.first.areaId : 'naurangia');

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/shopping-list'),
        ),
        title: const Text('Checkout'),
      ),
      body: items.isEmpty
          ? AppEmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Aapki Shopping List khali hai',
              action: FilledButton(
                onPressed: () => context.go('/'),
                child: const Text('Browse Products'),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppBreakpoints.maxContentWidth,
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    if (profile == null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.orangeSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.orange.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.orangeDark,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Confirm Order ke liye login zaroori hai. Aapki list safe rahegi.',
                                style: TextStyle(
                                  color: AppColors.orangeDark,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  context.push('/login?next=%2Fcheckout'),
                              child: const Text(
                                'Login',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),

                    if (_autoFilledFromSaved)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.history_rounded,
                              color: AppColors.primary,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Pichli baar ka pata aur payment details auto-fill ho gayi hain (tap karke badal sakte hain)',
                                style: TextStyle(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // 1. Area / Village Dropdown
                    _SectionCard(
                      title: '1. Area / Village',
                      child: areas.isEmpty
                          ? const Text(
                              'Naurangia',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            )
                          : DropdownButtonFormField<String>(
                              initialValue: areaValue,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.location_on_outlined),
                                hintText: 'Select Area / Village',
                              ),
                              items: areas
                                  .map(
                                    (a) => DropdownMenuItem<String>(
                                      value: a.areaId,
                                      child: Text(
                                        a.localizedName(strings.languageCode),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() {
                                    _userEditedArea = true;
                                    _selectedAreaId = v;
                                  });
                                }
                              },
                            ),
                    ),
                    const SizedBox(height: 12),

                    // 2. Landmark (Required) & 3. Mobile Number
                    _SectionCard(
                      title: '2. Delivery Details',
                      child: Column(
                        children: [
                          TextField(
                            controller: _landmarkCtrl,
                            maxLines: 2,
                            textInputAction: TextInputAction.next,
                            onChanged: (_) => _userEditedLandmark = true,
                            decoration: const InputDecoration(
                              labelText: 'Landmark / Mohalla / Pata *',
                              hintText: 'e.g. Kali Mandir ke paas, Ward 4',
                              prefixIcon: Icon(Icons.home_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _mobileCtrl,
                            keyboardType: TextInputType.phone,
                            maxLength: 13,
                            onChanged: (_) => _userEditedMobile = true,
                            decoration: const InputDecoration(
                              labelText: 'Mobile Number *',
                              hintText: '10-digit mobile number',
                              prefixIcon: Icon(Icons.phone_outlined),
                              counterText: '',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 4. Delivery Time Slot
                    _SectionCard(
                      title: '3. Delivery Time Slot',
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          for (final slot in slots)
                            ChoiceChip(
                              showCheckmark: false,
                              avatar: Icon(
                                activeSlot == slot
                                    ? Icons.check_circle_rounded
                                    : Icons.schedule_rounded,
                                size: 17,
                                color: activeSlot == slot
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                              label: Text(slot),
                              selected: activeSlot == slot,
                              selectedColor: AppColors.primarySoft,
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: activeSlot == slot
                                    ? AppColors.primaryDark
                                    : AppColors.textPrimary,
                              ),
                              onSelected: (_) => setState(() {
                                _userEditedSlot = true;
                                _selectedSlot = slot;
                              }),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 5. Payment Method
                    _SectionCard(
                      title: '4. Payment Method',
                      child: Column(
                        children: [
                          _PaymentOptionTile(
                            title: 'Cash on Delivery',
                            subtitle: 'Order milne par cash dein',
                            icon: Icons.payments_outlined,
                            selected: _paymentMethod == PaymentMethod.cod,
                            onTap: () => setState(() {
                              _userEditedPayment = true;
                              _paymentMethod = PaymentMethod.cod;
                            }),
                          ),
                          const SizedBox(height: 8),
                          _PaymentOptionTile(
                            title: 'Pay via UPI (QR / UPI App)',
                            subtitle:
                                'Exact bill amount ke saath QR ya GPay / PhonePe / Paytm se pay karein',
                            icon: Icons.qr_code_2_rounded,
                            selected: _paymentMethod == PaymentMethod.upi,
                            onTap: () => setState(() {
                              _userEditedPayment = true;
                              _paymentMethod = PaymentMethod.upi;
                            }),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 6. Bill Summary
                    _SectionCard(
                      title: '5. Bill Summary',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _BillRow(
                            label: 'Items Subtotal (${items.length})',
                            value: AppFormatters.formatPrice(subtotal),
                          ),
                          const SizedBox(height: 6),
                          _BillRow(
                            label: 'Delivery Fee',
                            value: AppFormatters.formatPrice(config.deliveryFee),
                          ),
                          const Divider(height: 18),
                          _BillRow(
                            label: 'Grand Total',
                            value: AppFormatters.formatPrice(grandTotal),
                            bold: true,
                          ),
                          if (items.map((i) => i.shopId).toSet().length > 1) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.storefront_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${items.map((i) => i.shopId).toSet().length} alag shops ke items hain — har shop ka separate order banega (delivery fee sirf 1 baar ${AppFormatters.formatPrice(config.deliveryFee)}).',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 7. Confirm Order Button
                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _submitting
                            ? null
                            : () => _confirmOrder(
                                  items: items,
                                  areas: areas,
                                  config: config,
                                  subtotal: subtotal,
                                  grandTotal: grandTotal,
                                ),
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_circle_rounded),
                        label: Text(
                          _submitting
                              ? 'Placing Order...'
                              : 'Confirm Order • ${AppFormatters.formatPrice(grandTotal)}',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: selected
                          ? AppColors.primaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 15 : 13.5,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            color: bold ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 16.5 : 13.5,
            fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
            color: bold ? AppColors.primary : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class OrderConfirmationArgs {
  const OrderConfirmationArgs({
    required this.orderId,
    required this.deliverySlot,
    required this.areaName,
    required this.landmark,
    required this.phone,
    required this.grandTotal,
    required this.paymentMethodLabel,
    this.paymentMethod = PaymentMethod.cod,
  });

  final String orderId;
  final String deliverySlot;
  final String areaName;
  final String landmark;
  final String phone;
  final double grandTotal;
  final String paymentMethodLabel;
  final PaymentMethod paymentMethod;
}
