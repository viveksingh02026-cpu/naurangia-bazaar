import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authUser = ref.watch(firebaseAuthStateProvider).value;
    final profile = ref.watch(currentUserProfileProvider).value;
    final settings = ref.watch(publicSettingsProvider).value;
    final strings = ref.watch(appStringsProvider);

    final shopId = profile?.shopId ?? profile?.requestedShopId;
    final shop = (shopId != null && shopId.isNotEmpty)
        ? ref.watch(sellerShopProvider(shopId)).value
        : null;
    final verification = (shopId != null &&
            shopId.isNotEmpty &&
            profile != null &&
            profile.role == UserRole.seller &&
            profile.verificationStatus != VerificationStatus.suspended)
        ? ref.watch(shopVerificationProvider(shopId)).value
        : null;

    final isRejected =
        profile?.verificationStatus == VerificationStatus.rejected ||
            shop?.effectiveVerificationStatus == VerificationStatus.rejected;
    final isPending = profile != null &&
        profile.role == UserRole.seller &&
        (profile.verificationStatus == VerificationStatus.pending ||
            (shop != null && !shop.isApproved));
    final isSuspended =
        profile != null && (!profile.isActive || profile.isStaffSuspended);

    final String title;
    final String description;
    final IconData icon;
    final Color accent;
    final Color bgTint;

    if (profile == null) {
      final providerEmail = authUser?.providerData
              .map((p) => (p.email ?? '').trim())
              .where((e) => e.isNotEmpty)
              .firstOrNull ??
          '';
      final identityLabel = [
        (authUser?.email ?? '').trim(),
        providerEmail,
        (authUser?.phoneNumber ?? '').trim(),
        (authUser?.displayName ?? '').trim(),
        (authUser?.uid ?? '').trim(),
      ].firstWhere((s) => s.isNotEmpty, orElse: () => 'unknown');
      title = strings.isHindi ? 'खाता अभी लिंक नहीं है' : 'Account Not Assigned Yet';
      description =
          'Your sign-in ($identityLabel) is not linked to an active profile yet. Customers can sign out and register or sign in again.';
      icon = Icons.person_search_rounded;
      accent = AppColors.primary;
      bgTint = AppColors.primarySoft;
    } else if (isRejected) {
      title = strings.isHindi
          ? 'दुकान आवेदन अस्वीकृत'
          : 'Seller Application Rejected';
      final reason = (verification?.rejectionReason.isNotEmpty == true
              ? verification!.rejectionReason
              : shop?.rejectionReason ?? '')
          .trim();
      description = reason.isNotEmpty
          ? 'Admin review note: $reason. Please contact Market Admin for assistance.'
          : 'Your shop verification request was not approved. Please contact Market Admin for details.';
      icon = Icons.cancel_outlined;
      accent = AppColors.red;
      bgTint = AppColors.redSoft;
    } else if (isSuspended) {
      title = strings.isHindi ? 'खाता निलंबित है' : 'Account Suspended';
      description = profile.role.isAdminLevel
          ? (strings.isHindi
              ? 'आपकी स्टाफ़ (${profile.role.value}) अनुमतियाँ सुपर एडमिन द्वारा निलंबित कर दी गई हैं।'
              : 'Your admin staff access (${profile.role.value}) has been suspended by the Super Admin.')
          : (strings.isHindi
              ? 'यह खाता वर्तमान में निलंबित है। कृपया मार्केट एडमिन से संपर्क करें।'
              : 'This account is currently suspended. Please contact the Market Admin for assistance.');
      icon = Icons.block_rounded;
      accent = AppColors.red;
      bgTint = AppColors.redSoft;
    } else if (isPending) {
      title = strings.isHindi
          ? 'दुकान सत्यापन लंबित है'
          : 'Shop Verification Pending';
      description = strings.isHindi
          ? 'आपका दुकानदार आवेदन मार्केट एडमिन के पास सत्यापन हेतु भेजा गया है। अनुमोदन के बाद आप डैशबोर्ड का उपयोग कर सकेंगे।'
          : 'Your seller application and verification documents are under review by the Naurangia Bazaar Admin. You can access Seller Panel once approved.';
      icon = Icons.hourglass_top_rounded;
      accent = AppColors.orangeDark;
      bgTint = AppColors.orangeSoft;
    } else {
      title = strings.isHindi ? 'सक्रिय खाता तैयार है' : 'Account Ready';
      description = 'Your account is verified and ready to use.';
      icon = Icons.verified_rounded;
      accent = AppColors.secondaryDark;
      bgTint = AppColors.secondarySoft;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.isHindi ? 'खाता स्थिति' : 'Account Status'),
        leading: IconButton(
          icon: const Icon(Icons.home_outlined),
          onPressed: () => context.go('/'),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: bgTint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 42, color: accent),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    if (shop != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              shop.name,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${shop.areaName} • ${shop.categoryName} • Docs uploaded: ${verification?.verificationDocs.length ?? shop.verificationDocs.length}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (profile != null && profile.isVerifiedSeller) ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => context.go('/seller'),
                          icon: const Icon(Icons.storefront_rounded),
                          label: const Text('Open Seller Dashboard'),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (settings != null &&
                        settings.supportPhone.trim().isNotEmpty) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => ContactLauncher.callPhone(
                            settings.supportPhone,
                          ),
                          icon: const Icon(Icons.call_rounded),
                          label: Text(
                            '${strings.callShop}: ${settings.supportPhone}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.go('/'),
                            child: Text(strings.home),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () async {
                              await ref.read(authRepositoryProvider).signOut();
                              if (context.mounted) context.go('/login');
                            },
                            child: Text(strings.signOut),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
