import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/features/customer/screens/shopping_checkout_screen.dart';

class OrderConfirmationScreen extends ConsumerWidget {
  const OrderConfirmationScreen({super.key, this.args});

  final OrderConfirmationArgs? args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(publicSettingsProvider).value;
    final supportWa = (settings?.supportWhatsapp.trim().isNotEmpty ?? false)
        ? settings!.supportWhatsapp.trim()
        : AppConfig.publicSupportWhatsapp;
    final supportPhone = (settings?.supportPhone.trim().isNotEmpty ?? false)
        ? settings!.supportPhone.trim()
        : supportWa;

    final orderId = args?.orderId ?? 'NB-ORDER';
    final slot = args?.deliverySlot ?? 'Morning 11 AM–1 PM';
    final totalText =
        args != null ? AppFormatters.formatPrice(args!.grandTotal) : '';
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
          title: const Text('Order Confirmed'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 16),
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(
                      color: AppColors.secondarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      size: 54,
                      color: AppColors.inStock,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Dhanyawad! Aapka Order Confirm Ho Gaya',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hamari team jald hi aapke diye gaye time slot par delivery karegi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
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
                            value: '${args!.areaName} • ${args!.landmark}',
                          ),
                          const SizedBox(height: 10),
                          _ConfirmInfoRow(
                            label: 'Payment',
                            value: args!.paymentMethodLabel,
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
