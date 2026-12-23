import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminShopsTab extends ConsumerStatefulWidget {
  const AdminShopsTab({super.key});

  @override
  ConsumerState<AdminShopsTab> createState() => _AdminShopsTabState();
}

class _AdminShopsTabState extends ConsumerState<AdminShopsTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(adminShopsProvider);
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search shops by name, owner, or phone...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openShopDialog(context, adminUid: adminUid),
                icon: const Icon(Icons.add_business_rounded),
                label: const Text('Add Shop'),
              ),
            ],
          ),
        ),
        Expanded(
          child: shopsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(
              message: 'Failed to load shops: $e',
              onRetry: () => ref.invalidate(adminShopsProvider),
            ),
            data: (shops) {
              final filtered = shops.where((s) {
                if (_search.isEmpty) return true;
                return '${s.name} ${s.nameHi} ${s.ownerName} ${s.phone} ${s.address}'
                    .toLowerCase()
                    .contains(_search);
              }).toList();

              if (filtered.isEmpty) {
                return AppEmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'No shops match',
                  subtitle: 'Create a participating Naurangia shop to get started.',
                  action: FilledButton.icon(
                    onPressed: () => _openShopDialog(context, adminUid: adminUid),
                    icon: const Icon(Icons.add_business_rounded),
                    label: const Text('Create First Shop'),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final shop = filtered[index];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              BazaarImage(
                                imageUrl: shop.imageUrl,
                                width: 52,
                                height: 52,
                                fallbackIcon: Icons.storefront_rounded,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      shop.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    if (shop.nameHi.isNotEmpty)
                                      Text(
                                        shop.nameHi,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                                color: AppColors.textSecondary),
                                      ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Owner: ${shop.ownerName} • ${shop.phone}',
                                      style: Theme.of(context).textTheme.bodyMedium,
                                    ),
                                    Text(
                                      shop.landmark.isNotEmpty
                                          ? '${shop.address} (${shop.landmark})'
                                          : shop.address,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (shop.posterUrl.isNotEmpty)
                                    const _StatusChip(
                                      label: 'Poster',
                                      bg: AppColors.primarySoft,
                                      fg: AppColors.primaryDark,
                                    ),
                                  _StatusChip(
                                    label: shop.isApproved
                                        ? 'Approved'
                                        : 'Pending',
                                    bg: shop.isApproved
                                        ? AppColors.inStockBg
                                        : AppColors.lowStockBg,
                                    fg: shop.isApproved
                                        ? AppColors.inStock
                                        : AppColors.lowStock,
                                  ),
                                  _StatusChip(
                                    label: shop.isActive ? 'Active' : 'Suspended',
                                    bg: shop.isActive
                                        ? AppColors.secondarySoft
                                        : AppColors.outOfStockBg,
                                    fg: shop.isActive
                                        ? AppColors.secondary
                                        : AppColors.outOfStock,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _openShopDialog(
                                  context,
                                  adminUid: adminUid,
                                  existing: shop,
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Edit'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await ref
                                      .read(shopRepositoryProvider)
                                      .setShopApprovalAndActive(
                                        adminUid: adminUid,
                                        shop: shop,
                                        isApproved: !shop.isApproved,
                                        isActive: shop.isActive,
                                      );
                                },
                                icon: Icon(
                                  shop.isApproved
                                      ? Icons.unpublished_outlined
                                      : Icons.verified_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  shop.isApproved ? 'Unapprove' : 'Approve',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await ref
                                      .read(shopRepositoryProvider)
                                      .setShopApprovalAndActive(
                                        adminUid: adminUid,
                                        shop: shop,
                                        isApproved: shop.isApproved,
                                        isActive: !shop.isActive,
                                      );
                                },
                                icon: Icon(
                                  shop.isActive
                                      ? Icons.pause_circle_outline
                                      : Icons.play_circle_outline,
                                  size: 18,
                                ),
                                label: Text(
                                  shop.isActive ? 'Suspend' : 'Activate',
                                ),
                              ),
                            ],
                          ),
                        ],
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

  Future<void> _openShopDialog(
    BuildContext context, {
    required String adminUid,
    Shop? existing,
  }) async {
    final strings = ref.read(appStringsProvider);
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final nameHiCtrl = TextEditingController(text: existing?.nameHi ?? '');
    final ownerCtrl = TextEditingController(text: existing?.ownerName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final waCtrl = TextEditingController(text: existing?.whatsapp ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final landmarkCtrl = TextEditingController(text: existing?.landmark ?? '');
    final hoursCtrl = TextEditingController(
      text: existing?.openingHours ?? '08:00 AM - 09:00 PM',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final posterCtrl = TextEditingController(text: existing?.posterUrl ?? '');
    var isApproved = existing?.isApproved ?? true;
    var isActive = existing?.isActive ?? true;
    var isOpen = existing?.isOpen ?? true;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(existing == null ? 'Create Shop' : 'Edit Shop'),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Shop Name (English) *',
                          ),
                          validator: (v) =>
                              (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: nameHiCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Shop Name (Hindi - Optional)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: ownerCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Owner Name *',
                          ),
                          validator: (v) =>
                              (v?.trim().length ?? 0) < 2 ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number *',
                          ),
                          validator: (v) =>
                              (v?.trim().length ?? 0) < 7 ? 'Valid phone required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: waCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'WhatsApp Number',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: addrCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Shop Address *',
                          ),
                          validator: (v) =>
                              (v?.trim().length ?? 0) < 3 ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: landmarkCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Landmark (Naurangia Chauraha...)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: hoursCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Opening Hours',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: descCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                          ),
                        ),
                        const SizedBox(height: 12),
                        BazaarImagePickerField(
                          slot: BazaarImageSlot.shopLogo,
                          controller: imageCtrl,
                          strings: strings,
                          enabled: !saving,
                          onChanged: () => setDialogState(() {}),
                        ),
                        const SizedBox(height: 12),
                        BazaarImagePickerField(
                          slot: BazaarImageSlot.shopPoster,
                          controller: posterCtrl,
                          strings: strings,
                          enabled: !saving,
                          onChanged: () => setDialogState(() {}),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          title: const Text('Approved for Public Listing'),
                          value: isApproved,
                          onChanged: (v) => setDialogState(() => isApproved = v),
                        ),
                        SwitchListTile(
                          title: const Text('Shop Active'),
                          value: isActive,
                          onChanged: (v) => setDialogState(() => isActive = v),
                        ),
                        SwitchListTile(
                          title: const Text('Currently Open'),
                          value: isOpen,
                          onChanged: (v) => setDialogState(() => isOpen = v),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() => saving = true);
                          try {
                            final shopModel = Shop(
                              shopId: existing?.shopId ?? '',
                              name: nameCtrl.text.trim(),
                              nameHi: nameHiCtrl.text.trim(),
                              ownerName: ownerCtrl.text.trim(),
                              phone: phoneCtrl.text.trim(),
                              whatsapp: waCtrl.text.trim().isEmpty
                                  ? phoneCtrl.text.trim()
                                  : waCtrl.text.trim(),
                              address: addrCtrl.text.trim(),
                              landmark: landmarkCtrl.text.trim(),
                              description: descCtrl.text.trim(),
                              openingHours: hoursCtrl.text.trim(),
                              imageUrl: imageCtrl.text.trim(),
                              posterUrl: posterCtrl.text.trim(),
                              isOpen: isOpen,
                              isApproved: isApproved,
                              isActive: isActive,
                              sellerUid: existing?.sellerUid,
                            );
                            final repo = ref.read(shopRepositoryProvider);
                            if (existing == null) {
                              await repo.createShop(
                                adminUid: adminUid,
                                shop: shopModel,
                              );
                            } else {
                              await repo.updateShopByAdmin(
                                adminUid: adminUid,
                                shop: shopModel,
                                action: 'shop_update',
                                summary: 'Updated shop ${shopModel.name}',
                              );
                            }
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Error: $e')),
                              );
                            }
                          } finally {
                            if (context.mounted) {
                              setDialogState(() => saving = false);
                            }
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
