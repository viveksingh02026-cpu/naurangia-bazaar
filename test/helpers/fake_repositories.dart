import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    AppUser? initialProfile,
    List<AppUser> initialUsers = const <AppUser>[],
  })  : _currentProfile = initialProfile,
        _users = List<AppUser>.from(initialUsers);

  final _profileController = StreamController<AppUser?>.broadcast();
  final _usersController = StreamController<List<AppUser>>.broadcast();

  AppUser? _currentProfile;
  final List<AppUser> _users;
  String? lastSignedInEmail;
  bool throwInvalidCreds = false;
  bool throwPasswordDisabled = false;

  void setProfile(AppUser? profile) {
    _currentProfile = profile;
    _profileController.add(profile);
  }

  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(null);

  @override
  User? get currentFirebaseUser => null;

  @override
  Stream<AppUser?> watchUserProfile(String uid) async* {
    yield _currentProfile;
    yield* _profileController.stream;
  }

  @override
  Future<AppUser?> fetchUserProfile(String uid) async => _currentProfile;

  @override
  Future<AppUser?> ensureBootstrapAdminProfile() async => _currentProfile;

  @override
  Future<AppUser?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    lastSignedInEmail = email;
    if (throwPasswordDisabled) {
      throw const AuthActionException(
        'operation-not-allowed',
        'Email/Password sign-in is not yet enabled in Authentication providers for this project.',
      );
    }
    if (throwInvalidCreds) {
      throw const AuthActionException(
        'invalid-credential',
        'Invalid email or password. Please check your credentials.',
      );
    }
    final match = _users.where((u) => u.email == email).firstOrNull;
    setProfile(match ?? _currentProfile);
    return _currentProfile;
  }

  @override
  Future<AppUser?> registerCustomerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    String phone = '',
  }) async {
    final created = AppUser(
      uid: 'cust-${_users.length + 1}',
      email: email.trim().toLowerCase(),
      displayName: displayName.trim(),
      phone: phone.trim(),
      role: UserRole.customer,
      shopId: null,
      isActive: true,
    );
    _users.add(created);
    _usersController.add(List<AppUser>.from(_users));
    setProfile(created);
    return created;
  }

  @override
  Future<AppUser?> signInWithGoogle({bool createCustomerIfMissing = true}) async =>
      _currentProfile;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> signOut() async {
    setProfile(null);
  }

  @override
  Future<AppUser> createSellerAccount({
    required String adminUid,
    required String email,
    required String password,
    required String displayName,
    required String phone,
    required String shopId,
  }) async {
    final created = AppUser(
      uid: 'seller-${_users.length + 1}',
      email: email,
      displayName: displayName,
      phone: phone,
      role: UserRole.seller,
      shopId: shopId,
      isActive: true,
    );
    _users.add(created);
    _usersController.add(List<AppUser>.from(_users));
    return created;
  }

  @override
  Stream<List<AppUser>> watchAllUsers() async* {
    yield List<AppUser>.from(_users);
    yield* _usersController.stream;
  }

  @override
  Future<void> updateSellerStatus({
    required String adminUid,
    required String targetUid,
    required bool isActive,
    String? reassignShopId,
  }) async {
    final idx = _users.indexWhere((u) => u.uid == targetUid);
    if (idx >= 0) {
      _users[idx] = _users[idx].copyWith(
        isActive: isActive,
        shopId: reassignShopId,
      );
      _usersController.add(List<AppUser>.from(_users));
    }
  }
}

class FakeShopRepository implements ShopRepository {
  FakeShopRepository([List<Shop> initial = const <Shop>[]])
      : _shops = List<Shop>.from(initial);

  final List<Shop> _shops;
  final _controller = StreamController<List<Shop>>.broadcast();

  void _emit() => _controller.add(List<Shop>.from(_shops));

  @override
  Stream<List<Shop>> watchPublicShops() async* {
    yield _shops.where((s) => s.isPubliclyVisible).toList();
    yield* _controller.stream
        .map((list) => list.where((s) => s.isPubliclyVisible).toList());
  }

  @override
  Stream<List<Shop>> watchAllShops() async* {
    yield List<Shop>.from(_shops);
    yield* _controller.stream;
  }

  @override
  Stream<Shop?> watchShopById(String shopId) async* {
    yield _shops.where((s) => s.shopId == shopId).firstOrNull;
    yield* _controller.stream
        .map((list) => list.where((s) => s.shopId == shopId).firstOrNull);
  }

  @override
  Future<String> createShop({
    required String adminUid,
    required Shop shop,
  }) async {
    final id =
        shop.shopId.isEmpty ? 'shop-${_shops.length + 1}' : shop.shopId;
    final created = Shop(
      shopId: id,
      name: shop.name,
      nameHi: shop.nameHi,
      ownerName: shop.ownerName,
      phone: shop.phone,
      whatsapp: shop.whatsapp,
      address: shop.address,
      landmark: shop.landmark,
      description: shop.description,
      openingHours: shop.openingHours,
      imageUrl: shop.imageUrl,
      posterUrl: shop.posterUrl,
      isOpen: shop.isOpen,
      isApproved: shop.isApproved,
      isActive: shop.isActive,
      sellerUid: shop.sellerUid,
    );
    _shops.add(created);
    _emit();
    return id;
  }

