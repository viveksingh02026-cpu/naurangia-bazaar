import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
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
    'clothing',
    'stationery',
    'agriculture',
    'category',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(adminCategoriesProvider);
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Bilingual Categories',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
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
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(
                          categoryIconForKey(cat.iconKey),
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        '${cat.nameEn} / ${cat.nameHi}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Order: ${cat.sortOrder} • ${cat.isActive ? 'Active' : 'Hidden'}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _openCategoryDialog(
                          context,
                          ref,
                          adminUid: adminUid,
                          existing: cat,
                        ),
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
    var iconKey = existing?.iconKey ?? 'grocery';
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
                width: 420,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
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
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _iconKeys.contains(iconKey)
                              ? iconKey
                              : 'category',
                          decoration: const InputDecoration(labelText: 'Icon'),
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
