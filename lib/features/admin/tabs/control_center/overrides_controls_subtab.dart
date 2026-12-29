import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class OverridesControlsSubtab extends ConsumerStatefulWidget {
  const OverridesControlsSubtab({
    super.key,
    required this.actor,
    required this.overrides,
    required this.onGlobalOverridesChanged,
  });

  final AppUser actor;
  final OverridesControls overrides;
  final ValueChanged<OverridesControls> onGlobalOverridesChanged;

  @override
  ConsumerState<OverridesControlsSubtab> createState() =>
      _OverridesControlsSubtabState();
}

class _OverridesControlsSubtabState
    extends ConsumerState<OverridesControlsSubtab> {
  final Set<String> _busyIds = <String>{};

  static const List<({String key, String label})> _sellerActionDefs = [
    (key: 'seller.add_edit_products', label: 'Add / Edit Products'),
    (key: 'seller.price_stock_edit', label: 'Quick Price / Stock'),
    (key: 'seller.orders', label: 'Manage Orders'),
    (key: 'seller.upi_qr', label: 'UPI / QR Settings'),
    (key: 'seller.review_replies', label: 'Reply to Reviews'),
    (key: 'seller.ai_assist', label: 'AI Product Assistant'),
  ];

  bool get _canManageAreas =>
      widget.actor.isSuperAdmin ||
      widget.actor.hasPermission(AdminPermissionKeys.manageAreaOverrides);

  bool get _canManageSellers =>
      widget.actor.isSuperAdmin ||
      widget.actor.hasPermission(AdminPermissionKeys.manageSellerOverrides);

  Future<void> _saveAreaDocOverride(
    MarketArea area, {
    required bool bannerEnabled,
    required bool deliveryEnabled,
    required bool ordersEnabled,
    required String customNotice,
  }) async {
    setState(() => _busyIds.add('area_${area.areaId}'));
    try {
      await ref.read(areaRepositoryProvider).updateAreaOverride(
            actor: widget.actor,
            area: area,
            bannerEnabled: bannerEnabled,
            deliveryEnabled: deliveryEnabled,
            ordersEnabled: ordersEnabled,
            customNotice: customNotice,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Area override saved for ${area.nameEn}')),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update area: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove('area_${area.areaId}'));
    }
  }

  Future<void> _saveShopDocOverride(
    Shop shop, {
    required bool paused,
    required List<String> disabledActions,
  }) async {
    setState(() => _busyIds.add('shop_${shop.shopId}'));
    try {
      await ref.read(shopRepositoryProvider).updateShopOverride(
            actor: widget.actor,
            shop: shop,
            storefrontPaused: paused,
            disabledActions: disabledActions,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Shop override updated for ${shop.name}')),
        );
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update shop: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove('shop_${shop.shopId}'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final areas = ref.watch(adminAreasProvider).value ?? const <MarketArea>[];
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];

    final visibleAreas = widget.actor.isAreaManager
        ? areas.where((a) => widget.actor.canAccessArea(a.areaId)).toList()
        : areas;
    final visibleShops = widget.actor.isAreaManager
        ? shops.where((s) => widget.actor.canAccessArea(s.areaId)).toList()
        : shops;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.actor.isAreaManager)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on_outlined, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Area Manager Scope: showing overrides only for your assigned areas (${widget.actor.assignedAreas.join(', ')}). Changes save directly per area/shop.',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        if (_canManageAreas) ...[
          Text(
            'Area-Level Overrides',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (visibleAreas.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No areas available in your scope.'),
              ),
            ),
          for (final area in visibleAreas)
            _AreaOverrideCard(
              area: area,
              isSuperAdmin: widget.actor.isSuperAdmin,
              globalOverride: widget.overrides.overrideForArea(area.areaId),
              busy: _busyIds.contains('area_${area.areaId}'),
              onGlobalChanged: (nextOv) {
                final map = Map<String, AreaUiOverride>.from(
                  widget.overrides.areaOverrides,
                );
                map[area.areaId] = nextOv;
                widget.onGlobalOverridesChanged(
                  widget.overrides.copyWith(areaOverrides: map),
                );
              },
              onSaveAreaDoc: ({
                required bool bannerEnabled,
                required bool deliveryEnabled,
                required bool ordersEnabled,
                required String customNotice,
              }) =>
                  _saveAreaDocOverride(
                area,
                bannerEnabled: bannerEnabled,
                deliveryEnabled: deliveryEnabled,
                ordersEnabled: ordersEnabled,
                customNotice: customNotice,
              ),
            ),
          const SizedBox(height: 16),
        ],
        if (_canManageSellers) ...[
          Text(
            'Per-Seller Storefront & Action Overrides',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (visibleShops.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No shops available in your scope.'),
              ),
            ),
          for (final shop in visibleShops)
            _SellerOverrideCard(
              shop: shop,
              actionDefs: _sellerActionDefs,
              isSuperAdmin: widget.actor.isSuperAdmin,
              frozenInGlobal: widget.overrides.isShopFrozen(shop.shopId),
              globalDisabledActions:
                  widget.overrides.sellerDisabledActions[shop.shopId] ??
                      const <String>[],
              busy: _busyIds.contains('shop_${shop.shopId}'),
              onGlobalFreezeToggled: (freeze) {
                final frozen = List<String>.from(widget.overrides.frozenShopIds);
                if (freeze) {
                  if (!frozen.contains(shop.shopId)) frozen.add(shop.shopId);
                } else {
                  frozen.remove(shop.shopId);
                }
                widget.onGlobalOverridesChanged(
                  widget.overrides.copyWith(frozenShopIds: frozen),
                );
              },
              onGlobalActionsChanged: (actions) {
                final nextMap = Map<String, List<String>>.from(
                  widget.overrides.sellerDisabledActions,
                );
                if (actions.isEmpty) {
                  nextMap.remove(shop.shopId);
                } else {
                  nextMap[shop.shopId] = actions;
                }
                widget.onGlobalOverridesChanged(
                  widget.overrides.copyWith(sellerDisabledActions: nextMap),
                );
              },
              onSaveShopDoc: (paused, disabledActions) => _saveShopDocOverride(
                shop,
                paused: paused,
                disabledActions: disabledActions,
              ),
            ),
        ],
      ],
    );
  }
}

