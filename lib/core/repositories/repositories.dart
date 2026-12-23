import 'package:firebase_auth/firebase_auth.dart';
import 'package:naurangia_bazaar/core/models/models.dart';

class AuthActionException implements Exception {
  const AuthActionException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

abstract class AuthRepository {
  Stream<User?> authStateChanges();
  User? get currentFirebaseUser;
  Stream<AppUser?> watchUserProfile(String uid);
  Future<AppUser?> fetchUserProfile(String uid);
  Future<AppUser?> ensureBootstrapAdminProfile();

  Future<AppUser?> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<AppUser?> registerCustomerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    String phone = '',
  });

  Future<AppUser?> signInWithGoogle({bool createCustomerIfMissing = true});

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> signOut();

  /// Admin-only: provisions a Seller Firebase Auth account via secondary app
  /// and saves the verified role + shopId profile without storing passwords.
  Future<AppUser> createSellerAccount({
    required String adminUid,
    required String email,
    required String password,
    required String displayName,
    required String phone,
    required String shopId,
  });

  Stream<List<AppUser>> watchAllUsers();

  Future<void> updateSellerStatus({
    required String adminUid,
    required String targetUid,
    required bool isActive,
    String? reassignShopId,
  });
}

abstract class ShopRepository {
  Stream<List<Shop>> watchPublicShops();
  Stream<List<Shop>> watchAllShops();
  Stream<Shop?> watchShopById(String shopId);

  Future<String> createShop({
    required String adminUid,
    required Shop shop,
  });

  Future<void> updateShopByAdmin({
    required String adminUid,
    required Shop shop,
    required String action,
    required String summary,
  });

  Future<void> updateShopBySeller({
    required String sellerUid,
    required Shop shop,
  });

  Future<void> setShopApprovalAndActive({
    required String adminUid,
    required Shop shop,
    required bool isApproved,
    required bool isActive,
  });
}

abstract class CategoryRepository {
  Stream<List<MarketCategory>> watchActiveCategories();
  Stream<List<MarketCategory>> watchAllCategories();

  Future<void> saveCategory({
    required String adminUid,
    required MarketCategory category,
    required bool isNew,
  });
}

abstract class ProductRepository {
  Stream<List<Product>> watchPublicProducts();
  Stream<List<Product>> watchShopProducts(String shopId);
  Stream<List<Product>> watchAllProducts();
  Stream<Product?> watchProductById(String productId);

  Future<String> saveProduct({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
    Product? previous,
  });

  Future<void> quickUpdatePriceAndStock({
    required String actorUid,
    required UserRole actorRole,
    required Product previous,
    required double newPrice,
    required StockStatus newStockStatus,
  });

  Future<void> moderateProduct({
    required String adminUid,
    required Product product,
    required bool isActive,
  });
}

abstract class SettingsRepository {
  Stream<AppSettings> watchPublicSettings();

  Future<void> updateSettings({
    required String adminUid,
    required AppSettings settings,
  });
}

abstract class AuditLogRepository {
  Stream<List<AuditLog>> watchAllAuditLogs({int limit = 150});
  Stream<List<AuditLog>> watchShopAuditLogs(String shopId, {int limit = 100});
}

abstract class BasketRepository {
  Stream<List<BasketItem>> watchBasket(String uid);

  Future<void> addOrIncrementItem({
    required String uid,
    required Product product,
    required Shop? shop,
    int quantityDelta = 1,
  });

  Future<void> setQuantity({
    required String uid,
    required String productId,
    required int quantityCount,
  });

  Future<void> toggleChecked({
    required String uid,
    required String productId,
    required bool isChecked,
  });

  Future<void> setNote({
    required String uid,
    required String productId,
    required String note,
  });

  Future<void> removeItem({
    required String uid,
    required String productId,
  });

  Future<void> clearItems({
    required String uid,
    required List<String> productIds,
  });
}
