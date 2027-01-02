import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/config/app_variant.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/ai_listing_repository.dart';
import 'package:naurangia_bazaar/core/repositories/cdn_catalog_repository.dart';
import 'package:naurangia_bazaar/core/repositories/commerce_repositories.dart';
import 'package:naurangia_bazaar/core/repositories/firestore_repositories.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/repositories/ui_controls_repository.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final enableOrdersProvider = Provider<bool>((ref) => AppConfig.enableOrders);

final useCdnCatalogProvider = Provider<bool>((ref) => AppConfig.useCdnCatalog);

final cdnBaseUrlProvider = Provider<String>((ref) => AppConfig.cdnBaseUrl);

final cdnCatalogRepositoryProvider = Provider<CdnCatalogRepository>(
  (ref) => CdnCatalogRepository(baseUrl: ref.watch(cdnBaseUrlProvider)),
);

final aiListingRepositoryProvider = Provider<AiListingRepository>(
  (ref) => Firebase.apps.isEmpty
      ? NoopAiListingRepository()
      : FirebaseAiListingRepository(),
);

final bazaarImageServiceProvider = Provider<BazaarImageService>(
  (ref) => BazaarImageService(),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(),
);

final shopRepositoryProvider = Provider<ShopRepository>(
  (ref) => FirestoreShopRepository(),
);

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => FirestoreCategoryRepository(),
);

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => FirestoreProductRepository(),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => FirestoreSettingsRepository(),
);

final uiControlsRepositoryProvider = Provider<UiControlsRepository>(
  (ref) => FirestoreUiControlsRepository(
    useCdnCatalog: ref.watch(useCdnCatalogProvider),
    cdnBaseUrl: ref.watch(cdnBaseUrlProvider),
  ),
);

final auditLogRepositoryProvider = Provider<AuditLogRepository>(
  (ref) => FirestoreAuditLogRepository(),
);

final basketRepositoryProvider = Provider<BasketRepository>(
  (ref) => FirestoreBasketRepository(),
);

final areaRepositoryProvider = Provider<AreaRepository>(
  (ref) => FirestoreAreaRepository(),
);

final bannerRepositoryProvider = Provider<BannerRepository>(
  (ref) => FirestoreBannerRepository(),
);

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => FirestoreOrderRepository(),
);

final reviewRepositoryProvider = Provider<ReviewRepository>(
  (ref) => FirestoreReviewRepository(),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => FirestoreNotificationRepository(),
);

final supportTicketRepositoryProvider = Provider<SupportTicketRepository>(
  (ref) => FirestoreSupportTicketRepository(),
);

final firebaseAuthStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final currentUserProfileProvider = StreamProvider<AppUser?>((ref) {
  final authUser = ref.watch(firebaseAuthStateProvider).value;
  if (authUser == null) {
    return Stream<AppUser?>.value(null);
  }
  return ref.watch(authRepositoryProvider).watchUserProfile(authUser.uid);
});

class SelectedAreaNotifier extends Notifier<String> {
  static const String _prefsKey = 'nb_selected_area_id_v1';
  bool _restoreStarted = false;
  String? _savedArea;

  @override
  String build() {
    final profile = ref.watch(currentUserProfileProvider).value;
    if (profile != null && profile.areaId.isNotEmpty) {
      return profile.areaId;
    }
    final useCdn = ref.watch(useCdnCatalogProvider);
    if (!useCdn) {
      return 'all';
    }
    if (!_restoreStarted) {
      _restoreStarted = true;
      Future<void>.microtask(_restoreSavedArea);
    }
    return _savedArea ?? '';
  }

  Future<void> _restoreSavedArea() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey)?.trim() ?? '';
      if (saved.isNotEmpty && saved != 'all') {
        _savedArea = saved;
        if (state.isEmpty) {
          state = saved;
        }
      }
    } catch (_) {
      // Ignore preference read errors and let customer pick an area.
    }
  }

  Future<void> _persistArea(String areaId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, areaId);
    } catch (_) {
      // Ignore preference write errors.
    }
  }

  void select(String areaId) {
    final clean = areaId.trim();
    if (clean.isNotEmpty && clean != 'all') {
      _savedArea = clean;
      unawaited(_persistArea(clean));
    }
    state = clean;
  }
}

final selectedAreaIdProvider = NotifierProvider<SelectedAreaNotifier, String>(
  SelectedAreaNotifier.new,
);

