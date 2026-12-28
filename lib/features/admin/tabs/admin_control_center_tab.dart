import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/features/admin/tabs/control_center/customer_ui_controls_subtab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/control_center/global_controls_subtab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/control_center/overrides_controls_subtab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/control_center/seller_ui_controls_subtab.dart';
import 'package:naurangia_bazaar/features/admin/tabs/control_center/staff_management_subtab.dart';

class AdminControlCenterTab extends ConsumerStatefulWidget {
  const AdminControlCenterTab({super.key});

  @override
  ConsumerState<AdminControlCenterTab> createState() =>
      _AdminControlCenterTabState();
}

class _AdminControlCenterTabState extends ConsumerState<AdminControlCenterTab> {
  UiControlsConfig? _draft;
  UiControlsConfig? _loadedSnapshot;
  bool _dirty = false;
  bool _publishing = false;
  String? _publishStatusNote;
  bool _cdnReminderVisible = false;

  void _syncDraft(UiControlsConfig live) {
    if (_draft == null ||
        (!_dirty &&
            (_loadedSnapshot == null ||
                live.configVersion != _loadedSnapshot!.configVersion))) {
      _draft = live;
      _loadedSnapshot = live;
    }
  }

  List<String> _computeChangedKeys(
    UiControlsConfig prev,
    UiControlsConfig next,
  ) {
    final keys = <String>[];
    if (prev.global.toMap().toString() != next.global.toMap().toString()) {
      keys.add('global');
    }
    if (prev.customer.toMap().toString() != next.customer.toMap().toString()) {
      keys.add('customer');
    }
    if (prev.seller.toMap().toString() != next.seller.toMap().toString()) {
      keys.add('seller');
    }
    if (prev.overrides.toMap().toString() !=
        next.overrides.toMap().toString()) {
      keys.add('overrides');
    }
    return keys;
  }

  Future<void> _publishChanges(AppUser actor) async {
    final draft = _draft;
    final prev = _loadedSnapshot ?? UiControlsConfig.defaults();
    if (draft == null) return;
    setState(() {
      _publishing = true;
      _publishStatusNote = null;
    });
    try {
      final changedKeys = _computeChangedKeys(prev, draft);
      final res = await ref.read(uiControlsRepositoryProvider).saveUiControls(
            actor: actor,
            nextConfig: draft,
            previousConfig: prev,
            changedKeys: changedKeys,
          );
      ref.invalidate(uiControlsProvider);
      if (mounted) {
        setState(() {
          _draft = res.config;
          _loadedSnapshot = res.config;
          _dirty = false;
          _publishing = false;
          _cdnReminderVisible = res.cdnModeEnabled;
          _publishStatusNote =
              'Published UI Controls v${res.config.configVersion} to Firestore.';
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() => _publishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Publish failed: $err')),
        );
      }
    }
  }

  Future<void> _confirmReset(AppUser actor) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset All UI Controls to Defaults?'),
        content: const Text(
          'This restores Maintenance Mode = Off, enables all default Customer & Seller modules, and clears global overrides in settings/ui_controls.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset & Publish'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _publishing = true);
    try {
      final prev = _loadedSnapshot ?? UiControlsConfig.defaults();
      final res = await ref.read(uiControlsRepositoryProvider).resetToDefaults(
            actor: actor,
            previousConfig: prev,
          );
      ref.invalidate(uiControlsProvider);
      if (mounted) {
        setState(() {
          _draft = res.config;
          _loadedSnapshot = res.config;
          _dirty = false;
          _publishing = false;
          _cdnReminderVisible = res.cdnModeEnabled;
          _publishStatusNote =
              'Reset & published defaults (v${res.config.configVersion}).';
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() => _publishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reset failed: $err')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(currentUserProfileProvider).value;
    final controlsAsync = ref.watch(uiControlsProvider);

    if (actor == null || !actor.isAdmin) {
      return const Center(child: Text('Admin access required.'));
    }

    return controlsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Error loading UI controls: $err')),
      data: (liveControls) {
        _syncDraft(liveControls);
        final draft = _draft ?? liveControls;

        final subTabs = <({String label, Widget view})>[
          if (actor.isSuperAdmin)
            (
              label: 'Global System',
              view: GlobalControlsSubtab(
                controls: draft.global,
                onChanged: (next) => setState(() {
                  _draft = draft.copyWith(global: next);
                  _dirty = true;
                }),
              ),
            ),
          if (actor.isSuperAdmin ||
              actor.hasPermission(AdminPermissionKeys.toggleCustomerUiSections))
            (
              label: 'Customer UI',
              view: CustomerUiControlsSubtab(
                controls: draft.customer,
                onChanged: (next) => setState(() {
                  _draft = draft.copyWith(customer: next);
                  _dirty = true;
                }),
              ),
            ),
          if (actor.isSuperAdmin)
            (
              label: 'Seller UI',
              view: SellerUiControlsSubtab(
                controls: draft.seller,
                onChanged: (next) => setState(() {
                  _draft = draft.copyWith(seller: next);
                  _dirty = true;
                }),
              ),
            ),
          if (actor.isSuperAdmin ||
              actor.hasPermission(AdminPermissionKeys.manageAreaOverrides) ||
              actor.hasPermission(AdminPermissionKeys.manageSellerOverrides))
            (
              label: 'Seller & Area Overrides',
              view: OverridesControlsSubtab(
                actor: actor,
                overrides: draft.overrides,
                onGlobalOverridesChanged: (next) => setState(() {
                  _draft = draft.copyWith(overrides: next);
                  _dirty = true;
                }),
              ),
            ),
          if (actor.isSuperAdmin)
            (
              label: 'Staff & Roles',
              view: StaffManagementSubtab(actor: actor),
            ),
        ];

        if (subTabs.isEmpty) {
          return const Center(
            child: Text('You do not have Control Center permissions.'),
          );
        }

        return DefaultTabController(
          length: subTabs.length,
          child: Column(
            children: [
              Material(
                color: Colors.white,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Control Center · v${draft.configVersion}',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (_dirty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.orangeSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Unsaved Draft',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orangeDark,
                                ),
                              ),
                            ),
                          if (actor.isSuperAdmin) ...[
                            OutlinedButton.icon(
                              onPressed:
                                  _publishing ? null : () => _confirmReset(actor),
                              icon: const Icon(Icons.restore_rounded, size: 18),
                              label: const Text('Reset to Defaults'),
                            ),
                            FilledButton.icon(
                              onPressed: (_publishing || !_dirty)
                                  ? null
                                  : () => _publishChanges(actor),
                              icon: _publishing
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.publish_rounded, size: 18),
                              label: const Text('Save & Publish Changes'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_publishStatusNote != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _publishStatusNote!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.secondaryDark,
                              ),
                            ),
                            if (_cdnReminderVisible)
                              const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text(
                                  'CDN note: Customer CDN mode (USE_CDN_CATALOG=true) is active. Run CDN publish (publish_cdn.mjs) so live CDN customers receive /data/ui_controls.json at 0 Firestore reads.',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
                        ),
                      ),
                    TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [for (final t in subTabs) Tab(text: t.label)],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [for (final t in subTabs) t.view],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