  @override
  Future<void> updateShopByAdmin({
    required String adminUid,
    required Shop shop,
    required String action,
    required String summary,
  }) async {
    final idx = _shops.indexWhere((s) => s.shopId == shop.shopId);
    if (idx >= 0) {
      _shops[idx] = shop;
      _emit();
    }
  }

  @override
  Future<void> updateShopBySeller({
    required String sellerUid,
    required Shop shop,
  }) async {
    final idx = _shops.indexWhere((s) => s.shopId == shop.shopId);
    if (idx >= 0) {
      _shops[idx] = shop;
      _emit();
    }
  }

  @override
  Future<void> setShopApprovalAndActive({
    required String adminUid,
    required Shop shop,
    required bool isApproved,
    required bool isActive,
  }) async {
    await updateShopByAdmin(
      adminUid: adminUid,
      shop: shop.copyWith(isApproved: isApproved, isActive: isActive),
      action: 'shop_status',
      summary: 'Updated shop status',
    );
  }
}

class FakeCategoryRepository implements CategoryRepository {
  FakeCategoryRepository([List<MarketCategory> initial = const <MarketCategory>[]])
      : _categories = List<MarketCategory>.from(initial);

  final List<MarketCategory> _categories;
  final _controller = StreamController<List<MarketCategory>>.broadcast();

  void _emit() => _controller.add(List<MarketCategory>.from(_categories));

  @override
  Stream<List<MarketCategory>> watchActiveCategories() async* {
    yield _categories.where((c) => c.isActive).toList();
    yield* _controller.stream
        .map((list) => list.where((c) => c.isActive).toList());
  }

  @override
  Stream<List<MarketCategory>> watchAllCategories() async* {
    yield List<MarketCategory>.from(_categories);
    yield* _controller.stream;
  }

  @override
  Future<void> saveCategory({
    required String adminUid,
    required MarketCategory category,
    required bool isNew,
  }) async {
    if (isNew) {
      _categories.add(
        MarketCategory(
          categoryId: category.categoryId.isEmpty
              ? 'cat-${_categories.length + 1}'
              : category.categoryId,
          nameEn: category.nameEn,
          nameHi: category.nameHi,
          iconKey: category.iconKey,
          sortOrder: category.sortOrder,
          isActive: category.isActive,
        ),
      );
    } else {
      final idx = _categories
          .indexWhere((c) => c.categoryId == category.categoryId);
      if (idx >= 0) _categories[idx] = category;
    }
    _emit();
  }
}

class FakeProductRepository implements ProductRepository {
  FakeProductRepository([List<Product> initial = const <Product>[]])
      : _products = List<Product>.from(initial);

  final List<Product> _products;
  final _controller = StreamController<List<Product>>.broadcast();

  void _emit() => _controller.add(List<Product>.from(_products));

  @override
  Stream<List<Product>> watchPublicProducts() async* {
    yield _products.where((p) => p.isActive).toList();
    yield* _controller.stream
        .map((list) => list.where((p) => p.isActive).toList());
  }

  @override
  Stream<List<Product>> watchShopProducts(String shopId) async* {
    yield _products.where((p) => p.shopId == shopId).toList();
    yield* _controller.stream
        .map((list) => list.where((p) => p.shopId == shopId).toList());
  }

  @override
  Stream<List<Product>> watchAllProducts() async* {
    yield List<Product>.from(_products);
    yield* _controller.stream;
  }

  @override
  Stream<Product?> watchProductById(String productId) async* {
    yield _products.where((p) => p.productId == productId).firstOrNull;
    yield* _controller.stream.map(
      (list) => list.where((p) => p.productId == productId).firstOrNull,
    );
  }

  @override
  Future<String> saveProduct({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
    Product? previous,
  }) async {
    if (previous == null) {
      final id = product.productId.isEmpty
          ? 'prod-${_products.length + 1}'
          : product.productId;
      _products.add(
        Product(
          productId: id,
          shopId: product.shopId,
          name: product.name,
          nameHi: product.nameHi,
          brand: product.brand,
          categoryId: product.categoryId,
          price: product.price,
          quantity: product.quantity,
          unit: product.unit,
          stockStatus: product.stockStatus,
          imageUrl: product.imageUrl,
          description: product.description,
          isActive: product.isActive,
          updatedAt: DateTime.now(),
        ),
      );
      _emit();
      return id;
    }
    final idx =
        _products.indexWhere((p) => p.productId == product.productId);
    if (idx >= 0) {
      _products[idx] = product.copyWith(updatedAt: DateTime.now());
      _emit();
    }
    return product.productId;
  }