final userBasketProvider = StreamProvider<List<BasketItem>>((ref) {
  if (!ref.watch(enableOrdersProvider)) {
    return Stream<List<BasketItem>>.value(const <BasketItem>[]);
  }
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null || !profile.isActive) {
    return Stream<List<BasketItem>>.value(const <BasketItem>[]);
  }
  return ref.watch(basketRepositoryProvider).watchBasket(profile.uid);
});

final basketByProductIdProvider = Provider<Map<String, BasketItem>>((ref) {
  if (!ref.watch(enableOrdersProvider)) {
    return const <String, BasketItem>{};
  }
  final items = ref.watch(userBasketProvider).value ?? const <BasketItem>[];
  return <String, BasketItem>{for (final item in items) item.productId: item};
});

final basketItemCountProvider = Provider<int>((ref) {
  if (!ref.watch(enableOrdersProvider)) return 0;
  final items = ref.watch(userBasketProvider).value ?? const <BasketItem>[];
  return items.length;
});

final customerOrdersProvider = StreamProvider<List<BazaarOrder>>((ref) {
  if (!ref.watch(enableOrdersProvider)) {
    return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
  }
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null || !profile.isActive) {
    return Stream<List<BazaarOrder>>.value(const <BazaarOrder>[]);
  }
  return ref.watch(orderRepositoryProvider).watchCustomerOrders(profile.uid);
});

final userNotificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null || !profile.isActive) {
    return Stream<List<AppNotification>>.value(const <AppNotification>[]);
  }
  if (ref.watch(useCdnCatalogProvider) &&
      !ref.watch(enableOrdersProvider) &&
      profile.isCustomer) {
    return Stream<List<AppNotification>>.value(const <AppNotification>[]);
  }
  return ref.watch(notificationRepositoryProvider).watchUserNotifications(
        uid: profile.uid,
        role: profile.role,
        shopId: profile.isVerifiedSeller ? profile.shopId : null,
      );
});

final shopVerificationProvider =
    StreamProvider.family<ShopVerificationInfo?, String>((ref, shopId) {
  if (shopId.trim().isEmpty) {
    return Stream<ShopVerificationInfo?>.value(null);
  }
  return ref.watch(shopRepositoryProvider).watchShopVerification(shopId);
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  final list =
      ref.watch(userNotificationsProvider).value ?? const <AppNotification>[];
  return list.where((n) => !n.isRead).length;
});

final userTicketsProvider = StreamProvider<List<SupportTicket>>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null || !profile.isActive) {
    return Stream<List<SupportTicket>>.value(const <SupportTicket>[]);
  }
  return ref.watch(supportTicketRepositoryProvider).watchUserTickets(profile.uid);
});

final publicSettingsProvider = StreamProvider<AppSettings>((ref) {
  final user = ref.watch(currentUserProfileProvider).value;
  final isAdminApp = ref.watch(appVariantProvider) == AppVariant.admin;
  final allowLive = isAdminApp || (user != null && user.isAdmin);
  if (ref.watch(useCdnCatalogProvider) && !allowLive) {
    return Stream<AppSettings>.value(const AppSettings());
  }
  return ref.watch(settingsRepositoryProvider).watchPublicSettings();
});

/// Quota-safe remote UI & feature controls (`settings/ui_controls`).
/// Uses cached one-time get() or CDN `/data/ui_controls.json`; never attaches `onSnapshot`.
final uiControlsProvider = FutureProvider<UiControlsConfig>((ref) async {
  final user = ref.watch(currentUserProfileProvider).value;
  final preferLive = user != null && user.isAdmin;
  return ref.watch(uiControlsRepositoryProvider).fetchUiControls(
        preferLiveFirestore: preferLive,
      );
});

final activeAreasProvider = StreamProvider<List<MarketArea>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final cdn = ref.watch(cdnCatalogRepositoryProvider);
    await cdn.syncWithManifest();
    final res = await cdn.fetchAreas();
    yield res.data.map((a) => a.toMarketArea()).toList(growable: false);
    return;
  }
  yield* ref.watch(areaRepositoryProvider).watchActiveAreas();
});

final activeBannersProvider = StreamProvider<List<AdBanner>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final cdn = ref.watch(cdnCatalogRepositoryProvider);
    await cdn.syncWithManifest();
    final res = await cdn.fetchBanners();
    yield res.data
        .map((b) => b.toAdBanner(cdn))
        .where((b) => b.isCurrentlyScheduled())
        .toList(growable: false);
    return;
  }
  yield* ref.watch(bannerRepositoryProvider).watchActiveBanners();
});

