import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';

/// Super Admin configuration screen for UPI QR / UPI ID payments and
/// Home Delivery fee/minimum-order settings.
class AdminUpiDeliverySettingsTab extends ConsumerStatefulWidget {
  const AdminUpiDeliverySettingsTab({super.key});

  @override
  ConsumerState<AdminUpiDeliverySettingsTab> createState() =>
      _AdminUpiDeliverySettingsTabState();
}

class _AdminUpiDeliverySettingsTabState
    extends ConsumerState<AdminUpiDeliverySettingsTab> {
  final _formKey = GlobalKey<FormState>();
  final _upiIdCtrl = TextEditingController();
  final _upiNameCtrl = TextEditingController();
  final _upiQrCtrl = TextEditingController();
  final _minOrderCtrl = TextEditingController();
  final _deliveryFeeCtrl = TextEditingController();
  final _etaCtrl = TextEditingController();
  final _announcementCtrl = TextEditingController();
  bool _deliveryEnabled = true;
  String? _hydratedSignature;
  bool _saving = false;
  bool _reloading = false;
  String? _saveError;

  @override
  void dispose() {
    _upiIdCtrl.dispose();
    _upiNameCtrl.dispose();
    _upiQrCtrl.dispose();
    _minOrderCtrl.dispose();
    _deliveryFeeCtrl.dispose();
    _etaCtrl.dispose();
    _announcementCtrl.dispose();
    super.dispose();
  }

  String _signatureFor(AppSettings s) =>
      '${s.adminUpiId}|${s.adminUpiName}|${s.adminUpiQrUrl.length}|${s.minOrderAmount}|${s.deliveryFee}|${s.defaultDeliveryMinutes}|${s.announcementText}|${s.deliveryEnabled}';

  void _syncFromSettings(AppSettings s, {bool force = false}) {
    final sig = _signatureFor(s);
    if (!force && _hydratedSignature == sig) return;
    _hydratedSignature = sig;
    _upiIdCtrl.text = s.adminUpiId;
    _upiNameCtrl.text =
        s.adminUpiName.trim().isNotEmpty ? s.adminUpiName : 'Naurangia Bazaar';
    _upiQrCtrl.text = s.adminUpiQrUrl;
    _minOrderCtrl.text = s.minOrderAmount % 1 == 0
        ? s.minOrderAmount.toInt().toString()
        : s.minOrderAmount.toStringAsFixed(2);
    _deliveryFeeCtrl.text = s.deliveryFee % 1 == 0
        ? s.deliveryFee.toInt().toString()
        : s.deliveryFee.toStringAsFixed(2);
    _etaCtrl.text = s.defaultDeliveryMinutes.toString();
    _announcementCtrl.text = s.announcementText;
    _deliveryEnabled = s.deliveryEnabled;
  }

  Future<void> _reloadLive() async {
    setState(() {
      _reloading = true;
      _saveError = null;
      _hydratedSignature = null;
    });
    ref.invalidate(publicSettingsProvider);
    ref.invalidate(uiControlsProvider);
    try {
      final fresh = await ref.read(publicSettingsProvider.future);
      if (mounted) {
        _syncFromSettings(fresh, force: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saveError = 'Reload failed: $e');
      }
    } finally {
      if (mounted) setState(() => _reloading = false);
    }
  }

  Future<void> _save(AppUser actor, AppSettings current) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final upiId = _upiIdCtrl.text.trim();
    final upiName = _upiNameCtrl.text.trim().isNotEmpty
        ? _upiNameCtrl.text.trim()
        : 'Naurangia Bazaar';
    final upiQr = _upiQrCtrl.text.trim();
    final minOrder = double.tryParse(_minOrderCtrl.text.trim()) ??
        AppDeliveryConfig.defaultMinOrderAmount;
    final deliveryFee = double.tryParse(_deliveryFeeCtrl.text.trim()) ??
        AppDeliveryConfig.defaultDeliveryFee;
    final eta = (int.tryParse(_etaCtrl.text.trim()) ?? 45).clamp(15, 240);
    final announcement = _announcementCtrl.text.trim();

    if (upiQr.isNotEmpty && upiQr.startsWith('data:image/') && upiQr.length > 100000) {
      setState(() {
        _saveError =
            'QR image size too large (${(upiQr.length / 1024).toStringAsFixed(0)} KB). Please pick a smaller image (under 95 KB).';
      });
      return;
    }

    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final updated = current.copyWith(
        adminUpiId: upiId,
        adminUpiName: upiName,
        adminUpiQrUrl: upiQr,
        minOrderAmount: minOrder < 0 ? 0 : minOrder,
        deliveryFee: deliveryFee < 0 ? 0 : deliveryFee,
        defaultDeliveryMinutes: eta,
        deliveryEnabled: _deliveryEnabled,
        announcementText: announcement,
      );

      // 1. Save to primary settings/public doc (throws on failure — never silent).
      await ref.read(settingsRepositoryProvider).updateSettings(
            adminUid: actor.uid,
            settings: updated,
          );

      // 2. Mirror into settings/ui_controls so customer CDN mode stays synced.
      //    Do NOT swallow errors — surface exact failure so Admin knows!
      final uiRepo = ref.read(uiControlsRepositoryProvider);
      final prevControls = await uiRepo.fetchUiControls(
        forceRefresh: true,
        preferLiveFirestore: true,
      );
      final nextControls = prevControls.copyWith(
        global: prevControls.global.copyWith(
          minOrderAmount: updated.minOrderAmount,
          deliveryFee: updated.deliveryFee,
          adminUpiId: updated.adminUpiId,
          adminUpiName: updated.adminUpiName,
          adminUpiQrUrl: updated.adminUpiQrUrl,
        ),
      );
      await uiRepo.saveUiControls(
        actor: actor,
        nextConfig: nextControls,
        previousConfig: prevControls,
        changedKeys: const <String>[
          'adminUpiId',
          'adminUpiName',
          'adminUpiQrUrl',
          'minOrderAmount',
          'deliveryFee',
        ],
      );

      // 3. Refresh providers immediately and sync controllers to persisted state.
      _syncFromSettings(updated, force: true);
      ref.invalidate(publicSettingsProvider);
      ref.invalidate(uiControlsProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.inStock,
          content: Text('UPI & Delivery Settings saved and synced live.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saveError = 'Save failed: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.redDark,
          content: Text('Failed to save settings: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(currentUserProfileProvider).value;
    if (actor == null || !actor.isSuperAdmin) {
      return const AppEmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Super Admin access required',
        subtitle: 'Only Super Admin can configure UPI & Delivery settings.',
      );
    }

    final settingsAsync = ref.watch(publicSettingsProvider);
    final strings = ref.watch(appStringsProvider);

    return settingsAsync.when(
      loading: () => const AppLoadingState(),
      error: (e, _) => AppErrorState(
        message: 'Could not load settings: $e',
        onRetry: () => ref.invalidate(publicSettingsProvider),
      ),
      data: (settings) {
        if (!_saving) {
          _syncFromSettings(settings);
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_saveError != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.redSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.red.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _saveError!,
                          style: const TextStyle(
                            color: AppColors.redDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.qr_code_2_rounded,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'UPI Payment Settings',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Reload Live Settings',
                                  onPressed: _reloading || _saving
                                      ? null
                                      : _reloadLive,
                                  icon: _reloading
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.refresh_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Customers paying via UPI will see this QR code and launch GPay / PhonePe / Paytm with the exact bill amount pre-filled.',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _upiIdCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Admin UPI ID',
                                hintText: 'e.g. naurangiabazaar@ybl',
                                prefixIcon: Icon(Icons.alternate_email_rounded),
                              ),
                              validator: (v) {
                                final t = v?.trim() ?? '';
                                if (t.isNotEmpty && !t.contains('@')) {
                                  return 'Enter a valid UPI ID (must contain @)';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _upiNameCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Payee Display Name',
                                hintText: 'e.g. Naurangia Bazaar',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            BazaarImagePickerField(
                              slot: BazaarImageSlot.upiQr,
                              controller: _upiQrCtrl,
                              strings: strings,
                            ),
                          ],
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
                            const Row(
                              children: [
                                Icon(
                                  Icons.local_shipping_outlined,
                                  color: AppColors.secondaryDark,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Delivery & Minimum Order',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _minOrderCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Min Order (₹)',
                                      prefixIcon:
                                          Icon(Icons.currency_rupee_rounded),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextFormField(
                                    controller: _deliveryFeeCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Delivery Fee (₹)',
                                      prefixIcon: Icon(Icons.delivery_dining),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _etaCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Default Delivery Window (Minutes)',
                                prefixIcon: Icon(Icons.timer_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _announcementCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Top Announcement Strip Message',
                                hintText:
                                    '₹250+ ke order par Naurangia mein Home Delivery!',
                              ),
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Delivery Enabled'),
                              subtitle: const Text(
                                'Shows delivery countdown & Home Delivery info.',
                              ),
                              value: _deliveryEnabled,
                              onChanged: (v) =>
                                  setState(() => _deliveryEnabled = v),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed:
                            _saving ? null : () => _save(actor, settings),
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save_rounded),
                        label: Text(
                          _saving
                              ? 'Saving...'
                              : 'Save UPI & Delivery Settings',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
