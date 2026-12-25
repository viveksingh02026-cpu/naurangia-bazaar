import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/ai_listing_repository.dart';
import 'package:naurangia_bazaar/core/repositories/commerce_repositories.dart';
import 'package:naurangia_bazaar/core/repositories/firestore_repositories.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';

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
  @override
  String build() {
    final profile = ref.watch(currentUserProfileProvider).value;
    if (profile != null && profile.areaId.isNotEmpty) {
      return profile.areaId;
    }
    return 'all';
  }

  void select(String areaId) {
    state = areaId;
  }
}

final selectedAreaIdProvider = NotifierProvider<SelectedAreaNotifier, String>(
  SelectedAreaNotifier.new,
);

final userBasketProvider = StreamProvider<List<BasketItem>>((ref) {
  final profile = ref.watch(currentUserProfileProvider).value;
  if (profile == null || !profile.isActive) {
    return Stream<List<BasketItem>>.value(const <BasketItem>[]);
  }
  return ref.watch(basketRepositoryProvider).watchBasket(profile.uid);
});

final basketByProductIdProvider = Provider<Map<String, BasketItem>>((ref) {
  final items = ref.watch(userBasketProvider).value ?? const <BasketItem>[];
  return <String, BasketItem>{for (final item in items) item.productId: item};
});

final basketItemCountProvider = Provider<int>((ref) {
  final items = ref.watch(userBasketProvider).value ?? const <BasketItem>[];
  return items.length;
});

final customerOrdersProvider = StreamProvider<List<BazaarOrder>>((ref) {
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
  return ref.watch(settingsRepositoryProvider).watchPublicSettings();
});

final activeAreasProvider = StreamProvider<List<MarketArea>>((ref) {
  return ref.watch(areaRepositoryProvider).watchActiveAreas();
});

final activeBannersProvider = StreamProvider<List<AdBanner>>((ref) {
  return ref.watch(bannerRepositoryProvider).watchActiveBanners();
});

final publicShopsProvider = StreamProvider<List<Shop>>((ref) {
  return ref.watch(shopRepositoryProvider).watchPublicShops();
});

final publicShopsByIdProvider = Provider<Map<String, Shop>>((ref) {
  final shops = ref.watch(publicShopsProvider).value ?? const <Shop>[];
  return <String, Shop>{for (final s in shops) s.shopId: s};
});

final activeCategoriesProvider = StreamProvider<List<MarketCategory>>((ref) {
  return ref.watch(categoryRepositoryProvider).watchActiveCategories();
});

final publicProductsProvider = StreamProvider<List<Product>>((ref) {
  return ref.watch(productRepositoryProvider).watchPublicProducts();
});

final publicReviewsProvider = StreamProvider<List<Review>>((ref) {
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

final dailySpotlightProvider = StreamProvider<DailySpotlight>((ref) {
  return ref.watch(spotlightRepositoryProvider).watchDailySpotlight();
});

final sellerStoriesProvider = StreamProvider<List<BazaarFeedItem>>((ref) {
  return ref
      .watch(bazaarFeedRepositoryProvider)
      .watchPublishedFeedByType(BazaarFeedType.sellerStory, limit: 20);
});

final localUpdatesProvider = StreamProvider<List<BazaarFeedItem>>((ref) {
  return ref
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

final howToUseVideosProvider = StreamProvider<List<BazaarFeedItem>>((ref) {
  return ref
      .watch(bazaarFeedRepositoryProvider)
      .watchPublishedFeedByType(BazaarFeedType.howToUse, limit: 25);
});