final publicShopsProvider = StreamProvider<List<Shop>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final cdn = ref.watch(cdnCatalogRepositoryProvider);
    await cdn.syncWithManifest();
    final selectedAreaId = ref.watch(selectedAreaIdProvider).trim();
    if (selectedAreaId.isEmpty || selectedAreaId == 'all') {
      // Never load all areas together in CDN mode; wait for customer selection.
      yield const <Shop>[];
      return;
    }
    final res = await cdn.fetchAreaShops(selectedAreaId);
    yield res.data
        .where((s) => s.shopId.isNotEmpty)
        .map((s) => s.toShop(cdn))
        .toList(growable: false);
    return;
  }
  yield* ref.watch(shopRepositoryProvider).watchPublicShops();
});

final publicShopsByIdProvider = Provider<Map<String, Shop>>((ref) {
  final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];
  return <String, Shop>{for (final s in shops) s.shopId: s};
});

final activeCategoriesProvider = StreamProvider<List<MarketCategory>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final cdn = ref.watch(cdnCatalogRepositoryProvider);
    await cdn.syncWithManifest();
    final catRes = await cdn.fetchCategories();
    if (catRes.data.isNotEmpty) {
      final list = catRes.data
          .where((c) => c.categoryId.isNotEmpty)
          .map((c) => c.toMarketCategory(cdn))
          .toList()
        ..sort((a, b) {
          final orderCmp = a.sortOrder.compareTo(b.sortOrder);
          return orderCmp != 0 ? orderCmp : a.nameEn.compareTo(b.nameEn);
        });
      yield list;
      return;
    }
    final shops = await ref.watch(publicShopsProvider.future);
    final products = await ref.watch(publicProductsProvider.future);
    final byId = <String, MarketCategory>{};
    for (final s in shops) {
      if (s.categoryId.isNotEmpty && !byId.containsKey(s.categoryId)) {
        byId[s.categoryId] = MarketCategory(
          categoryId: s.categoryId,
          nameEn: s.categoryName.isNotEmpty ? s.categoryName : s.categoryId,
          nameHi: s.categoryName.isNotEmpty ? s.categoryName : s.categoryId,
          iconKey: s.categoryId,
          sortOrder: byId.length,
          isActive: true,
        );
      }
    }
    for (final p in products) {
      if (p.categoryId.isNotEmpty && !byId.containsKey(p.categoryId)) {
        byId[p.categoryId] = MarketCategory(
          categoryId: p.categoryId,
          nameEn: p.categoryId,
          nameHi: p.categoryId,
          iconKey: p.categoryId,
          sortOrder: byId.length,
          isActive: true,
        );
      }
    }
    yield byId.values.toList(growable: false);
    return;
  }
  yield* ref.watch(categoryRepositoryProvider).watchActiveCategories();
});

final publicProductsProvider = StreamProvider<List<Product>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final cdn = ref.watch(cdnCatalogRepositoryProvider);
    final shops = await ref.watch(publicShopsProvider.future);
    if (shops.isEmpty) {
      yield const <Product>[];
      return;
    }
    final results = await Future.wait(
      shops.map((s) => cdn.fetchShopCatalog(s.shopId)),
    );
    final byId = <String, Product>{};
    for (final res in results) {
      for (final p in res.data) {
        if (p.productId.isNotEmpty) {
          byId[p.productId] = p.toProduct(cdn);
        }
      }
    }
    yield byId.values.toList(growable: false);
    return;
  }
  yield* ref.watch(productRepositoryProvider).watchPublicProducts();
});

final publicReviewsProvider = StreamProvider<List<Review>>((ref) {
  if (ref.watch(useCdnCatalogProvider)) {
    return Stream<List<Review>>.value(const <Review>[]);
  }
  return ref.watch(reviewRepositoryProvider).watchPublicReviews();
});

final shopRatingsByShopIdProvider =
    Provider<Map<String, ({double avg, int count})>>((ref) {
  final reviews = ref.watch(publicReviewsProvider).value ?? const <Review>[];
  final totals = <String, List<int>>{};
  for (final r in reviews) {
    if (!r.isVisible) continue;
    totals.putIfAbsent(r.shopId, () => <int>[]).add(r.rating);
  }
  return <String, ({double avg, int count})>{
    for (final entry in totals.entries)
      entry.key: (
        avg: entry.value.reduce((a, b) => a + b) / entry.value.length,
        count: entry.value.length,
      ),
  };
});

