import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminAreasTab extends ConsumerWidget {
  const AdminAreasTab({super.key});

  Future<void> _openAreaDialog(
    BuildContext context,
    WidgetRef ref,
    String adminUid, {
    MarketArea? existing,
  }) async {
    final nameEnCtrl = TextEditingController(text: existing?.nameEn ?? '');
    final nameHiCtrl = TextEditingController(text: existing?.nameHi ?? '');
    final pinCtrl = TextEditingController(text: existing?.pinCode ?? '');
    final etaCtrl = TextEditingController(
      text: (existing?.deliveryMinutes ?? 45).toString(),
    );
    final sortCtrl = TextEditingController(
      text: (existing?.sortOrder ?? 1).toString(),
    );
    var isActive = existing?.isActive ?? true;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add Local Area' : 'Edit Area'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameEnCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Area / Village Name (English) *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameHiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Area Name (Hindi)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pinCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'PIN Code'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: etaCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Estimated Delivery Minutes (e.g. 45)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: sortCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sort Order'),
                  ),
                  SwitchListTile(
                    title: const Text('Area Active'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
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
                      if (nameEnCtrl.text.trim().isEmpty) return;
                      setDialogState(() => saving = true);
                      try {
                        final id = existing?.areaId ??
                            nameEnCtrl.text
                                .trim()
                                .toLowerCase()
                                .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
                        await ref.read(areaRepositoryProvider).saveArea(
                              adminUid: adminUid,
                              isNew: existing == null,
                              area: MarketArea(
                                areaId: id,
                                nameEn: nameEnCtrl.text.trim(),
                                nameHi: nameHiCtrl.text.trim(),
                                pinCode: pinCtrl.text.trim(),
                                deliveryMinutes:
                                    int.tryParse(etaCtrl.text.trim()) ?? 45,
                                sortOrder:
                                    int.tryParse(sortCtrl.text.trim()) ?? 0,
                                isActive: isActive,
                              ),
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } finally {
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Area'),
            ),
          ],
        ),
      ),
    );
    nameEnCtrl.dispose();
    nameHiCtrl.dispose();
    pinCtrl.dispose();
    etaCtrl.dispose();
    sortCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final areasAsync = ref.watch(adminAreasProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Local Area Management (Naurangia & Nearby)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => ref
                        .read(areaRepositoryProvider)
                        .seedDefaultAreasIfEmpty(adminUid),
                    icon: const Icon(Icons.playlist_add_check_rounded),
                    label: const Text('Seed Initial 5 Areas'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _openAreaDialog(context, ref, adminUid),
                    icon: const Icon(Icons.add_location_alt_rounded),
                    label: const Text('Add Area'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: areasAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: '$e'),
            data: (areas) {
              if (areas.isEmpty) {
                return AppEmptyState(
                  icon: Icons.location_city_outlined,
                  title: 'No persisted areas in Firestore yet',
                  subtitle:
                      'Click "Seed Initial 5 Areas" for Naurangia, Baluar, Panihawa, Goite, and Kushinagar.',
                  action: FilledButton.icon(
                    onPressed: () => ref
                        .read(areaRepositoryProvider)
                        .seedDefaultAreasIfEmpty(adminUid),
                    icon: const Icon(Icons.playlist_add_check_rounded),
                    label: const Text('Seed Initial 5 Areas'),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: areas.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final a = areas[idx];
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(
                          Icons.location_on_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        '${a.nameEn} (${a.nameHi})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Delivery ETA: ${a.deliveryMinutes} mins${a.pinCode.isNotEmpty ? " • PIN: ${a.pinCode}" : ""}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: a.isActive,
                            activeThumbColor: AppColors.secondary,
                            onChanged: (v) => ref
                                .read(areaRepositoryProvider)
                                .saveArea(
                                  adminUid: adminUid,
                                  area: a.copyWith(isActive: v),
                                  isNew: false,
                                ),
                          ),
                          IconButton(
                            onPressed: () => _openAreaDialog(
                              context,
                              ref,
                              adminUid,
                              existing: a,
                            ),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            onPressed: () => ref
                                .read(areaRepositoryProvider)
                                .deleteArea(adminUid: adminUid, area: a),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.red,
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
}
