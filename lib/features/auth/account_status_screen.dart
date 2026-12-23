import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';

class AccountStatusScreen extends ConsumerWidget {
  const AccountStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authUser = ref.watch(firebaseAuthStateProvider).value;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final settings = ref.watch(publicSettingsProvider).value;
    final strings = ref.watch(appStringsProvider);

    final profile = profileAsync.value;
    final title = profile == null
        ? 'Account Not Assigned Yet'
        : !profile.isActive
            ? 'Account Suspended'
            : 'Shop Verification Pending';

    final description = profile == null
        ? 'Your sign-in (${authUser?.email ?? ''}) is not assigned to an active Admin or Seller role. Please ask the Naurangia Bazaar Market Admin to assign your seller profile.'
        : !profile.isActive
            ? 'Your seller account is currently suspended. Please contact the Market Admin for assistance.'
            : 'Your seller account is missing a verified shop assignment. Please contact the Market Admin.';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account Status'),
        leading: IconButton(
          icon: const Icon(Icons.home_outlined),
          onPressed: () => context.go('/'),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 48,
                      color: AppColors.lowStock,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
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
                    const SizedBox(height: 20),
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
                              if (context.mounted) {
                                context.go('/login');
                              }
                            },
                            child: const Text('Sign Out'),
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