final spotlightRepositoryProvider = Provider<SpotlightRepository>(
  (ref) => Firebase.apps.isEmpty
      ? NoopSpotlightRepository()
      : FirestoreSpotlightRepository(),
);

final bazaarFeedRepositoryProvider = Provider<BazaarFeedRepository>(
  (ref) => Firebase.apps.isEmpty
      ? NoopBazaarFeedRepository()
      : FirestoreBazaarFeedRepository(),
);

final cdnBazaarFeedProvider = FutureProvider<List<BazaarFeedItem>>((ref) async {
  final cdn = ref.watch(cdnCatalogRepositoryProvider);
  await cdn.syncWithManifest();
  final res = await cdn.fetchBazaarFeed();
  return res.data;
});

final dailySpotlightProvider = StreamProvider<DailySpotlight>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final cdn = ref.watch(cdnCatalogRepositoryProvider);
    await cdn.syncWithManifest();
    final res = await cdn.fetchDailySpotlight();
    yield res.data;
    return;
  }
  yield* ref.watch(spotlightRepositoryProvider).watchDailySpotlight();
});

final sellerStoriesProvider = StreamProvider<List<BazaarFeedItem>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final all = await ref.watch(cdnBazaarFeedProvider.future);
    yield all
        .where((item) => item.isPublished && item.type == BazaarFeedType.sellerStory)
        .take(20)
        .toList(growable: false);
    return;
  }
  yield* ref
      .watch(bazaarFeedRepositoryProvider)
      .watchPublishedFeedByType(BazaarFeedType.sellerStory, limit: 20);
});

final localUpdatesProvider = StreamProvider<List<BazaarFeedItem>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final all = await ref.watch(cdnBazaarFeedProvider.future);
    yield all
        .where((item) => item.isPublished && item.type == BazaarFeedType.localUpdate)
        .take(25)
        .toList(growable: false);
    return;
  }
  yield* ref
      .watch(bazaarFeedRepositoryProvider)
      .watchPublishedFeedByType(BazaarFeedType.localUpdate, limit: 25);
});

final areaFilteredLocalUpdatesProvider = Provider<List<BazaarFeedItem>>((ref) {
  final all = ref.watch(localUpdatesProvider).value ?? const <BazaarFeedItem>[];
  final selectedArea = ref.watch(selectedAreaIdProvider);
  if (selectedArea == 'all' || selectedArea.trim().isEmpty) {
    return all;
  }
  return all.where((item) => item.matchesArea(selectedArea)).toList();
});

final howToUseVideosProvider = StreamProvider<List<BazaarFeedItem>>((ref) async* {
  final user = ref.watch(currentUserProfileProvider).value;
  final useCdn = ref.watch(useCdnCatalogProvider) && !(user != null && user.isAdmin);
  if (useCdn) {
    final all = await ref.watch(cdnBazaarFeedProvider.future);
    yield all
        .where((item) => item.isPublished && item.type == BazaarFeedType.howToUse)
        .take(25)
        .toList(growable: false);
    return;
  }
  yield* ref
      .watch(bazaarFeedRepositoryProvider)
      .watchPublishedFeedByType(BazaarFeedType.howToUse, limit: 25);
});

/// Forces a fresh reload of customer catalog data (CDN TTL bypass or Firestore re-listen).
Future<void> refreshCustomerCatalog(WidgetRef ref) async {
  if (ref.read(useCdnCatalogProvider)) {
    final cdn = ref.read(cdnCatalogRepositoryProvider);
    await cdn.syncWithManifest(force: true);
    await cdn.invalidateFreshness();
  }
  ref.invalidate(activeAreasProvider);
  ref.invalidate(activeBannersProvider);
  ref.invalidate(publicShopsProvider);
  ref.invalidate(publicProductsProvider);
  ref.invalidate(activeCategoriesProvider);
  ref.invalidate(uiControlsProvider);
  ref.invalidate(cdnBazaarFeedProvider);
  ref.invalidate(dailySpotlightProvider);
  ref.invalidate(sellerStoriesProvider);
  ref.invalidate(localUpdatesProvider);
  ref.invalidate(howToUseVideosProvider);
}