  @override
  Future<void> quickUpdatePriceAndStock({
    required String actorUid,
    required UserRole actorRole,
    required Product previous,
    required double newPrice,
    required StockStatus newStockStatus,
  }) async {
    final idx =
        _products.indexWhere((p) => p.productId == previous.productId);
    if (idx >= 0) {
      _products[idx] = _products[idx].copyWith(
        price: newPrice,
        stockStatus: newStockStatus,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> moderateProduct({
    required String adminUid,
    required Product product,
    required bool isActive,
  }) async {
    final idx =
        _products.indexWhere((p) => p.productId == product.productId);
    if (idx >= 0) {
      _products[idx] = _products[idx].copyWith(
        isActive: isActive,
        isModeratedBlocked: !isActive,
      );
      _emit();
    }
  }
}

class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository([this._settings = const AppSettings()]);

  AppSettings _settings;
  final _controller = StreamController<AppSettings>.broadcast();

  @override
  Stream<AppSettings> watchPublicSettings() async* {
    yield _settings;
    yield* _controller.stream;
  }

  @override
  Future<void> updateSettings({
    required String adminUid,
    required AppSettings settings,
  }) async {
    _settings = settings;
    _controller.add(settings);
  }
}

class FakeAuditLogRepository implements AuditLogRepository {
  FakeAuditLogRepository([List<AuditLog> initial = const <AuditLog>[]])
      : _logs = List<AuditLog>.from(initial);

  final List<AuditLog> _logs;

  @override
  Stream<List<AuditLog>> watchAllAuditLogs({int limit = 150}) async* {
    yield _logs.take(limit).toList();
  }

  @override
  Stream<List<AuditLog>> watchShopAuditLogs(String shopId, {int limit = 100}) async* {
    yield _logs.where((l) => l.shopId == shopId).take(limit).toList();
  }
}

class FakeBasketRepository implements BasketRepository {
  FakeBasketRepository([List<BasketItem> initial = const <BasketItem>[]])
      : _items = List<BasketItem>.from(initial);

  final List<BasketItem> _items;
  final _controller = StreamController<List<BasketItem>>.broadcast();

  void _emit() => _controller.add(List<BasketItem>.from(_items));

  @override
  Stream<List<BasketItem>> watchBasket(String uid) async* {
    yield List<BasketItem>.from(_items);
    yield* _controller.stream;
  }

  @override
  Future<void> addOrIncrementItem({
    required String uid,
    required Product product,
    required Shop? shop,
    int quantityDelta = 1,
  }) async {
    final idx = _items.indexWhere((i) => i.productId == product.productId);
    if (idx >= 0) {
      final cur = _items[idx];
      _items[idx] = cur.copyWith(
        quantityCount: (cur.quantityCount + quantityDelta).clamp(1, 999),
        isChecked: false,
        productName: product.name,
        productNameHi: product.nameHi,
        brand: product.brand,
        shopName: shop?.name ?? cur.shopName,
        shopNameHi: shop?.nameHi ?? cur.shopNameHi,
        unitLabel: product.formattedPack,
        savedPrice: product.price,
      );
    } else {
      _items.insert(
        0,
        BasketItem(
          productId: product.productId,
          shopId: product.shopId,
          quantityCount: quantityDelta.clamp(1, 999),
          isChecked: false,
          note: '',
          productName: product.name,
          productNameHi: product.nameHi,
          brand: product.brand,
          shopName: shop?.name ?? '',
          shopNameHi: shop?.nameHi ?? '',
          unitLabel: product.formattedPack,
          savedPrice: product.price,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
    }
    _emit();
  }

  @override
  Future<void> setQuantity({
    required String uid,
    required String productId,
    required int quantityCount,
  }) async {
    if (quantityCount <= 0) {
      await removeItem(uid: uid, productId: productId);
      return;
    }
    final idx = _items.indexWhere((i) => i.productId == productId);
    if (idx >= 0) {
      _items[idx] = _items[idx].copyWith(quantityCount: quantityCount.clamp(1, 999));
      _emit();
    }
  }

  @override
  Future<void> toggleChecked({
    required String uid,
    required String productId,
    required bool isChecked,
  }) async {
    final idx = _items.indexWhere((i) => i.productId == productId);
    if (idx >= 0) {
      _items[idx] = _items[idx].copyWith(isChecked: isChecked);
      _emit();
    }
  }

  @override
  Future<void> setNote({
    required String uid,
    required String productId,
    required String note,
  }) async {
    final idx = _items.indexWhere((i) => i.productId == productId);
    if (idx >= 0) {
      final bounded =
          note.trim().length > 120 ? note.trim().substring(0, 120) : note.trim();
      _items[idx] = _items[idx].copyWith(note: bounded);
      _emit();
    }
  }

  @override
  Future<void> removeItem({
    required String uid,
    required String productId,
  }) async {
    _items.removeWhere((i) => i.productId == productId);
    _emit();
  }

  @override
  Future<void> clearItems({
    required String uid,
    required List<String> productIds,
  }) async {
    _items.removeWhere((i) => productIds.contains(i.productId));
    _emit();
  }
}
