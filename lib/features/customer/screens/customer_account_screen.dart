import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/config/auth_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/delete_account_dialog.dart';
import 'package:naurangia_bazaar/features/customer/widgets/support_chat_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomerAccountScreen extends ConsumerWidget {
  const CustomerAccountScreen({super.key});

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref,
    AppUser profile,
    List<MarketArea> areas,
    AppStrings strings,
  ) async {
    final nameCtrl = TextEditingController(text: profile.displayName);
    final phoneCtrl = TextEditingController(text: profile.phone);
    var selectedAreaId = areas.any((a) => a.areaId == profile.areaId)
        ? profile.areaId
        : (areas.isNotEmpty ? areas.first.areaId : 'naurangia');
    var saving = false;

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(strings.isHindi ? 'प्रोफ़ाइल संपादित करें' : 'Edit Profile'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: strings.isHindi ? 'पूरा नाम' : 'Full Name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: strings.isHindi ? 'मोबाइल नंबर' : 'Mobile Number',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (areas.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: selectedAreaId,
                      decoration: InputDecoration(
                        labelText: strings.selectArea,
                      ),
                      items: areas
                          .map(
                            (a) => DropdownMenuItem(
                              value: a.areaId,
                              child: Text(a.localizedName(strings.languageCode)),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedAreaId = v);
                      },
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: Text(strings.cancel),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() => saving = true);
                        try {
                          final area = areas
                              .where((a) => a.areaId == selectedAreaId)
                              .firstOrNull;
                          await ref
                              .read(authRepositoryProvider)
                              .updateCustomerProfile(
                                uid: profile.uid,
                                displayName: nameCtrl.text.trim(),
                                phone: phoneCtrl.text.trim(),
                                areaId: area?.areaId ?? selectedAreaId,
                                areaName: area?.nameEn ?? profile.areaName,
                              );
                          ref
                              .read(selectedAreaIdProvider.notifier)
                              .select(area?.areaId ?? selectedAreaId);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('Error: $e')),
                            );
                          }
                        } finally {
                          if (ctx.mounted) setDialogState(() => saving = false);
                        }
                      },
                child: Text(strings.saveLabel),
              ),
            ],
          );
        },
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final profileAsync = ref.watch(currentUserProfileProvider);
    final authUser = ref.watch(firebaseAuthStateProvider).value;
    final areas = ref.watch(activeAreasProvider).value ?? const <MarketArea>[];
    final orders =
        ref.watch(customerOrdersProvider).value ?? const <BazaarOrder>[];
    final notifications =
        ref.watch(userNotificationsProvider).value ?? const <AppNotification>[];

    if (profileAsync.isLoading) {
      return AppLoadingState(message: strings.loading);
    }

    final profile = profileAsync.value;
    final hasPasswordProvider = authUser?.providerData.any(
          (p) => p.providerId == 'password',
        ) ??
        false;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
      children: [
        if (profile == null) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      size: 38,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.isHindi
                        ? 'अपना नौरंगिया बाज़ार खाता खोलें'
                        : 'Sign in to Naurangia Bazaar',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.signInToSaveSubtitle,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  if (!kEnablePhoneOtpLogin) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.go('/login?next=%2Faccount'),
                        icon: const Icon(Icons.g_mobiledata_rounded, size: 22),
                        label: Text(strings.continueWithGoogle),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () => context.go('/login?next=%2Faccount'),
                      icon: const Icon(Icons.storefront_outlined, size: 17),
                      label: Text(
                        strings.isHindi
                            ? 'दुकानदार हैं? लॉगिन ID व पासवर्ड से साइन इन करें'
                            : 'Shop Seller? Sign in with Login ID & Password',
                      ),
                    ),
                  ]
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context.go('/login?next=%2Faccount'),
                          icon: const Icon(Icons.login_rounded, size: 18),
                          label: Text(strings.staffLogin),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: () =>
                              context.go('/register?next=%2Faccount'),
                          icon: const Icon(Icons.person_add_outlined, size: 18),
                          label: Text(
                            strings.isHindi ? 'नया खाता' : 'Register',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ] else ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: const BoxDecoration(
                    gradient: AppColors.purpleGradient,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        child: Text(
                          profile.displayName.isNotEmpty
                              ? profile.displayName[0].toUpperCase()
                              : 'U',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (profile.phone.isNotEmpty) profile.phone,
                                profile.areaName,
                              ].join(' • '),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit Profile',
                        onPressed: () => _showEditProfileDialog(
                          context,
                          ref,
                          profile,
                          areas,
                          strings,
                        ),
                        icon: const Icon(Icons.edit_rounded, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (profile.isAdmin)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.admin_panel_settings_outlined,
                                color: AppColors.primary,
                                size: 18,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Admin panel ab Naurangia Admin app mein hai.',
                                  style: TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (profile.isDeliveryBoy)
                        FilledButton.icon(
                          onPressed: () => context.go('/delivery'),
                          icon: const Icon(
                            Icons.delivery_dining_rounded,
                            size: 18,
                          ),
                          label: const Text('Delivery Dashboard'),
                        ),
                      if (profile.isVerifiedSeller)
                        FilledButton.icon(
                          onPressed: () => context.go('/seller'),
                          icon: const Icon(Icons.storefront_rounded, size: 18),
                          label: const Text('Seller Dashboard'),
                        ),
                      if (profile.isPendingSeller)
                        OutlinedButton.icon(
                          onPressed: () => context.go('/account-status'),
                          icon: const Icon(Icons.hourglass_top_rounded, size: 18),
                          label: const Text('Seller Verification Pending'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (ref.watch(enableOrdersProvider)) ...[
            const SizedBox(height: 16),
            // My Orders & Tracking
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${strings.myOrders} (${orders.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                TextButton.icon(
                  onPressed: () => context.go('/cart'),
                  icon: const Icon(Icons.shopping_cart_outlined, size: 17),
                  label: Text(strings.cart),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (orders.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long_outlined,
                        color: AppColors.primary,
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strings.isHindi
                            ? 'अभी कोई ऑर्डर नहीं किया गया है'
                            : 'No orders placed yet',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.isHindi
                            ? 'कार्ट से सामान जोड़ें और COD या UPI द्वारा ऑर्डर करें।'
                            : 'Add items to your Cart and checkout with Cash on Delivery or UPI.',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final order in orders)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.push('/orders/${order.orderId}'),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  order.shopName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              _OrderStatusChip(
                                status: order.status,
                                strings: strings,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${order.totalItemCount} items • ${AppFormatters.formatPrice(order.totalAmount)} • ${order.paymentMethod.value.toUpperCase()}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${order.deliveryAreaName} • ${AppFormatters.formatRelativeTime(order.createdAt, languageCode: strings.languageCode)}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 14),
          // Notifications Preview
          if (notifications.isNotEmpty) ...[
            Text(
              strings.isHindi
                  ? 'सूचनाएँ (${notifications.length})'
                  : 'Notifications (${notifications.length})',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final n in notifications.take(5))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: n.isRead ? AppColors.surface : AppColors.primarySoft,
                child: ListTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: n.isRead ? AppColors.textSecondary : AppColors.primary,
                  ),
                  title: Text(
                    n.title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(n.body, style: const TextStyle(fontSize: 12)),
                  onTap: () {
                    final canMarkRead = n.recipientUid == profile.uid ||
                        profile.role.isAdminLevel ||
                        (profile.isVerifiedSeller &&
                            n.recipientRole == 'seller' &&
                            n.shopId != null &&
                            n.shopId == profile.shopId);
                    if (!n.isRead && canMarkRead) {
                      ref
                          .read(notificationRepositoryProvider)
                          .markAsRead(n.notificationId);
                    }
                  },
                ),
              ),
          ],
        ],
        const SizedBox(height: 14),
        // Utility & App Links Card
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.ondemand_video_rounded,
                  color: AppColors.primary,
                ),
                title: Text(strings.howToUseApp),
                subtitle: Text(
                  strings.howToUseSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/how-to-use'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.campaign_rounded,
                  color: AppColors.primary,
                ),
                title: Text(strings.localUpdatesTitle),
                subtitle: Text(
                  strings.localUpdatesSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/updates'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.support_agent_rounded, color: AppColors.primary),
                title: Text(strings.helpSupport),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showSupportChatSheet(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.translate_rounded, color: AppColors.primary),
                title: Text(strings.isHindi ? 'भाषा बदलें (English)' : 'Switch Language (हिन्दी)'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => ref.read(localeProvider.notifier).toggle(),
              ),
              if (kIsWeb) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.android_rounded, color: AppColors.secondaryDark),
                  title: Text(strings.isHindi ? 'Android APK डाउनलोड व QR' : 'Android App APK & QR'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => launchUrl(
                    Uri.parse('/download'),
                    mode: LaunchMode.externalApplication,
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
              if (profile != null && hasPasswordProvider) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.password_rounded, color: AppColors.primary),
                  title: Text(strings.changePassword),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/change-password'),
                ),
              ],
              if (profile != null && !profile.isAdmin) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.red),
                  title: Text(
                    strings.deleteAccount,
                    style: const TextStyle(
                      color: AppColors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.red),
                  onTap: () => showDeleteAccountDialog(
                    context: context,
                    ref: ref,
                    requiresPassword: hasPasswordProvider,
                  ),
                ),
              ],
              if (profile != null) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: AppColors.red),
                  title: Text(
                    strings.signOut,
                    style: const TextStyle(
                      color: AppColors.red,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () async {
                    await ref.read(authRepositoryProvider).signOut();
                    if (context.mounted) context.go('/');
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _OrderStatusChip extends StatelessWidget {
  const _OrderStatusChip({required this.status, required this.strings});

  final OrderStatus status;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      OrderStatus.delivered => (AppColors.secondarySoft, AppColors.inStock),
      OrderStatus.cancelled => (AppColors.redSoft, AppColors.red),
      OrderStatus.outForDelivery => (AppColors.primarySoft, AppColors.primary),
      _ => (AppColors.orangeSoft, AppColors.orangeDark),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        strings.orderStatusLabel(status),
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}
