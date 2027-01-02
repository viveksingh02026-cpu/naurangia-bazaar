import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminSettingsTab extends ConsumerStatefulWidget {
  const AdminSettingsTab({super.key});

  @override
  ConsumerState<AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends ConsumerState<AdminSettingsTab> {
  final _formKey = GlobalKey<FormState>();
  final _marketNameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _supportPhoneCtrl = TextEditingController();
  final _supportWaCtrl = TextEditingController();
  final _supportEmailCtrl = TextEditingController();
  final _etaCtrl = TextEditingController();
  final _noticeEnCtrl = TextEditingController();
  final _noticeHiCtrl = TextEditingController();
  bool _maintenanceMode = false;
  bool _deliveryEnabled = true;
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _marketNameCtrl.dispose();
    _taglineCtrl.dispose();
    _supportPhoneCtrl.dispose();
    _supportWaCtrl.dispose();
    _supportEmailCtrl.dispose();
    _etaCtrl.dispose();
    _noticeEnCtrl.dispose();
    _noticeHiCtrl.dispose();
    super.dispose();
  }

  void _hydrateOnce(AppSettings settings) {
    if (_hydrated) return;
    _hydrated = true;
    _marketNameCtrl.text = settings.marketName;
    _taglineCtrl.text = settings.tagline;
    _supportPhoneCtrl.text = settings.supportPhone;
    _supportWaCtrl.text = settings.supportWhatsapp;
    _supportEmailCtrl.text = settings.supportEmail;
    _etaCtrl.text = settings.defaultDeliveryMinutes.toString();
    _noticeEnCtrl.text = settings.noticeBannerEn;
    _noticeHiCtrl.text = settings.noticeBannerHi;
    _maintenanceMode = settings.maintenanceMode;
    _deliveryEnabled = settings.deliveryEnabled;
  }

  Future<void> _save(String adminUid, AppSettings current) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).updateSettings(
            adminUid: adminUid,
            settings: current.copyWith(
              marketName: _marketNameCtrl.text.trim(),
              tagline: _taglineCtrl.text.trim(),
              supportPhone: _supportPhoneCtrl.text.trim(),
              supportWhatsapp: _supportWaCtrl.text.trim(),
              supportEmail: _supportEmailCtrl.text.trim(),
              defaultDeliveryMinutes:
                  (int.tryParse(_etaCtrl.text.trim()) ?? 45).clamp(15, 240),
              deliveryEnabled: _deliveryEnabled,
              noticeBannerEn: _noticeEnCtrl.text.trim(),
              noticeBannerHi: _noticeHiCtrl.text.trim(),
              maintenanceMode: _maintenanceMode,
            ),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marketplace settings saved.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save settings: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(publicSettingsProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final adminUid = profile?.uid ?? '';
    final isSuperAdmin = profile?.isSuperAdmin ?? false;
    final users = ref.watch(adminUsersProvider).value ?? const <AppUser>[];

    return settingsAsync.when(
      loading: () => const AppLoadingState(),
      error: (e, _) => AppErrorState(
        message: 'Could not load settings: $e',
        onRetry: () => ref.invalidate(publicSettingsProvider),
      ),
      data: (settings) {
        _hydrateOnce(settings);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Platform & Delivery Settings',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _marketNameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Marketplace Name *',
                              ),
                              validator: (v) =>
                                  (v?.trim().isEmpty ?? true) ? 'Required' : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _taglineCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Brand Tagline *',
                              ),
                              validator: (v) =>
                                  (v?.trim().isEmpty ?? true) ? 'Required' : null,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _supportPhoneCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Support Phone',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextFormField(
                                    controller: _supportWaCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Support WhatsApp',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _supportEmailCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Support Email',
                              ),
                            ),
                            const SizedBox(height: 12),
                            SwitchListTile(
                              title: const Text('Show Delivery Countdown Header'),
                              subtitle: const Text(
                                'Displays live estimated delivery window in Customer Home.',
                              ),
                              value: _deliveryEnabled,
                              onChanged: (v) =>
                                  setState(() => _deliveryEnabled = v),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _etaCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Default Delivery Window (Minutes)',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _noticeEnCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Public Notice Banner (English)',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _noticeHiCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Public Notice Banner (Hindi)',
                              ),
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile(
                              title: const Text('Maintenance Mode'),
                              subtitle: const Text(
                                'Shows maintenance alert across the public storefront.',
                              ),
                              value: _maintenanceMode,
                              onChanged: (v) =>
                                  setState(() => _maintenanceMode = v),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed:
                                  _saving ? null : () => _save(adminUid, settings),
                              icon: const Icon(Icons.save_outlined),
                              label: Text(_saving ? 'Saving...' : 'Save Settings'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (isSuperAdmin) ...[
                    const SizedBox(height: 18),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.security_rounded,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Super Admin: Sub-Admin Access Control',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Only the Super Admin can promote or revoke staff Admin access on existing registered accounts.',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            for (final u in users.where((u) =>
                                u.role == UserRole.admin ||
                                u.role == UserRole.customer))
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  '${u.displayName} (${u.phone.isNotEmpty ? u.phone : u.email})',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                subtitle: Text('Role: ${u.role.value}'),
                                trailing: Switch(
                                  value: u.role == UserRole.admin,
                                  activeThumbColor: AppColors.primary,
                                  onChanged: (makeAdmin) => ref
                                      .read(authRepositoryProvider)
                                      .updateUserRole(
                                        superAdminUid: adminUid,
                                        targetUid: u.uid,
                                        newRole: makeAdmin
                                            ? UserRole.admin
                                            : UserRole.customer,
                                        isActive: true,
                                      ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
