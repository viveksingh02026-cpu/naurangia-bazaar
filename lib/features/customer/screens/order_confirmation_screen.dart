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
    extends ConsumerState<OrderConfirmationScreen> {
  final _utrCtrl = TextEditingController();
  bool _submittingUtr = false;
  bool _utrSubmitted = false;
  String? _utrError;

  @override
  void dispose() {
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
    try {
      final launched = await ContactLauncher.launchUpiPayment(
        upiId: upiConfig.upiId,
        payeeName: upiConfig.upiName,
        amount: amount,
        orderId: orderId,
      );
      if (!launched && mounted) {
        _showSnack(
          'Koi UPI app (GPay / PhonePe / Paytm) nahi mila. QR scan karein ya UPI ID copy karein.',
          isError: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      _showSnack(
        'UPI app launch nahi ho saka. Kripya QR scan karein ya UPI ID copy karein.',
        isError: true,
      );
    }
  }

  Future<void> _submitUtr({required String orderId}) async {
    final utr = _utrCtrl.text.trim();
    if (utr.length < 6) {
      setState(() {
        _utrError = 'Kripya sahi 12-digit UTR / Reference No. dalein.';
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
      });
      _showSnack('UTR save ho gaya! Admin payment verify karenge.');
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
    final upiConfig = ref.watch(appUpiConfigProvider);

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
                          ? 'Payment Verification Pending!'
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
                      ? 'Exact bill amount pay karke UTR number enter karein (optional) taaki Admin verify kar sakein.'
                      : 'Hamari team jald hi aapke diye gaye time slot par delivery karegi.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),

                if (isUpi && args != null) ...[
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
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
                          if (upiConfig.upiQrUrl.trim().isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: BazaarImage(
                                imageUrl: upiConfig.upiQrUrl,
                                width: 200,
                                height: 200,
                                borderRadius: 10,
                                fit: BoxFit.contain,
                                fallbackIcon: Icons.qr_code_2_rounded,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (upiConfig.isConfigured) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(text: upiConfig.upiId),
                                      );
                                      _showSnack('UPI ID copied!');
                                    },
                                    icon: const Icon(Icons.copy_rounded, size: 16),
                                    label: const Text('Copy'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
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
                                  'Pay $totalText via UPI App (GPay / PhonePe / Paytm)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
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
                          if (_utrSubmitted)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.secondarySoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.verified_rounded,
                                    color: AppColors.inStock,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Payment verification pending (UTR: ${_utrCtrl.text.trim()})',
                                      style: const TextStyle(
                                        color: AppColors.inStock,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else ...[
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
