import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/youtube_utils.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';
import 'package:naurangia_bazaar/features/customer/widgets/community_discovery_widgets.dart';

/// Admin Control Panel module for managing:
/// 1. Daily Picks (`settings/daily_spotlight` -> Shop & Product of the Day)
/// 2. Stories & Updates (`bazaar_feed` -> Seller Stories & Local Updates)
/// 3. How to Use (YouTube) (`bazaar_feed` -> Video Tutorials with live ID preview)
class AdminSpotlightAndFeedTab extends StatelessWidget {
  const AdminSpotlightAndFeedTab({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bazaar Spotlight & Feed',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                Text(
                  'Manage Daily Picks, Seller Stories, Local Updates, and YouTube Guides.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                SizedBox(height: 8),
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelPadding: EdgeInsets.symmetric(horizontal: 14),
                  tabs: [
                    Tab(
                      icon: Icon(Icons.auto_awesome_rounded, size: 18),
                      text: 'Daily Picks',
                    ),
                    Tab(
                      icon: Icon(Icons.auto_stories_rounded, size: 18),
                      text: 'Stories & Updates',
                    ),
                    Tab(
                      icon: Icon(Icons.ondemand_video_rounded, size: 18),
                      text: 'Guides',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _DailyPicksSubTab(),
                _StoriesAndUpdatesSubTab(),
                _HowToUseVideosSubTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyPicksSubTab extends ConsumerStatefulWidget {
  const _DailyPicksSubTab();

  @override
  ConsumerState<_DailyPicksSubTab> createState() => _DailyPicksSubTabState();
}

class _DailyPicksSubTabState extends ConsumerState<_DailyPicksSubTab> {
  final _shopTaglineCtrl = TextEditingController();
  final _shopTaglineHiCtrl = TextEditingController();
  final _shopImageCtrl = TextEditingController();

  SpotlightShop _shopDraft = const SpotlightShop();
  SpotlightProduct _productDraft = const SpotlightProduct();
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    _shopTaglineCtrl.dispose();
    _shopTaglineHiCtrl.dispose();
    _shopImageCtrl.dispose();
    super.dispose();
  }

  void _syncFromLoaded(DailySpotlight? current) {
    if (_initialized || current == null) return;
    _initialized = true;
    _shopDraft = current.shopOfTheDay;
    _productDraft = current.productOfTheDay;
    _shopTaglineCtrl.text = _shopDraft.tagline;
    _shopTaglineHiCtrl.text = _shopDraft.taglineHi;
    _shopImageCtrl.text = _shopDraft.imageUrl;
  }

  Future<void> _pickApprovedShop(List<Shop> approvedShops) async {
    final searchCtrl = TextEditingController();
    final picked = await showDialog<Shop>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = approvedShops.where((s) {
            if (q.isEmpty) return true;
            return s.name.toLowerCase().contains(q) ||
                s.areaName.toLowerCase().contains(q) ||
                s.ownerName.toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            title: const Text('Select Shop of the Day'),
            content: SizedBox(
              width: 460,
              height: 420,
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Search approved shops by name or area...',
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No matching approved shops found.'),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final s = filtered[i];
                              return ListTile(
                                leading: BazaarImage(
                                  imageUrl: s.imageUrl,
                                  width: 44,
                                  height: 44,
                                  borderRadius: 10,
                                  fallbackIcon: Icons.storefront_rounded,
                                ),
                                title: Text(
                                  s.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  s.areaName.isNotEmpty ? s.areaName : s.areaId,
                                ),
                                onTap: () => Navigator.of(ctx).pop(s),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
    searchCtrl.dispose();

    if (picked == null || !mounted) return;
    setState(() {
      final areaLabel = picked.areaName.trim().isNotEmpty
          ? picked.areaName.trim()
          : picked.areaId.trim();
      _shopDraft = _shopDraft.copyWith(
        shopId: picked.shopId,
        shopName: picked.name,
        area: areaLabel,
        imageUrl: picked.imageUrl,
        isActive: true,
      );
      _shopImageCtrl.text = picked.imageUrl;
      if (_shopTaglineCtrl.text.trim().isEmpty) {
        _shopTaglineCtrl.text =
            'Featured trusted local shop in $areaLabel';
      }
      if (_shopTaglineHiCtrl.text.trim().isEmpty) {
        _shopTaglineHiCtrl.text = 'प्रतिदिन एक स्थानीय दुकान का परिचय';
      }
    });
  }

  Future<void> _pickApprovedProduct(
    List<Product> approvedProducts,
    Map<String, Shop> shopsById,
  ) async {
    final searchCtrl = TextEditingController();
    final picked = await showDialog<Product>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final filtered = approvedProducts.where((p) {
            if (q.isEmpty) return true;
            final shopName = shopsById[p.shopId]?.name ?? '';
            return p.name.toLowerCase().contains(q) ||
                p.brand.toLowerCase().contains(q) ||
                shopName.toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            title: const Text('Select Product of the Day'),
            content: SizedBox(
              width: 480,
              height: 430,
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Search approved products, brand, or shop...',
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text('No matching approved products found.'),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final p = filtered[i];
                              final shop = shopsById[p.shopId];
                              return ListTile(
                                leading: BazaarImage(
                                  imageUrl: p.imageUrl,
                                  width: 44,
                                  height: 44,
                                  borderRadius: 10,
                                  fallbackIcon: Icons.shopping_bag_outlined,
                                ),
                                title: Text(
                                  p.brand.isNotEmpty
                                      ? '${p.brand} ${p.name}'
                                      : p.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${shop?.name ?? p.shopId} • ${AppFormatters.formatPrice(p.price)}',
                                ),
                                onTap: () => Navigator.of(ctx).pop(p),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
    searchCtrl.dispose();

    if (picked == null || !mounted) return;
    final shop = shopsById[picked.shopId];
    final areaLabel = shop != null
        ? (shop.areaName.trim().isNotEmpty ? shop.areaName : shop.areaId)
        : '';
    setState(() {
      _productDraft = _productDraft.copyWith(
        productId: picked.productId,
        shopId: picked.shopId,
        shopName: shop?.name ?? '',
        productName: picked.brand.isNotEmpty
            ? '${picked.brand} ${picked.name}'
            : picked.name,
        price: picked.price,
        mrp: (picked.mrp ?? 0) > 0 ? picked.mrp! : picked.price,
        imageUrl: picked.imageUrl,
        area: areaLabel,
        isActive: true,
      );
    });
  }

  Future<void> _saveSpotlight(String adminUid) async {
    if (_shopDraft.isActive && _shopDraft.shopId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select a shop before activating Shop of the Day.',
          ),
        ),
      );
      return;
    }
    if (_productDraft.isActive && _productDraft.productId.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select a product before activating Product of the Day.',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final payload = DailySpotlight(
        shopOfTheDay: _shopDraft.copyWith(
          tagline: _shopTaglineCtrl.text.trim(),
          taglineHi: _shopTaglineHiCtrl.text.trim(),
          imageUrl: _shopImageCtrl.text.trim(),
          updatedAt: now,
        ),
        productOfTheDay: _productDraft.copyWith(updatedAt: now),
        updatedAt: now,
      );

      await ref.read(spotlightRepositoryProvider).saveDailySpotlight(
            adminUid: adminUid,
            spotlight: payload,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Daily Spotlight updated successfully.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.red,
            content: Text('Could not save spotlight: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final spotlightAsync = ref.watch(dailySpotlightProvider);
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final products =
        ref.watch(adminProductsProvider).value ?? const <Product>[];
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';

    _syncFromLoaded(spotlightAsync.value);

    final approvedShops = shops.where((s) => s.isApproved).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final shopsById = {for (final s in shops) s.shopId: s};
    final approvedProducts =
        products.where((p) => p.isPubliclyVisible).toList()
          ..sort((a, b) => a.name.compareTo(b.name));

    if (spotlightAsync.isLoading && !_initialized) {
      return const AppLoadingState(message: 'Loading Daily Spotlight...');
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.storefront_rounded,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Shop of the Day (आज की दुकान)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Switch(
                      value: _shopDraft.isActive,
                      onChanged: (v) => setState(
                        () => _shopDraft = _shopDraft.copyWith(isActive: v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (approvedShops.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: approvedShops
                            .any((s) => s.shopId == _shopDraft.shopId)
                        ? _shopDraft.shopId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Quick Select Approved Shop',
                    ),
                    items: approvedShops
                        .map(
                          (s) => DropdownMenuItem(
                            value: s.shopId,
                            child: Text(
                              '${s.name} (${s.areaName.isNotEmpty ? s.areaName : s.areaId})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (shopId) {
                      if (shopId == null) return;
                      final picked = approvedShops
                          .where((s) => s.shopId == shopId)
                          .firstOrNull;
                      if (picked == null) return;
                      final areaLabel = picked.areaName.trim().isNotEmpty
                          ? picked.areaName
                          : picked.areaId;
                      setState(() {
                        _shopDraft = _shopDraft.copyWith(
                          shopId: picked.shopId,
                          shopName: picked.name,
                          area: areaLabel,
                          imageUrl: picked.imageUrl,
                        );
                        _shopImageCtrl.text = picked.imageUrl;
                      });
                    },
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: approvedShops.isEmpty
                          ? null
                          : () => _pickApprovedShop(approvedShops),
                      icon: const Icon(Icons.search_rounded),
                      label: Text(
                        _shopDraft.shopName.isEmpty
                            ? 'Search Approved Shop'
                            : 'Selected: ${_shopDraft.shopName}',
                      ),
                    ),
                    if (_shopDraft.area.isNotEmpty)
                      Chip(label: Text(_shopDraft.area)),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _shopTaglineCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Short Intro / Tagline (English)',
                    hintText: 'Trusted kirana store in Naurangia',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _shopTaglineHiCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Short Intro / Tagline (Hindi)',
                    hintText: 'प्रतिदिन एक स्थानीय दुकान का परिचय',
                  ),
                ),
                const SizedBox(height: 12),
                BazaarImagePickerField(
                  slot: BazaarImageSlot.shopPoster,
                  controller: _shopImageCtrl,
                  strings: strings,
                  onChanged: () => setState(
                    () => _shopDraft = _shopDraft.copyWith(
                      imageUrl: _shopImageCtrl.text.trim(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_offer_rounded,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Product of the Day (आज का ख़ास सामान)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Switch(
                      value: _productDraft.isActive,
                      onChanged: (v) => setState(
                        () =>
                            _productDraft = _productDraft.copyWith(isActive: v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (approvedProducts.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: approvedProducts
                            .any((p) => p.productId == _productDraft.productId)
                        ? _productDraft.productId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Quick Select Approved Product',
                    ),
                    items: approvedProducts
                        .map(
                          (p) => DropdownMenuItem(
                            value: p.productId,
                            child: Text(
                              '${p.brand.isNotEmpty ? "${p.brand} " : ""}${p.name} (${AppFormatters.formatPrice(p.price)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (productId) {
                      if (productId == null) return;
                      final picked = approvedProducts
                          .where((p) => p.productId == productId)
                          .firstOrNull;
                      if (picked == null) return;
                      final shop = shopsById[picked.shopId];
                      final areaLabel = shop != null
                          ? (shop.areaName.trim().isNotEmpty
                              ? shop.areaName
                              : shop.areaId)
                          : '';
                      setState(() {
                        _productDraft = _productDraft.copyWith(
                          productId: picked.productId,
                          shopId: picked.shopId,
                          shopName: shop?.name ?? '',
                          productName: picked.brand.isNotEmpty
                              ? '${picked.brand} ${picked.name}'
                              : picked.name,
                          price: picked.price,
                          mrp: (picked.mrp ?? 0) > 0
                              ? picked.mrp!
                              : picked.price,
                          imageUrl: picked.imageUrl,
                          area: areaLabel,
                        );
                      });
                    },
                  ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: approvedProducts.isEmpty
                      ? null
                      : () =>
                          _pickApprovedProduct(approvedProducts, shopsById),
                  icon: const Icon(Icons.search_rounded),
                  label: Text(
                    _productDraft.productName.isEmpty
                        ? 'Search Approved Product'
                        : 'Selected: ${_productDraft.productName}',
                  ),
                ),
                if (_productDraft.productId.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        BazaarImage(
                          imageUrl: _productDraft.imageUrl,
                          width: 54,
                          height: 54,
                          borderRadius: 10,
                          fallbackIcon: Icons.shopping_bag_outlined,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _productDraft.productName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                '${_productDraft.shopName} • ${_productDraft.area}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              Text(
                                'Selling: ${AppFormatters.formatPrice(_productDraft.price)} | MRP: ${AppFormatters.formatPrice(_productDraft.effectiveMrp)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: _saving ? null : () => _saveSpotlight(adminUid),
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_rounded),
            label: Text(_saving ? 'Saving...' : 'Save Daily Picks'),
          ),
        ),
      ],
    );
  }
}

class _StoriesAndUpdatesSubTab extends ConsumerStatefulWidget {
  const _StoriesAndUpdatesSubTab();

  @override
  ConsumerState<_StoriesAndUpdatesSubTab> createState() =>
      _StoriesAndUpdatesSubTabState();
}

class _StoriesAndUpdatesSubTabState
    extends ConsumerState<_StoriesAndUpdatesSubTab> {
  BazaarFeedType? _typeFilter;

  Future<void> _openEditor({
    required String adminUid,
    BazaarFeedItem? existing,
  }) async {
    final strings = ref.read(appStringsProvider);
    final shops = ref.read(adminShopsProvider).value ?? const <Shop>[];
    final areas = ref.read(adminAreasProvider).value ??
        (ref.read(activeAreasProvider).value ?? const <MarketArea>[]);
    final approvedShops = shops.where((s) => s.isApproved).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    var type = existing?.type == BazaarFeedType.localUpdate
        ? BazaarFeedType.localUpdate
        : BazaarFeedType.sellerStory;
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final titleHiCtrl = TextEditingController(text: existing?.titleHi ?? '');
    final summaryCtrl = TextEditingController(text: existing?.summary ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final imageCtrl = TextEditingController(text: existing?.imageUrl ?? '');
    final youtubeCtrl = TextEditingController(text: existing?.youtubeUrl ?? '');
    final priorityCtrl = TextEditingController(
      text: (existing?.priority ?? 0).toString(),
    );

    var selectedArea = (existing?.area.trim().isNotEmpty ?? false)
        ? existing!.area
        : 'all';
    var selectedShopId = existing?.linkedShopId ?? '';
    var isPublished = existing?.isPublished ?? true;
    var saving = false;

    final areaItems = <DropdownMenuItem<String>>[
      const DropdownMenuItem(value: 'all', child: Text('All Areas')),
      ...areas.map(
        (a) => DropdownMenuItem(
          value: a.areaId,
          child: Text(a.nameEn),
        ),
      ),
    ];
    if (selectedArea != 'all' && !areas.any((a) => a.areaId == selectedArea)) {
      areaItems.add(
        DropdownMenuItem(value: selectedArea, child: Text(selectedArea)),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null
                ? 'New Story or Local Update'
                : 'Edit Story / Update',
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<BazaarFeedType>(
                    segments: const [
                      ButtonSegment(
                        value: BazaarFeedType.sellerStory,
                        label: Text('Seller Story'),
                        icon: Icon(Icons.auto_stories_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: BazaarFeedType.localUpdate,
                        label: Text('Local Update'),
                        icon: Icon(Icons.campaign_rounded, size: 17),
                      ),
                    ],
                    selected: {type},
                    onSelectionChanged: (next) =>
                        setDialogState(() => type = next.first),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Title (English) *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleHiCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Title (Hindi)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: summaryCtrl,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'Short Summary'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contentCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Full Story / Update Details',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedArea,
                    decoration: const InputDecoration(labelText: 'Area'),
                    items: areaItems,
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedArea = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: approvedShops
                            .any((s) => s.shopId == selectedShopId)
                        ? selectedShopId
                        : '',
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Linked Shop (Optional)',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('None (No shop link)'),
                      ),
                      ...approvedShops.map(
                        (s) => DropdownMenuItem(
                          value: s.shopId,
                          child: Text(
                            s.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) =>
                        setDialogState(() => selectedShopId = v ?? ''),
                  ),
                  const SizedBox(height: 12),
                  BazaarImagePickerField(
                    slot: BazaarImageSlot.shopPoster,
                    controller: imageCtrl,
                    strings: strings,
                    onChanged: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: youtubeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Optional YouTube URL',
                      hintText: 'https://youtu.be/...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priorityCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Priority (higher appears earlier)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Published to Customers'),
                    value: isPublished,
                    onChanged: (v) => setDialogState(() => isPublished = v),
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
                        final id = existing?.feedId ??
                            'feed-${DateTime.now().millisecondsSinceEpoch}';
                        final item = BazaarFeedItem(
                          feedId: id,
                          type: type,
                          title: titleCtrl.text.trim(),
                          titleHi: titleHiCtrl.text.trim(),
                          summary: summaryCtrl.text.trim(),
                          content: contentCtrl.text.trim(),
                          imageUrl: imageCtrl.text.trim(),
                          youtubeUrl: youtubeCtrl.text.trim(),
                          linkedShopId: selectedShopId,
                          area: selectedArea,
                          isPublished: isPublished,
                          priority: int.tryParse(priorityCtrl.text.trim()) ?? 0,
                          createdAt: existing?.createdAt ?? DateTime.now(),
                          updatedAt: DateTime.now(),
                        );
                        await ref.read(bazaarFeedRepositoryProvider).saveFeedItem(
                              adminUid: adminUid,
                              item: item,
                              isNew: existing == null,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.red,
                              content: Text('Failed to save item: $e'),
                            ),
                          );
                        }
                      } finally {
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Item'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    titleHiCtrl.dispose();
    summaryCtrl.dispose();
    contentCtrl.dispose();
    imageCtrl.dispose();
    youtubeCtrl.dispose();
    priorityCtrl.dispose();
  }

  Future<void> _confirmDelete(String adminUid, BazaarFeedItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Feed Item?'),
        content: Text('Remove "${item.title}" permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref
          .read(bazaarFeedRepositoryProvider)
          .deleteFeedItem(adminUid: adminUid, item: item);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.red,
            content: Text('Delete failed: $e'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final feedAsync = ref.watch(adminAllFeedItemsProvider);
    final shops = ref.watch(adminShopsProvider).value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _typeFilter == null,
                    onSelected: (_) => setState(() => _typeFilter = null),
                  ),
                  ChoiceChip(
                    label: const Text('Seller Stories'),
                    selected: _typeFilter == BazaarFeedType.sellerStory,
                    onSelected: (_) => setState(
                      () => _typeFilter = BazaarFeedType.sellerStory,
                    ),
                  ),
                  ChoiceChip(
                    label: const Text('Local Updates'),
                    selected: _typeFilter == BazaarFeedType.localUpdate,
                    onSelected: (_) => setState(
                      () => _typeFilter = BazaarFeedType.localUpdate,
                    ),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: () => _openEditor(adminUid: adminUid),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Story / Update'),
              ),
            ],
          ),
        ),
        Expanded(
          child: feedAsync.when(
            loading: () => const AppLoadingState(message: 'Loading feed...'),
            error: (e, _) => AppEmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Could not load stories & updates',
              subtitle: '$e',
            ),
            data: (all) {
              final items = all.where((item) {
                if (item.type == BazaarFeedType.howToUse) return false;
                if (_typeFilter != null) return item.type == _typeFilter;
                return true;
              }).toList();

              if (items.isEmpty) {
                return AppEmptyState(
                  icon: Icons.auto_stories_outlined,
                  title: 'No Seller Stories or Local Updates yet',
                  action: FilledButton.icon(
                    onPressed: () => _openEditor(adminUid: adminUid),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Create First Item'),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final item = items[i];
                  final shop = shopsById[item.linkedShopId];
                  final isStory = item.type == BazaarFeedType.sellerStory;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BazaarImage(
                            imageUrl: item.effectiveThumbnailUrl,
                            width: 96,
                            height: 40,
                            borderRadius: 10,
                            fit: BoxFit.cover,
                            fallbackIcon: isStory
                                ? Icons.auto_stories_rounded
                                : Icons.campaign_rounded,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        isStory
                                            ? 'Seller Story'
                                            : 'Local Update',
                                      ),
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(item.area),
                                    ),
                                    if (shop != null)
                                      Chip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(shop.name),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                if (item.summary.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    item.summary,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                value: item.isPublished,
                                onChanged: (v) async {
                                  await ref
                                      .read(bazaarFeedRepositoryProvider)
                                      .saveFeedItem(
                                        adminUid: adminUid,
                                        item: item.copyWith(
                                          isPublished: v,
                                        ),
                                        isNew: false,
                                      );
                                },
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _openEditor(
                                      adminUid: adminUid,
                                      existing: item,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.red,
                                    ),
                                    onPressed: () =>
                                        _confirmDelete(adminUid, item),
                                  ),
                                ],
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
}

class _HowToUseVideosSubTab extends ConsumerWidget {
  const _HowToUseVideosSubTab();

  Future<void> _openVideoDialog(
    BuildContext context,
    WidgetRef ref, {
    required String adminUid,
    BazaarFeedItem? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final titleHiCtrl = TextEditingController(text: existing?.titleHi ?? '');
    final summaryCtrl = TextEditingController(text: existing?.summary ?? '');
    final youtubeCtrl = TextEditingController(text: existing?.youtubeUrl ?? '');
    final priorityCtrl = TextEditingController(
      text: (existing?.priority ?? 10).toString(),
    );
    var isPublished = existing?.isPublished ?? true;
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null
                ? 'Add How to Use Video Guide'
                : 'Edit Video Guide',
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: youtubeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'YouTube URL *',
                      hintText: 'https://youtu.be/... or watch?v=...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: youtubeCtrl,
                    builder: (context, value, _) {
                      final videoId = YoutubeUtils.extractVideoId(value.text);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            videoId != null
                                ? 'Extracted Video ID: $videoId'
                                : 'Paste a YouTube link for preview',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: videoId != null
                                  ? AppColors.secondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 140),
                              child: AspectRatio(
                                aspectRatio: 16 / 9,
                                child: YoutubeThumbnailPreview(
                                  youtubeUrl: value.text,
                                  width: double.infinity,
                                  height: double.infinity,
                                  borderRadius: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Video Title (English) *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleHiCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Video Title (Hindi)',
                      hintText: 'ऐप में दुकान और प्रोडक्ट कैसे खोजें',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: summaryCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Short Summary',
                      hintText: 'Short Summary',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priorityCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Priority Order',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Published to Customers'),
                    value: isPublished,
                    onChanged: (v) => setDialogState(() => isPublished = v),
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
                      if (titleCtrl.text.trim().isEmpty ||
                          YoutubeUtils.extractVideoId(youtubeCtrl.text) == null) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please enter a title and valid YouTube video URL.',
                            ),
                          ),
                        );
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        final id = existing?.feedId ??
                            'guide-${DateTime.now().millisecondsSinceEpoch}';
                        final item = BazaarFeedItem(
                          feedId: id,
                          type: BazaarFeedType.howToUse,
                          title: titleCtrl.text.trim(),
                          titleHi: titleHiCtrl.text.trim(),
                          summary: summaryCtrl.text.trim(),
                          youtubeUrl: youtubeCtrl.text.trim(),
                          area: 'all',
                          isPublished: isPublished,
                          priority: int.tryParse(priorityCtrl.text.trim()) ?? 0,
                          createdAt: existing?.createdAt ?? DateTime.now(),
                          updatedAt: DateTime.now(),
                        );
                        await ref.read(bazaarFeedRepositoryProvider).saveFeedItem(
                              adminUid: adminUid,
                              item: item,
                              isNew: existing == null,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.red,
                              content: Text('Failed to save video guide: $e'),
                            ),
                          );
                        }
                      } finally {
                        if (ctx.mounted) setDialogState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Guide'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    titleHiCtrl.dispose();
    summaryCtrl.dispose();
    youtubeCtrl.dispose();
    priorityCtrl.dispose();
  }

  Future<void> _adjustPriority(
    WidgetRef ref,
    String adminUid,
    BazaarFeedItem item,
    int delta,
  ) async {
    await ref.read(bazaarFeedRepositoryProvider).saveFeedItem(
          adminUid: adminUid,
          item: item.copyWith(
            priority: item.priority + delta,
          ),
          isNew: false,
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';
    final feedAsync = ref.watch(adminAllFeedItemsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'YouTube App Tutorials (ऐप कैसे चलाएं)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.icon(
                onPressed: () =>
                    _openVideoDialog(context, ref, adminUid: adminUid),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Video Guide'),
              ),
            ],
          ),
        ),
        Expanded(
          child: feedAsync.when(
            loading: () => const AppLoadingState(message: 'Loading videos...'),
            error: (e, _) => AppEmptyState(
              icon: Icons.error_outline_rounded,
              title: 'Could not load video guides',
              subtitle: '$e',
            ),
            data: (all) {
              final videos = all
                  .where((item) => item.type == BazaarFeedType.howToUse)
                  .toList()
                ..sort((a, b) => b.priority.compareTo(a.priority));

              if (videos.isEmpty) {
                return AppEmptyState(
                  icon: Icons.ondemand_video_rounded,
                  title: 'No How to Use videos added yet',
                  action: FilledButton.icon(
                    onPressed: () =>
                        _openVideoDialog(context, ref, adminUid: adminUid),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add YouTube Guide'),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                itemCount: videos.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final video = videos[i];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          YoutubeThumbnailPreview(
                            youtubeUrl: video.youtubeUrl,
                            fallbackImageUrl: video.imageUrl,
                            width: 112,
                            height: 68,
                            borderRadius: 10,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text('Priority ${video.priority}'),
                                    ),
                                    Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        video.isPublished
                                            ? 'Published'
                                            : 'Hidden',
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  video.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                if (video.titleHi.isNotEmpty)
                                  Text(
                                    video.titleHi,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.primary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Increase Priority',
                                    icon: const Icon(Icons.arrow_upward_rounded),
                                    onPressed: () => _adjustPriority(
                                      ref,
                                      adminUid,
                                      video,
                                      1,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Decrease Priority',
                                    icon:
                                        const Icon(Icons.arrow_downward_rounded),
                                    onPressed: () => _adjustPriority(
                                      ref,
                                      adminUid,
                                      video,
                                      -1,
                                    ),
                                  ),
                                  Switch(
                                    value: video.isPublished,
                                    onChanged: (v) async {
                                      await ref
                                          .read(bazaarFeedRepositoryProvider)
                                          .saveFeedItem(
                                            adminUid: adminUid,
                                            item: video.copyWith(
                                              isPublished: v,
                                            ),
                                            isNew: false,
                                          );
                                    },
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _openVideoDialog(
                                      context,
                                      ref,
                                      adminUid: adminUid,
                                      existing: video,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.red,
                                    ),
                                    onPressed: () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (dCtx) => AlertDialog(
                                          title: const Text(
                                            'Delete Video Guide?',
                                          ),
                                          content: Text(
                                            'Delete "${video.title}"?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(dCtx).pop(false),
                                              child: const Text('Cancel'),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: AppColors.red,
                                              ),
                                              onPressed: () =>
                                                  Navigator.of(dCtx).pop(true),
                                              child: const Text('Delete'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok == true) {
                                        await ref
                                            .read(bazaarFeedRepositoryProvider)
                                            .deleteFeedItem(
                                              adminUid: adminUid,
                                              item: video,
                                            );
                                      }
                                    },
                                  ),
                                ],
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
}
