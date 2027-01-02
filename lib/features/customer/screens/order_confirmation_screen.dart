import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/providers/shopping_list_provider.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/customer/screens/shopping_checkout_screen.dart';

class OrderConfirmationScreen extends ConsumerStatefulWidget {
  const OrderConfirmationScreen({super.key, this.args});

  final OrderConfirmationArgs? args;

  @override
  ConsumerState<OrderConfirmationScreen> createState() =>
      _OrderConfirmationScreenState();
}

class _OrderConfirmationScreenState
    extends ConsumerState<OrderConfirmationScreen>
    with WidgetsBindingObserver {
  final _utrCtrl = TextEditingController();
  int _selectedUpiTab = 0; // 0 = Scan QR Code, 1 = Pay with UPI Apps
  bool _upiTabInitialized = false;
  bool _launchedUpiApp = false;
  bool _returnedFromUpiApp = false;
  bool _submittingUtr = false;
  bool _utrSubmitted = false;
  String? _utrError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _launchedUpiApp &&
        !_utrSubmitted &&
        mounted) {
      setState(() => _returnedFromUpiApp = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _utrCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchUpi({
    required AppUpiConfig upiConfig,
    required double amount,
    required String orderId,
  }) async {
    if (!upiConfig.isConfigured) {
      _showSnack(
        'Admin ne abhi UPI ID set nahi kiya hai. Kripya WhatsApp support se sampark karein.',
        isError: true,
      );
      return;
    }
    setState(() => _launchedUpiApp = true);
    try {
      final launched = await ContactLauncher.launchUpiPayment(
        upiId: upiConfig.upiId,
        payeeName: upiConfig.upiName,
        amount: amount,
        orderId: orderId,
      );
      if (!mounted) return;
      if (launched) {
        setState(() => _returnedFromUpiApp = true);
      } else {
        _showSnack(
          'Koi UPI app (PhonePe / GPay / Paytm / BHIM) nahi mila. Scan QR Code ya UPI ID copy karein.',
          isError: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        'UPI app launch nahi ho saka. Kripya Scan QR Code tab use karein ya UPI ID copy karein.',
        isError: true,
      );
    }
  }

  Future<void> _submitUtr({required String orderId}) async {
    final utr = _utrCtrl.text.trim();
    if (utr.length < 6) {
      setState(() {
        _utrError =
            'Kripya 12-digit UTR / Reference No. dalein (PhonePe / GPay / Paytm history se).';
      });
      return;
    }
    final customerUid = ref.read(currentUserProfileProvider).value?.uid ??
        (await ref.read(currentUserProfileProvider.future))?.uid ??
        '';
    if (customerUid.isEmpty) {
      setState(() {
        _utrError = 'Payment verify karne ke liye login zaroori hai.';
      });
      return;
    }
    setState(() {
      _submittingUtr = true;
      _utrError = null;
    });
    try {
      await ref.read(orderRepositoryProvider).submitUpiPaymentReference(
            customerUid: customerUid,
            orderId: orderId,
            upiTransactionRef: utr,
          );
      if (!mounted) return;
      setState(() {
        _submittingUtr = false;
        _utrSubmitted = true;
        _returnedFromUpiApp = false;
      });
      _showSnack('Payment submitted! Admin verify karke order confirm karenge.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submittingUtr = false;
        _utrError = 'UTR save nahi ho saka: $e';
      });
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: isError ? AppColors.redDark : null,
          content: Text(msg),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    ref.watch(currentUserProfileProvider);
    final settings = ref.watch(publicSettingsProvider).value;
    final cachedUpi = ref.watch(appUpiConfigProvider);
    final upiConfig = ref.watch(liveUpiConfigProvider).when(
          data: (v) => v,
          loading: () => cachedUpi,
          error: (_, _) => cachedUpi,
        );

    if (!_upiTabInitialized) {
      _upiTabInitialized = true;
      // Default to QR tab when QR image exists, otherwise UPI Apps tab.
      _selectedUpiTab = upiConfig.upiQrUrl.trim().isNotEmpty ? 0 : 1;
    }

    final supportWa = (settings?.supportWhatsapp.trim().isNotEmpty ?? false)
        ? settings!.supportWhatsapp.trim()
        : AppConfig.publicSupportWhatsapp;
    final supportPhone = (settings?.supportPhone.trim().isNotEmpty ?? false)
        ? settings!.supportPhone.trim()
        : supportWa;

    final orderId = args?.orderId ?? 'NB-ORDER';
    final slot = args?.deliverySlot ?? 'Morning 11 AM–1 PM';
    final amount = args?.grandTotal ?? 0.0;
    final isUpi = args?.paymentMethod == PaymentMethod.upi;
    final hasAnyUpi =
        upiConfig.isConfigured || upiConfig.upiQrUrl.trim().isNotEmpty;
    final totalText = args != null ? AppFormatters.formatPrice(amount) : '';
    final waMsg =
        'Namaste Naurangia Bazaar, mera order #$orderId ($slot${totalText.isNotEmpty ? ", $totalText" : ""}) confirm ho gaya hai.';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/');
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Home',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => context.go('/'),
          ),
          title: Text(isUpi ? 'Complete UPI Payment' : 'Order Confirmed'),
          actions: [
            if (isUpi)
              IconButton(
                tooltip: 'Refresh UPI',
                onPressed: () {
                  ref.invalidate(liveUpiConfigProvider);
                  ref.invalidate(uiControlsProvider);
                  _showSnack('Refreshing latest UPI details...');
                },
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: isUpi && !_utrSubmitted
                          ? AppColors.primarySoft
                          : AppColors.secondarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isUpi && !_utrSubmitted
                          ? Icons.qr_code_2_rounded
                          : Icons.check_circle_rounded,
                      size: 46,
                      color: isUpi && !_utrSubmitted
                          ? AppColors.primary
                          : AppColors.inStock,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isUpi
                      ? (_utrSubmitted
                          ? 'Payment Submitted!'
                          : 'Order Placed! Ab UPI Payment Karein')
                      : 'Dhanyawad! Aapka Order Confirm Ho Gaya',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isUpi
                      ? (_utrSubmitted
                          ? 'Hamari team jald hi aapka UTR verify karke delivery process karegi.'
                          : 'Neeche 2 options mein se koi bhi chunein: QR Code scan karein ya UPI App se direct pay karein.')
                      : 'Hamari team jald hi aapke diye gaye time slot par delivery karegi.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),

                if (isUpi && args != null) ...[
                  const SizedBox(height: 18),
                  if (_utrSubmitted)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.secondarySoft,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.inStock.withValues(alpha: 0.4),
                          width: 1.4,
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.verified_rounded,
                            color: AppColors.inStock,
                            size: 38,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Payment Submitted / Successful (Verification Pending)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.inStock,
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Amount: $totalText • UTR: ${_utrCtrl.text.trim()}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            // Exact Amount Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Pay $totalText',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            if (hasAnyUpi) ...[
                              // 2 Clear Interactive Choice Cards
                              Row(
                                children: [
                                  Expanded(
                                    child: _UpiChoiceCard(
                                      icon: Icons.qr_code_scanner_rounded,
                                      title: 'Scan QR Code',
                                      subtitle: 'QR scan karein',
                                      selected: _selectedUpiTab == 0,
                                      onTap: () =>
                                          setState(() => _selectedUpiTab = 0),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _UpiChoiceCard(
                                      icon: Icons.phone_android_rounded,
                                      title: 'Pay with UPI Apps',
                                      subtitle: 'PhonePe, GPay & More',
                                      selected: _selectedUpiTab == 1,
                                      onTap: () =>
                                          setState(() => _selectedUpiTab = 1),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              if (_selectedUpiTab == 0) ...[
                                // Option 1: Scan QR Code
                                if (upiConfig.upiQrUrl.trim().isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    child: BazaarImage(
                                      imageUrl: upiConfig.upiQrUrl,
                                      width: 210,
                                      height: 210,
                                      borderRadius: 10,
                                      fit: BoxFit.contain,
                                      fallbackIcon: Icons.qr_code_2_rounded,
                                    ),
                                  )
                                else
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceMuted,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      'Admin QR photo abhi upload nahi hai. Neeche UPI ID copy karein ya "Pay with UPI Apps" tab chunein.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                if (upiConfig.isConfigured) ...[
                                  const SizedBox(height: 12),
                                  _UpiIdCopyRow(
                                    upiConfig: upiConfig,
                                    onCopy: () {
                                      Clipboard.setData(
                                        ClipboardData(text: upiConfig.upiId),
                                      );
                                      _showSnack('UPI ID copied!');
                                    },
                                  ),
                                ],
                              ] else ...[
                                // Option 2: Pay with UPI Apps
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: const [
                                    _UpiAppChip(
                                      icon: Icons.account_balance_wallet_rounded,
                                      label: 'PhonePe',
                                      color: Color(0xFF5F259F),
                                    ),
                                    _UpiAppChip(
                                      icon: Icons.g_mobiledata_rounded,
                                      label: 'GPay',
                                      color: Color(0xFF1A73E8),
                                    ),
                                    _UpiAppChip(
                                      icon: Icons.payments_rounded,
                                      label: 'Paytm',
                                      color: Color(0xFF00BAF2),
                                    ),
                                    _UpiAppChip(
                                      icon: Icons.currency_rupee_rounded,
                                      label: 'BHIM & More',
                                      color: Color(0xFF059669),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primary,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: () => _launchUpi(
                                      upiConfig: upiConfig,
                                      amount: amount,
                                      orderId: orderId,
                                    ),
                                    icon: const Icon(Icons.open_in_new_rounded),
                                    label: Text(
                                      'Pay $totalText via UPI App',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                ),
                                if (upiConfig.isConfigured) ...[
                                  const SizedBox(height: 10),
                                  _UpiIdCopyRow(
                                    upiConfig: upiConfig,
                                    onCopy: () {
                                      Clipboard.setData(
                                        ClipboardData(text: upiConfig.upiId),
                                      );
                                      _showSnack('UPI ID copied!');
                                    },
                                  ),
                                ],
                              ],
                            ] else
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.orangeSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Admin UPI QR/ID abhi configure nahi hua hai. Kripya order confirm rakhne ke liye WhatsApp Support par message karein.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.orangeDark,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),

                            const Divider(height: 24),

                            // Highlighted prompt when returning from UPI app
                            if (_returnedFromUpiApp) ...[
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.orangeSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color:
                                        AppColors.orange.withValues(alpha: 0.5),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      color: AppColors.orangeDark,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Payment complete ho gaya? UTR daalein ya Confirm karein',
                                        style: TextStyle(
                                          color: AppColors.orangeDark,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            TextField(
                              controller: _utrCtrl,
                              maxLength: 40,
                              decoration: InputDecoration(
                                labelText: 'Enter 12-digit UTR / Reference No.',
                                hintText: 'e.g. 401234567890',
                                prefixIcon:
                                    const Icon(Icons.receipt_long_outlined),
                                errorText: _utrError,
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.inStock,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _submittingUtr
                                    ? null
                                    : () => _submitUtr(orderId: orderId),
                                icon: _submittingUtr
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.check_circle_rounded),
                                label: Text(
                                  _submittingUtr
                                      ? 'Saving UTR...'
                                      : 'I have paid',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],

                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _ConfirmInfoRow(
                          label: 'Order ID',
                          value: '#$orderId',
                          highlight: true,
                        ),
                        const Divider(height: 20),
                        _ConfirmInfoRow(
                          label: 'Delivery Slot',
                          value: slot,
                        ),
                        if (args != null) ...[
                          const SizedBox(height: 10),
                          _ConfirmInfoRow(
                            label: 'Area & Landmark',
                            value: '${args.areaName} • ${args.landmark}',
                          ),
                          const SizedBox(height: 10),
                          _ConfirmInfoRow(
                            label: 'Payment',
                            value: _utrSubmitted
                                ? 'UPI (Verification Pending)'
                                : args.paymentMethodLabel,
                          ),
                          const SizedBox(height: 10),
                          _ConfirmInfoRow(
                            label: 'Grand Total',
                            value: totalText,
                            highlight: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.whatsapp,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () =>
                        ContactLauncher.openWhatsApp(supportWa, message: waMsg),
                    icon: const Icon(Icons.chat_rounded),
                    label: const Text(
                      'WhatsApp Support',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => ContactLauncher.callPhone(supportPhone),
                    icon: const Icon(Icons.call_rounded),
                    label: const Text(
                      'Call Support',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.home_rounded),
                  label: const Text(
                    'Back to Home',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpiChoiceCard extends StatelessWidget {
  const _UpiChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 24,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(height: 5),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.primaryDark : AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UpiAppChip extends StatelessWidget {
  const _UpiAppChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpiIdCopyRow extends StatelessWidget {
  const _UpiIdCopyRow({
    required this.upiConfig,
    required this.onCopy,
  });

  final AppUpiConfig upiConfig;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  upiConfig.upiName,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  upiConfig.upiId,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onCopy,
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy'),
          ),
        ],
      ),
    );
  }
}

class _ConfirmInfoRow extends StatelessWidget {
  const _ConfirmInfoRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: highlight ? FontWeight.w900 : FontWeight.w700,
              color: highlight ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
