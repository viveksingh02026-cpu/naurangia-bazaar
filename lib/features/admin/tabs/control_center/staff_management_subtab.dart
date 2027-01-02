import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class StaffManagementSubtab extends ConsumerStatefulWidget {
  const StaffManagementSubtab({super.key, required this.actor});

  final AppUser actor;

  @override
  ConsumerState<StaffManagementSubtab> createState() =>
      _StaffManagementSubtabState();
}

class _StaffManagementSubtabState extends ConsumerState<StaffManagementSubtab> {
  final _searchCtrl = TextEditingController();
  String _roleFilter = 'all';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor(AppUser target, List<MarketArea> areas) async {
    final isSelf = target.uid == widget.actor.uid;
    final isPrimarySuperAdmin =
        target.email.trim().toLowerCase() == AppConfig.superAdminEmail;

    UserRole draftRole = target.role;
    String draftStatus = target.adminStatus;
    Map<String, bool> draftPerms = Map<String, bool>.from(target.permissions);
    List<String> draftAreas = List<String>.from(target.assignedAreas);
    bool saving = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isProtectedSuperAdmin = isSelf || isPrimarySuperAdmin;
            return AlertDialog(
              title: Text(
                'Staff Role & Access: ${target.displayName.isEmpty ? target.email : target.displayName}',
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${target.email} · UID: ${target.uid}',
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                      if (isProtectedSuperAdmin) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.orangeSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.lock_outline_rounded,
                                  size: 18, color: AppColors.orangeDark),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Self-lockout guard active: your Super Admin role and active status cannot be demoted or suspended.',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      DropdownButtonFormField<UserRole>(
                        initialValue: draftRole,
                        decoration: const InputDecoration(labelText: 'Role'),
                        items: UserRole.values.map((r) {
                          return DropdownMenuItem<UserRole>(
                            value: r,
                            child: Text(r.value),
                          );
                        }).toList(),
                        onChanged: isProtectedSuperAdmin
                            ? null
                            : (next) {
                                if (next == null) return;
                                setDialogState(() {
                                  draftRole = next;
                                  if (next == UserRole.subAdmin &&
                                      draftPerms.isEmpty) {
                                    draftPerms = AdminPermissionsCatalog
                                        .defaultsForSubAdmin();
                                  } else if (next == UserRole.areaManager &&
                                      draftPerms.isEmpty) {
                                    draftPerms = AdminPermissionsCatalog
                                        .defaultsForAreaManager();
                                  }
                                  errorMsg = null;
                                });
                              },
                      ),
                      const SizedBox(height: 12),
                      if (draftRole.isAdminLevel ||
                          draftRole == UserRole.deliveryBoy)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            draftRole == UserRole.deliveryBoy
                                ? 'Delivery Account Active'
                                : 'Staff Account Active',
                          ),
                          subtitle: Text(
                            draftRole == UserRole.deliveryBoy
                                ? 'Turn OFF to immediately revoke delivery order access.'
                                : 'Turn OFF to immediately suspend admin write access.',
                          ),
                          value: draftStatus == 'active',
                          onChanged: isProtectedSuperAdmin
                              ? null
                              : (active) => setDialogState(() {
                                    draftStatus =
                                        active ? 'active' : 'suspended';
                                  }),
                        ),
                      if (draftRole == UserRole.areaManager ||
                          draftRole == UserRole.deliveryBoy) ...[
                        const Divider(height: 20),
                        Text(
                          draftRole == UserRole.deliveryBoy
                              ? 'Assigned Delivery Areas (Required)'
                              : 'Assigned Areas (Required for Area Manager)',
                          style: Theme.of(ctx)
                              .textTheme
                              .labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: areas.map((area) {
                            final selected = draftAreas.contains(area.areaId);
                            return FilterChip(
                              label: Text('${area.nameEn} (${area.areaId})'),
                              selected: selected,
                              onSelected: (val) => setDialogState(() {
                                if (val) {
                                  if (!draftAreas.contains(area.areaId)) {
                                    draftAreas.add(area.areaId);
                                  }
                                } else {
                                  draftAreas.remove(area.areaId);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                      ],
                      if (draftRole == UserRole.subAdmin ||
                          draftRole == UserRole.areaManager) ...[
                        const Divider(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Granular Module Permissions',
                                style: Theme.of(ctx)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            TextButton(
                              onPressed: () => setDialogState(() {
                                draftPerms = draftRole == UserRole.areaManager
                                    ? AdminPermissionsCatalog
                                        .defaultsForAreaManager()
                                    : AdminPermissionsCatalog
                                        .defaultsForSubAdmin();
                              }),
                              child: const Text('Apply Preset'),
                            ),
                          ],
                        ),
                        for (final meta in AdminPermissionsCatalog.all)
                          if (draftRole != UserRole.areaManager ||
                              meta.forAreaManager)
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(meta.label),
                              subtitle: Text(
                                meta.description,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              value: draftPerms[meta.key] == true,
                              onChanged: (v) => setDialogState(() {
                                draftPerms[meta.key] = v ?? false;
                              }),
                            ),
                      ],
                      if (errorMsg != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          errorMsg!,
                          style: const TextStyle(
                            color: AppColors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: (saving || isProtectedSuperAdmin)
                      ? null
                      : () async {
                          setDialogState(() {
                            saving = true;
                            errorMsg = null;
                          });
                          try {
                            await ref
                                .read(authRepositoryProvider)
                                .updateStaffAccess(
                                  actor: widget.actor,
                                  targetUid: target.uid,
                                  newRole: draftRole,
                                  adminStatus: draftStatus,
                                  permissions: draftPerms,
                                  assignedAreas: draftAreas,
                                );
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Updated ${target.email} -> ${draftRole.value} ($draftStatus)',
                                  ),
                                ),
                              );
                            }
                          } catch (err) {
                            setDialogState(() {
                              saving = false;
                              errorMsg = err.toString();
                            });
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save Staff Access'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(adminUsersProvider);
    final areas = ref.watch(adminAreasProvider).value ?? const <MarketArea>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search email, name, or UID',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              DropdownButton<String>(
                value: _roleFilter,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All Users')),
                  DropdownMenuItem(value: 'staff', child: Text('Admin Staff Only')),
                  DropdownMenuItem(value: 'sub_admin', child: Text('Sub-Admins')),
                  DropdownMenuItem(
                      value: 'area_manager', child: Text('Area Managers')),
                  DropdownMenuItem(
                      value: 'delivery_boy', child: Text('Delivery Boys')),
                  DropdownMenuItem(value: 'customer', child: Text('Customers')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _roleFilter = val);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: usersAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text('Error loading users: $err')),
            data: (users) {
              final q = _searchCtrl.text.trim().toLowerCase();
              final filtered = users.where((u) {
                if (_roleFilter == 'staff' && !u.role.isAdminLevel) {
                  return false;
                }
                if (_roleFilter != 'all' &&
                    _roleFilter != 'staff' &&
                    u.role.value != _roleFilter) {
                  return false;
                }
                if (q.isEmpty) return true;
                return u.email.toLowerCase().contains(q) ||
                    u.displayName.toLowerCase().contains(q) ||
                    u.uid.toLowerCase().contains(q);
              }).toList();

              if (filtered.isEmpty) {
                return const Center(child: Text('No matching users found.'));
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final u = filtered[index];
                  final isSelf = u.uid == widget.actor.uid;
                  final enabledPerms =
                      u.permissions.values.where((v) => v).length;
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: u.isStaffSuspended
                            ? AppColors.redSoft
                            : AppColors.primarySoft,
                        child: Icon(
                          u.role.isAdminLevel
                              ? Icons.admin_panel_settings_rounded
                              : Icons.person_outline_rounded,
                          color: u.isStaffSuspended
                              ? AppColors.red
                              : AppColors.primary,
                        ),
                      ),
                      title: Text(
                        '${u.displayName.isEmpty ? u.email : u.displayName}${isSelf ? ' (You)' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${u.email} · role=${u.role.value}'
                        '${u.role.isAdminLevel ? ' · status=${u.adminStatus} · perms=$enabledPerms' : ''}'
                        '${u.assignedAreas.isNotEmpty ? ' · areas=${u.assignedAreas.join(',')}' : ''}',
                      ),
                      trailing: OutlinedButton(
                        onPressed: () => _openEditor(u, areas),
                        child: Text(isSelf ? 'Protected' : 'Manage'),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
