import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';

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
  final _noticeEnCtrl = TextEditingController();
  final _noticeHiCtrl = TextEditingController();
  bool _maintenanceMode = false;
  bool _hydrated = false;
  bool _saving = false;

  @override
  void dispose() {
    _marketNameCtrl.dispose();
    _taglineCtrl.dispose();
    _supportPhoneCtrl.dispose();
    _supportWaCtrl.dispose();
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
    _noticeEnCtrl.text = settings.noticeBannerEn;
    _noticeHiCtrl.text = settings.noticeBannerHi;
    _maintenanceMode = settings.maintenanceMode;
  }

  Future<void> _save(String adminUid) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).updateSettings(
            adminUid: adminUid,
            settings: AppSettings(
              marketName: _marketNameCtrl.text.trim(),
              tagline: _taglineCtrl.text.trim(),
              supportPhone: _supportPhoneCtrl.text.trim(),
              supportWhatsapp: _supportWaCtrl.text.trim(),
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
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';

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
              constraints: const BoxConstraints(maxWidth: 620),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Marketplace Settings',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _marketNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Market Brand Name *',
                          ),
                          validator: (v) =>
                              (v?.trim().isEmpty ?? true) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _taglineCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Tagline *',
                          ),
                          validator: (v) =>
                              (v?.trim().isEmpty ?? true) ? 'Required' : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _supportPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Admin Support Phone',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _supportWaCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Admin Support WhatsApp',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _noticeEnCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Announcement Banner (English)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _noticeHiCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Announcement Banner (Hindi)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        SwitchListTile(
                          title: const Text('Maintenance Mode'),
                          subtitle: const Text(
                            'Temporarily show maintenance notice in the Customer App',
                          ),
                          value: _maintenanceMode,
                          onChanged: (v) =>
                              setState(() => _maintenanceMode = v),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _saving ? null : () => _save(adminUid),
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_saving ? 'Saving...' : 'Save Settings'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
