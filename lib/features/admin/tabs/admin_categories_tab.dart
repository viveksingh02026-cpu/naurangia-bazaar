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
import 'package:naurangia_bazaar/core/widgets/stock_badge.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminCategoriesTab extends ConsumerWidget {
  const AdminCategoriesTab({super.key});

  static const List<String> _iconKeys = <String>[
    'grocery',
    'vegetables',
    'dairy',
    'bakery',
    'pharmacy',
    'hardware',
    'electronics',
    'mobiles',
    'fashion',
    'home',
    'clothing',
    'stationery',
    'agriculture',
    'category',
  ];

  static const List<({String id, String en, String hi, String icon, String bg, int order})>
      _defaultTemplates = [
    (
      id: 'cat-grocery',
      en: 'Kirana & Grocery',
      hi: 'किराना व राशन',
      icon: 'grocery',
      bg: '#E4F7F0',
      order: 1,
    ),
    (
      id: 'cat-fashion',
      en: 'Fashion & Wear',
      hi: 'फैशन व कपड़े',
      icon: 'fashion',
      bg: '#EFEAFE',
      order: 2,
    ),
    (
      id: 'cat-mobiles',
      en: 'Mobiles & Electronics',
      hi: 'मोबाइल व इलेक्ट्रॉनिक्स',
      icon: 'mobiles',
      bg: '#E8EFFD',
      order: 3,
    ),
    (
      id: 'cat-home',
      en: 'Home & Kitchen',
      hi: 'होम व किचन',
      icon: 'home',
      bg: '#FCEFE4',
      order: 4,
    ),
    (
      id: 'cat-hardware',
      en: 'Tools & Hardware',
      hi: 'टूल्स व हार्डवेयर',
      icon: 'hardware',
      bg: '#EFEAFE',
      order: 5,
    ),
  ];

  static const List<({String label, String hex})> _bgColorPresets = [
    (label: 'Auto', hex: ''),
    (label: 'Mint', hex: '#E4F7F0'),
    (label: 'Lavender', hex: '#EFEAFE'),
    (label: 'Sky', hex: '#E8EFFD'),
    (label: 'Peach', hex: '#FCEFE4'),
    (label: 'Rose', hex: '#FCE7F3'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(adminCategoriesProvider);
    final profile = ref.watch(currentUserProfileProvider).value;
    final adminUid = profile?.uid ?? '';
    final isSuperAdmin = profile?.isSuperAdmin ?? false;
    final existingCategories = categoriesAsync.value ?? const <MarketCategory>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Bilingual Categories',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (isSuperAdmin)
                    OutlinedButton.icon(
                      onPressed: () => _loadDefaultCategories(
                        context,
                        ref,
                        adminUid: adminUid,
                        existing: existingCategories,
                      ),
                      icon: const Icon(Icons.playlist_add_rounded, size: 18),
                      label: const Text('Load Default Categories'),
                    ),
                  FilledButton.icon(
                    onPressed: () => _openCategoryDialog(
                      context,
                      ref,
                      adminUid: adminUid,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Category'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: categoriesAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(
              message: 'Failed to load categories: $e',
              onRetry: () => ref.invalidate(adminCategoriesProvider),
            ),
            data: (categories) {
              if (categories.isEmpty) {
                return AppEmptyState(
                  icon: Icons.category_outlined,
                  title: 'No categories yet',
                  subtitle:
                      'Add marketplace categories such as Grocery, Dairy, Medical, Hardware, or Stationery.',
                  action: FilledButton.icon(
                    onPressed: () => _openCategoryDialog(
                      context,
                      ref,
                      adminUid: adminUid,
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add First Category'),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          BazaarImage(
                            imageUrl: cat.imageUrl,
                            width: 44,
                            height: 44,
                            borderRadius: 10,
                            fit: BoxFit.cover,
                            fallbackIcon: categoryIconForKey(cat.iconKey),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.nameHi.trim().isNotEmpty
                                      ? '${cat.nameEn} / ${cat.nameHi}'
                                      : cat.nameEn,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Order: ${cat.sortOrder} • ${cat.isActive ? 'Active' : 'Hidden'}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: cat.isActive,
                            activeThumbColor: AppColors.secondary,
                            onChanged: (v) => ref
                                .read(categoryRepositoryProvider)
                                .saveCategory(
                                  adminUid: adminUid,
                                  category: cat.copyWith(isActive: v),
                                  isNew: false,
                                ),
                          ),
                          IconButton(
                            tooltip: 'Edit Category',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _openCategoryDialog(
                              context,
                              ref,
                              adminUid: adminUid,
                              existing: cat,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete Category',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.red,
                            ),
                            onPressed: () => _confirmDeleteCategory(
                              context,
                              ref,
                              adminUid: adminUid,
                              category: cat,
                            ),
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

  Future<void> _loadDefaultCategories(
    BuildContext context,
    WidgetRef ref, {
    required String adminUid,
    required List<MarketCategory> existing,
  }) async {
    final existingIds = existing.map((c) => c.categoryId.toLowerCase()).toSet();
    final existingNames = existing.map((c) => c.nameEn.trim().toLowerCase()).toSet();
    var added = 0;
    for (final tpl in _defaultTemplates) {
      if (existingIds.contains(tpl.id.toLowerCase()) ||
          existingNames.contains(tpl.en.toLowerCase())) {
        continue;
      }
      await ref.read(categoryRepositoryProvider).saveCategory(
            adminUid: adminUid,
            category: MarketCategory(
              categoryId: tpl.id,
              nameEn: tpl.en,
              nameHi: tpl.hi,
              iconKey: tpl.icon,
              bgColorHex: tpl.bg,
              sortOrder: tpl.order,
              isActive: true,
            ),
            isNew: true,
          );
      added += 1;
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            added > 0
                ? 'Imported $added default categor${added == 1 ? "y" : "ies"}.'
                : 'Default categories are already present.',
          ),
        ),
      );
    }
  }

  Future<void> _openCategoryDialog(
    BuildContext context,
    WidgetRef ref, {
    required String adminUid,
    MarketCategory? existing,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameEnCtrl = TextEditingController(text: existing?.nameEn ?? '');
    final nameHiCtrl = TextEditingController(text: existing?.nameHi ?? '');
    final sortCtrl =
        TextEditingController(text: (existing?.sortOrder ?? 1).toString());
    final imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final strings = ref.read(appStringsProvider);
    var iconKey = existing?.iconKey ?? 'grocery';
    var bgColorHex = existing?.bgColorHex ?? '';
    var isActive = existing?.isActive ?? true;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Add Category' : 'Edit Category',
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          controller: nameEnCtrl,
                          decoration: const InputDecoration(
                            labelText: 'English Name *',
                          ),
                          validator: (v) =>
                              (v?.trim().isEmpty ?? true) ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: nameHiCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Hindi Name (हिन्दी नाम)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        BazaarImagePickerField(
                          slot: BazaarImageSlot.categoryLogo,
                          controller: imageCtrl,
                          strings: strings,
                          enabled: !saving,
                          onChanged: () => setDialogState(() {}),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _iconKeys.contains(iconKey)
                              ? iconKey
                              : 'category',
                          decoration: const InputDecoration(
                            labelText: 'Preset Fallback Icon',
                          ),
                          items: _iconKeys
                              .map(
                                (k) => DropdownMenuItem(
                                  value: k,
                                  child: Row(
                                    children: [
                                      Icon(categoryIconForKey(k), size: 18),
                                      const SizedBox(width: 8),
                                      Text(k),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setDialogState(() => iconKey = v);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _bgColorPresets.any((p) => p.hex == bgColorHex)
                              ? bgColorHex
                              : '',
                          decoration: const InputDecoration(
                            labelText: 'Tile Background Tint (Optional)',
                          ),
                          items: _bgColorPresets
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.hex,
                                  child: Text(p.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setDialogState(() => bgColorHex = v);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: sortCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Sort Order',
                          ),
                          validator: (v) {
                            final n = int.tryParse(v ?? '');
                            if (n == null || n < 0) return 'Enter 0 or higher';
                            return null;
                          },
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Active in Customer App'),
                          value: isActive,
                          onChanged: (v) => setDialogState(() => isActive = v),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.of(dialogContext).pop(),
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
                            final cat = MarketCategory(
                              categoryId: existing?.categoryId ?? '',
                              nameEn: nameEnCtrl.text.trim(),
                              nameHi: nameHiCtrl.text.trim(),
                              iconKey: iconKey,
                              imageUrl: imageCtrl.text.trim(),
                              bgColorHex: bgColorHex,
                              sortOrder: int.parse(sortCtrl.text.trim()),
                              isActive: isActive,
                            );
                            await ref
                                .read(categoryRepositoryProvider)
                                .saveCategory(
                                  adminUid: adminUid,
                                  category: cat,
                                  isNew: existing == null,
                                );
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          } finally {
                            if (dialogContext.mounted) {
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
    nameEnCtrl.dispose();
    nameHiCtrl.dispose();
    sortCtrl.dispose();
    imageCtrl.dispose();
  }

  Future<void> _confirmDeleteCategory(
    BuildContext context,
    WidgetRef ref, {
    required String adminUid,
    required MarketCategory category,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
          'Delete "${category.nameEn}"? Existing products using this categoryId will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(categoryRepositoryProvider).deleteCategory(
            adminUid: adminUid,
            category: category,
          );
    }
  }
}