class _AreaOverrideCard extends StatelessWidget {
  const _AreaOverrideCard({
    required this.area,
    required this.isSuperAdmin,
    required this.globalOverride,
    required this.busy,
    required this.onGlobalChanged,
    required this.onSaveAreaDoc,
  });

  final MarketArea area;
  final bool isSuperAdmin;
  final AreaUiOverride globalOverride;
  final bool busy;
  final ValueChanged<AreaUiOverride> onGlobalChanged;
  final Future<void> Function({
    required bool bannerEnabled,
    required bool deliveryEnabled,
    required bool ordersEnabled,
    required String customNotice,
  }) onSaveAreaDoc;

  @override
  Widget build(BuildContext context) {
    final effectiveBanner =
        area.bannerEnabled && (!isSuperAdmin || globalOverride.bannerEnabled);
    final effectiveDelivery =
        area.deliveryEnabled && (!isSuperAdmin || globalOverride.deliveryEnabled);
    final effectiveOrders =
        area.ordersEnabled && (!isSuperAdmin || globalOverride.ordersEnabled);
    final currentNotice = isSuperAdmin && globalOverride.customNotice.isNotEmpty
        ? globalOverride.customNotice
        : area.customNotice;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        title: Text(
          '${area.nameEn} (${area.areaId})',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          'Banners: ${effectiveBanner ? "ON" : "OFF"} · Delivery: ${effectiveDelivery ? "ON" : "OFF"} · Orders: ${effectiveOrders ? "ON" : "OFF"}',
          style: const TextStyle(fontSize: 12),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Show Banners in This Area'),
            value: isSuperAdmin ? globalOverride.bannerEnabled : area.bannerEnabled,
            onChanged: busy
                ? null
                : (v) {
                    if (isSuperAdmin) {
                      onGlobalChanged(globalOverride.copyWith(bannerEnabled: v));
                    } else {
                      onSaveAreaDoc(
                        bannerEnabled: v,
                        deliveryEnabled: area.deliveryEnabled,
                        ordersEnabled: area.ordersEnabled,
                        customNotice: area.customNotice,
                      );
                    }
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Delivery ETA & Service Active'),
            value: isSuperAdmin
                ? globalOverride.deliveryEnabled
                : area.deliveryEnabled,
            onChanged: busy
                ? null
                : (v) {
                    if (isSuperAdmin) {
                      onGlobalChanged(
                          globalOverride.copyWith(deliveryEnabled: v));
                    } else {
                      onSaveAreaDoc(
                        bannerEnabled: area.bannerEnabled,
                        deliveryEnabled: v,
                        ordersEnabled: area.ordersEnabled,
                        customNotice: area.customNotice,
                      );
                    }
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Allow Customer Orders in This Area'),
            value: isSuperAdmin ? globalOverride.ordersEnabled : area.ordersEnabled,
            onChanged: busy
                ? null
                : (v) {
                    if (isSuperAdmin) {
                      onGlobalChanged(globalOverride.copyWith(ordersEnabled: v));
                    } else {
                      onSaveAreaDoc(
                        bannerEnabled: area.bannerEnabled,
                        deliveryEnabled: area.deliveryEnabled,
                        ordersEnabled: v,
                        customNotice: area.customNotice,
                      );
                    }
                  },
          ),
          TextFormField(
            key: ValueKey('area_notice_${area.areaId}_$currentNotice'),
            initialValue: currentNotice,
            decoration: const InputDecoration(
              labelText: 'Area Disabled/Promo Notice',
            ),
            onFieldSubmitted: (v) {
              if (isSuperAdmin) {
                onGlobalChanged(globalOverride.copyWith(customNotice: v));
              } else {
                onSaveAreaDoc(
                  bannerEnabled: area.bannerEnabled,
                  deliveryEnabled: area.deliveryEnabled,
                  ordersEnabled: area.ordersEnabled,
                  customNotice: v,
                );
              }
            },
            onChanged: isSuperAdmin
                ? (v) =>
                    onGlobalChanged(globalOverride.copyWith(customNotice: v))
                : null,
          ),
        ],
      ),
    );
  }
}

