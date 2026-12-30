import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminBannersTab extends ConsumerStatefulWidget {
  const AdminBannersTab({super.key});

  @override
  ConsumerState<AdminBannersTab> createState() => _AdminBannersTabState();
}

class _AdminBannersTabState extends ConsumerState<AdminBannersTab> {
  BannerPlacement? _placementFilter;

  Future<void> _openBannerDialog(
    BuildContext context,
    WidgetRef ref,
    String adminUid, {
    AdBanner? existing,
  }) async {
    final strings = ref.read(appStringsProvider);
    final categories =
        ref.read(adminCategoriesProvider).value ?? const <MarketCategory>[];
    final shops = ref.read(adminShopsProvider).value ?? const <Shop>[];

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final titleHiCtrl = TextEditingController(text: existing?.titleHi ?? '');
    final subCtrl = TextEditingController(text: existing?.subtitle ?? '');
    final subHiCtrl = TextEditingController(text: existing?.subtitleHi ?? '');
    final badgeCtrl = TextEditingController(text: existing?.badgeText ?? '');
    final imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final targetIdCtrl = TextEditingController(text: existing?.targetId ?? '');
    final sortCtrl =
        TextEditingController(text: (existing?.sortOrder ?? 1).toString());

    var placement = existing?.placement ??
        _placementFilter ??
        BannerPlacement.homeHero;
    var targetType = existing?.targetType ?? BannerTargetType.none;
    final actor = ref.read(currentUserProfileProvider).value;
    final availableAreas =
        ref.read(adminAreasProvider).value ?? const <MarketArea>[];
    var areaId = (existing?.areaId ?? '').trim();
    if (actor != null && actor.isAreaManager && areaId.isEmpty) {
      areaId = actor.assignedAreas.isNotEmpty
          ? actor.assignedAreas.first
          : (availableAreas.isNotEmpty ? availableAreas.first.areaId : '');
    }
    var isActive = existing?.isActive ?? true;
    var startDate = existing?.startDate;
    var endDate = existing?.endDate;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Text(existing == null ? 'Upload Offer Banner' : 'Edit Banner'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<BannerPlacement>(
                      initialValue: placement,
                      decoration: const InputDecoration(
                        labelText: 'Banner Placement *',
                      ),
                      items: BannerPlacement.values
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(p.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => placement = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(labelText: 'Banner Title *'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: titleHiCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Hindi Title (Optional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: subCtrl,
                      decoration: const InputDecoration(labelText: 'Subtitle'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: badgeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Highlight Badge (e.g. FESTIVE OFFER)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    BazaarImagePickerField(
                      slot: BazaarImageSlot.adBanner,
                      controller: imageCtrl,
                      strings: strings,
                      enabled: !saving,
                      onChanged: () => setDialogState(() {}),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<BannerTargetType>(
                      initialValue: targetType,
                      decoration: const InputDecoration(
                        labelText: 'Click Destination Type',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: BannerTargetType.none,
                          child: Text('All Shops'),
                        ),
                        DropdownMenuItem(
                          value: BannerTargetType.category,
                          child: Text('Open Specific Category'),
                        ),
                        DropdownMenuItem(
                          value: BannerTargetType.shop,
                          child: Text('Open Specific Shop'),
                        ),
                        DropdownMenuItem(
                          value: BannerTargetType.search,
                          child: Text('Search Keyword'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() {
                            targetType = v;
                            targetIdCtrl.clear();
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    if (targetType == BannerTargetType.category &&
                        categories.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue: categories.any(
                                (c) => c.categoryId == targetIdCtrl.text)
                            ? targetIdCtrl.text
                            : categories.first.categoryId,
                        decoration: const InputDecoration(labelText: 'Select Category'),
                        items: categories
                            .map(
                              (c) => DropdownMenuItem(
                                value: c.categoryId,
                                child: Text(c.nameEn),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) targetIdCtrl.text = v;
                        },
                      )
                    else if (targetType == BannerTargetType.shop &&
                        shops.isNotEmpty)
                      DropdownButtonFormField<String>(
                        initialValue:
                            shops.any((s) => s.shopId == targetIdCtrl.text)
                                ? targetIdCtrl.text
                                : shops.first.shopId,
                        decoration: const InputDecoration(labelText: 'Select Shop'),
                        items: shops
                            .map(
                              (s) => DropdownMenuItem(
                                value: s.shopId,
                                child: Text(s.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) targetIdCtrl.text = v;
                        },
                      )
                    else if (targetType == BannerTargetType.search)
                      TextField(
                        controller: targetIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Search Query Keyword',
                        ),
                      ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: sortCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Display Order (0, 1, 2...)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: startDate ?? DateTime.now(),
                                firstDate: DateTime(2024),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setDialogState(() => startDate = picked);
                              }
                            },
                            icon: const Icon(Icons.date_range_rounded, size: 16),
                            label: Text(
                              startDate == null
                                  ? 'Start Date'
                                  : DateFormat('dd MMM yy').format(startDate!),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: endDate ??
                                    DateTime.now().add(const Duration(days: 30)),
                                firstDate: DateTime(2024),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) {
                                setDialogState(() => endDate = picked);
                              }
                            },
                            icon: const Icon(Icons.event_rounded, size: 16),
                            label: Text(
                              endDate == null
                                  ? 'End Date'
                                  : DateFormat('dd MMM yy').format(endDate!),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      title: const Text('Banner Active'),
                      value: isActive,
                      onChanged: (v) => setDialogState(() => isActive = v),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: areaId,
                      decoration: const InputDecoration(
                        labelText: 'Banner Area Scope',
                      ),
                      items: [
                        if (actor == null || !actor.isAreaManager)
                          const DropdownMenuItem<String>(
                            value: '',
                            child: Text('All Areas (Global)'),
                          ),
                        for (final a in availableAreas)
                          DropdownMenuItem<String>(
                            value: a.areaId,
                            child: Text('${a.nameEn} (${a.areaId})'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => areaId = v);
                      },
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
                        if (titleCtrl.text.trim().isEmpty) return;
                        setDialogState(() => saving = true);
                        try {
                          await ref.read(bannerRepositoryProvider).saveBanner(
                                adminUid: adminUid,
                                isNew: existing == null,
                                banner: AdBanner(
                                  bannerId: existing?.bannerId ?? '',
                                  title: titleCtrl.text.trim(),
                                  titleHi: titleHiCtrl.text.trim(),
                                  subtitle: subCtrl.text.trim(),
                                  subtitleHi: subHiCtrl.text.trim(),
                                  badgeText: badgeCtrl.text.trim(),
                                  imageUrl: imageCtrl.text.trim(),
                                  placement: placement,
                                  targetType: targetType,
                                  targetId: targetIdCtrl.text.trim(),
                                  areaId: areaId,
                                  sortOrder:
                                      int.tryParse(sortCtrl.text.trim()) ?? 0,
                                  isActive: isActive,
                                  startDate: startDate,
                                  endDate: endDate,
                                ),
                              );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        } finally {
                          if (ctx.mounted) setDialogState(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save Banner'),
              ),
            ],
          );
        },
      ),
    );
    titleCtrl.dispose();
    titleHiCtrl.dispose();
    subCtrl.dispose();
    subHiCtrl.dispose();
    badgeCtrl.dispose();
    imageCtrl.dispose();
    targetIdCtrl.dispose();
    sortCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final bannersAsync = ref.watch(adminBannersProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Offers & Promotional Banners',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openBannerDialog(context, ref, adminUid),
                    icon: const Icon(Icons.add_photo_alternate_rounded),
                    label: const Text('Upload Banner'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All Placements'),
                        selected: _placementFilter == null,
                        onSelected: (_) =>
                            setState(() => _placementFilter = null),
                      ),
                    ),
                    for (final p in BannerPlacement.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(p.label),
                          selected: _placementFilter == p,
                          onSelected: (_) =>
                              setState(() => _placementFilter = p),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: bannersAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: '$e'),
            data: (allBanners) {
              final banners = _placementFilter == null
                  ? allBanners
                  : allBanners
                      .where((b) => b.placement == _placementFilter)
                      .toList();
              if (banners.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.view_carousel_outlined,
                  title: 'No advertisement banners uploaded yet',
                  subtitle:
                      'Upload banners for Home Hero Slider, Home Mid-Page Promo, or How to Use App.',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: banners.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final b = banners[idx];
                  final subtitleText =
                      '${b.placement.label} • Target: ${b.targetType.value}${b.targetId.isNotEmpty ? " (${b.targetId})" : ""}${b.endDate != null ? " • Ends ${DateFormat('dd MMM').format(b.endDate!)}" : ""} • ${b.isActive ? 'Live' : 'Hidden'}';
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isNarrow = constraints.maxWidth < 520;
                          final actionsRow = Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                value: b.isActive,
                                activeThumbColor: AppColors.secondary,
                                onChanged: (v) => ref
                                    .read(bannerRepositoryProvider)
                                    .saveBanner(
                                      adminUid: adminUid,
                                      banner: b.copyWith(isActive: v),
                                      isNew: false,
                                    ),
                              ),
                              IconButton(
                                tooltip: 'Edit Banner',
                                onPressed: () => _openBannerDialog(
                                  context,
                                  ref,
                                  adminUid,
                                  existing: b,
                                ),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Delete Banner',
                                onPressed: () => ref
                                    .read(bannerRepositoryProvider)
                                    .deleteBanner(adminUid: adminUid, banner: b),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.red,
                                ),
                              ),
                            ],
                          );

                          if (isNarrow) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AspectRatio(
                                  aspectRatio: 2.85,
                                  child: BazaarImage(
                                    imageUrl: b.imageUrl,
                                    borderRadius: 10,
                                    fit: BoxFit.cover,
                                    fallbackIcon: Icons.local_offer_rounded,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '${b.title} (Order #${b.sortOrder})',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  subtitleText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [actionsRow],
                                ),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              BazaarImage(
                                imageUrl: b.imageUrl,
                                width: 114,
                                height: 40,
                                borderRadius: 8,
                                fit: BoxFit.cover,
                                fallbackIcon: Icons.local_offer_rounded,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${b.title} (Order #${b.sortOrder})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subtitleText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              actionsRow,
                            ],
                          );
                        },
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
