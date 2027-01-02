import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

/// Dedicated Super Admin screen to view active Delivery Boys, search any
/// registered user by phone/name/email, and assign or revoke `delivery_boy`
/// access + `assignedAreas`.
class AdminDeliveryBoysTab extends ConsumerStatefulWidget {
  const AdminDeliveryBoysTab({super.key});

  @override
  ConsumerState<AdminDeliveryBoysTab> createState() =>
      _AdminDeliveryBoysTabState();
}

class _AdminDeliveryBoysTabState extends ConsumerState<AdminDeliveryBoysTab> {
  final _searchCtrl = TextEditingController();
  bool _showAllUsers = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openDeliveryBoyDialog({
    required AppUser actor,
    required AppUser target,
    required List<MarketArea> areas,
  }) async {
    final isPrimarySuperAdmin =
        target.email.trim().toLowerCase() == AppConfig.superAdminEmail;
    if (isPrimarySuperAdmin || target.uid == actor.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Super Admin account cannot be changed to delivery boy.'),
        ),
      );
      return;
    }

    bool isDeliveryBoy = target.role == UserRole.deliveryBoy;
    bool isActive = target.adminStatus != 'suspended';
    final selectedAreas = List<String>.from(target.assignedAreas);
    if (selectedAreas.isEmpty && target.areaId.trim().isNotEmpty) {
      selectedAreas.add(target.areaId.trim());
    }
    bool saving = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            target.displayName.isNotEmpty ? target.displayName : target.email,
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${target.phone.isNotEmpty ? '${target.phone} • ' : ''}${target.email}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Assign Delivery Boy Role',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      isDeliveryBoy
                          ? 'Role: delivery_boy (can claim & deliver orders)'
                          : 'Off: reverts account to customer role',
                      style: const TextStyle(fontSize: 12),
                    ),
                    value: isDeliveryBoy,
                    activeThumbColor: AppColors.primary,
                    onChanged: (v) => setDialogState(() {
                      isDeliveryBoy = v;
                      errorMsg = null;
                    }),
                  ),
                  if (isDeliveryBoy) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Account Active',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Turn off to pause this delivery partner immediately.',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: isActive,
                      onChanged: (v) => setDialogState(() => isActive = v),
                    ),
                    const Divider(height: 18),
                    const Text(
                      'Assigned Delivery Areas *',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (areas.isEmpty)
                      const Text(
                        'No areas found. Add areas in Area Management first.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: areas.map((area) {
                          final picked = selectedAreas.contains(area.areaId);
                          return FilterChip(
                            label: Text(area.nameEn),
                            selected: picked,
                            selectedColor: AppColors.primarySoft,
                            onSelected: (val) => setDialogState(() {
                              if (val) {
                                if (!selectedAreas.contains(area.areaId)) {
                                  selectedAreas.add(area.areaId);
                                }
                              } else {
                                selectedAreas.remove(area.areaId);
                              }
                              errorMsg = null;
                            }),
                          );
                        }).toList(),
                      ),
                  ],
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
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
              onPressed: saving
                  ? null
                  : () async {
                      if (isDeliveryBoy && selectedAreas.isEmpty) {
                        setDialogState(() {
                          errorMsg = 'Select at least 1 delivery area.';
                        });
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        errorMsg = null;
                      });
                      try {
                        await ref.read(authRepositoryProvider).updateStaffAccess(
                              actor: actor,
                              targetUid: target.uid,
                              newRole: isDeliveryBoy
                                  ? UserRole.deliveryBoy
                                  : UserRole.customer,
                              adminStatus: isActive ? 'active' : 'suspended',
                              permissions: const <String, bool>{},
                              assignedAreas:
                                  isDeliveryBoy ? selectedAreas : const <String>[],
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isDeliveryBoy
                                    ? '${target.displayName} assigned as Delivery Boy (${selectedAreas.join(", ")}).'
                                    : 'Delivery Boy role revoked for ${target.displayName}.',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() {
                          saving = false;
                          errorMsg = '$e';
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(currentUserProfileProvider).value;
    if (actor == null || !actor.isSuperAdmin) {
      return const AppEmptyState(
        icon: Icons.admin_panel_settings_outlined,
        title: 'Super Admin access required',
        subtitle: 'Only Super Admin can assign or revoke Delivery Boy roles.',
      );
    }

    final usersAsync = ref.watch(adminUsersProvider);
    final areas = ref.watch(adminAreasProvider).value ?? const <MarketArea>[];
    final orders = ref.watch(adminOrdersProvider).value ?? const <BazaarOrder>[];
    final areaNames = {for (final a in areas) a.areaId: a.nameEn};

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Search by phone, name, or email...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Delivery Boys'),
                    selected: !_showAllUsers,
                    selectedColor: AppColors.primarySoft,
                    onSelected: (_) => setState(() => _showAllUsers = false),
                  ),
                  ChoiceChip(
                    label: const Text('Add from All Users'),
                    selected: _showAllUsers,
                    selectedColor: AppColors.primarySoft,
                    onSelected: (_) => setState(() => _showAllUsers = true),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: usersAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: '$e'),
            data: (users) {
              final q = _searchCtrl.text.trim().toLowerCase();
              final eligible = users.where((u) {
                if (u.uid == actor.uid) return false;
                if (!_showAllUsers && u.role != UserRole.deliveryBoy) {
                  return false;
                }
                if (_showAllUsers && u.role.isAdminLevel) {
                  return false;
                }
                if (q.isEmpty) return true;
                return '${u.displayName} ${u.phone} ${u.email} ${u.assignedAreas.join(" ")}'
                    .toLowerCase()
                    .contains(q);
              }).toList()
                ..sort((a, b) {
                  final aDb = a.role == UserRole.deliveryBoy ? 0 : 1;
                  final bDb = b.role == UserRole.deliveryBoy ? 0 : 1;
                  if (aDb != bDb) return aDb.compareTo(bDb);
                  return a.displayName.compareTo(b.displayName);
                });

              final activeBoyCount = users
                  .where((u) =>
                      u.role == UserRole.deliveryBoy &&
                      u.adminStatus != 'suspended')
                  .length;

              if (eligible.isEmpty) {
                return AppEmptyState(
                  icon: Icons.delivery_dining_rounded,
                  title: _showAllUsers
                      ? 'No matching users found'
                      : 'No delivery boys assigned yet',
                  subtitle: _showAllUsers
                      ? 'Try searching with a different phone number or name.'
                      : 'Switch to "Add from All Users" to promote any user to Delivery Boy.',
                  action: !_showAllUsers
                      ? FilledButton.icon(
                          onPressed: () => setState(() => _showAllUsers = true),
                          icon: const Icon(Icons.person_add_alt_1_rounded),
                          label: const Text('Assign Delivery Boy'),
                        )
                      : null,
                );
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                children: [
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.delivery_dining_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '$activeBoyCount active delivery boy(s) • Showing ${eligible.length} account(s)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final u in eligible)
                    Builder(
                      builder: (context) {
                        final isBoy = u.role == UserRole.deliveryBoy;
                        final activeCount = orders
                            .where((o) =>
                                o.deliveryBoyId == u.uid &&
                                (o.status == OrderStatus.assigned ||
                                    o.status == OrderStatus.outForDelivery))
                            .length;
                        final areaLabel = u.assignedAreas.isEmpty
                            ? 'No area'
                            : u.assignedAreas
                                .map((id) => areaNames[id] ?? id)
                                .join(', ');
                        final isPaused = u.adminStatus == 'suspended';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: isBoy
                                      ? (isPaused
                                          ? AppColors.redSoft
                                          : AppColors.secondarySoft)
                                      : AppColors.surfaceMuted,
                                  child: Icon(
                                    isBoy
                                        ? Icons.delivery_dining_rounded
                                        : Icons.person_outline_rounded,
                                    color: isBoy
                                        ? (isPaused
                                            ? AppColors.red
                                            : AppColors.inStock)
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        u.displayName.isNotEmpty
                                            ? u.displayName
                                            : u.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        u.phone.isNotEmpty
                                            ? '${u.phone} • ${u.email}'
                                            : u.email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      if (isBoy)
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            _MiniTag(
                                              label: isPaused
                                                  ? 'Paused'
                                                  : 'Active',
                                              bg: isPaused
                                                  ? AppColors.redSoft
                                                  : AppColors.secondarySoft,
                                              fg: isPaused
                                                  ? AppColors.red
                                                  : AppColors.inStock,
                                            ),
                                            _MiniTag(
                                              label: areaLabel,
                                              bg: AppColors.primarySoft,
                                              fg: AppColors.primaryDark,
                                            ),
                                            if (activeCount > 0)
                                              _MiniTag(
                                                label: '$activeCount active',
                                                bg: AppColors.orangeSoft,
                                                fg: AppColors.orangeDark,
                                              ),
                                          ],
                                        )
                                      else
                                        Text(
                                          'Current role: ${u.role.value}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.tonal(
                                  onPressed: () => _openDeliveryBoyDialog(
                                    actor: actor,
                                    target: u,
                                    areas: areas,
                                  ),
                                  child: Text(isBoy ? 'Edit' : 'Assign'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