class _SellerOverrideCard extends StatelessWidget {
  const _SellerOverrideCard({
    required this.shop,
    required this.actionDefs,
    required this.isSuperAdmin,
    required this.frozenInGlobal,
    required this.globalDisabledActions,
    required this.busy,
    required this.onGlobalFreezeToggled,
    required this.onGlobalActionsChanged,
    required this.onSaveShopDoc,
  });

  final Shop shop;
  final List<({String key, String label})> actionDefs;
  final bool isSuperAdmin;
  final bool frozenInGlobal;
  final List<String> globalDisabledActions;
  final bool busy;
  final ValueChanged<bool> onGlobalFreezeToggled;
  final ValueChanged<List<String>> onGlobalActionsChanged;
  final Future<void> Function(bool paused, List<String> disabledActions)
      onSaveShopDoc;

  @override
  Widget build(BuildContext context) {
    final isPaused = shop.storefrontPaused || (isSuperAdmin && frozenInGlobal);
    final activeDisabled = isSuperAdmin
        ? <String>{...shop.disabledActions, ...globalDisabledActions}
        : shop.disabledActions.toSet();

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        title: Text(
          shop.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${shop.areaName} · ${isPaused ? "PAUSED / FROZEN" : "Active"} · ${activeDisabled.length} action(s) blocked',
          style: TextStyle(
            fontSize: 12,
            color: isPaused ? AppColors.red : AppColors.textSecondary,
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Freeze / Pause Storefront'),
            subtitle: const Text(
              'Hides shop from Customers and locks seller mutations immediately.',
            ),
            value: isSuperAdmin ? frozenInGlobal : shop.storefrontPaused,
            onChanged: busy
                ? null
                : (v) {
                    if (isSuperAdmin) {
                      onGlobalFreezeToggled(v);
                    } else {
                      onSaveShopDoc(v, shop.disabledActions);
                    }
                  },
          ),
          const Divider(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Disable Specific Seller Actions',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: actionDefs.map((def) {
              final blocked = isSuperAdmin
                  ? globalDisabledActions.contains(def.key)
                  : shop.disabledActions.contains(def.key);
              return FilterChip(
                label: Text(def.label),
                selected: blocked,
                onSelected: busy
                    ? null
                    : (val) {
                        final list = List<String>.from(
                          isSuperAdmin
                              ? globalDisabledActions
                              : shop.disabledActions,
                        );
                        if (val) {
                          if (!list.contains(def.key)) list.add(def.key);
                        } else {
                          list.remove(def.key);
                        }
                        if (isSuperAdmin) {
                          onGlobalActionsChanged(list);
                        } else {
                          onSaveShopDoc(shop.storefrontPaused, list);
                        }
                      },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
