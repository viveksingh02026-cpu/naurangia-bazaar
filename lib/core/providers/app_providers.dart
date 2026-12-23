import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/firestore_repositories.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';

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

final publicSettingsProvider = StreamProvider<AppSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watchPublicSettings();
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
