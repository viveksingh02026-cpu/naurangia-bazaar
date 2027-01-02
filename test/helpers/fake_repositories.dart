import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/ai_listing_repository.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/repositories/ui_controls_repository.dart';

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
  String? lastResetIdentifier;
  bool throwInvalidCreds = false;
  bool throwPasswordDisabled = false;
  FakeShopRepository? linkedShopRepo;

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
    final trimmed = email.trim();
    lastSignedInEmail = AppConfig.isValidMobile10(trimmed)
        ? AppConfig.mobileAuthEmail(trimmed)
        : trimmed;
    if (throwPasswordDisabled) {
      throw const AuthActionException(
        'operation-not-allowed',
        'Email/Password sign-in is not yet enabled in Authentication providers for this project.',
      );
    }
    if (throwInvalidCreds) {
      throw const AuthActionException(
        'invalid-credential',
        'Invalid email/mobile or password. Please check your credentials.',
      );
    }
    final normalizedPhone = AppConfig.normalizeMobile10(trimmed);
    final match = _users
        .where((u) =>
            u.email == lastSignedInEmail ||
            (normalizedPhone.isNotEmpty && u.phone == normalizedPhone))
        .firstOrNull;
    setProfile(match ?? _currentProfile);
    return _currentProfile;
  }

  @override
  Future<AppUser?> registerCustomerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    String phone = '',
    String areaId = 'naurangia',
    String areaName = 'Naurangia',
  }) async {
    final normalizedPhone = AppConfig.normalizeMobile10(phone);
    final effectiveEmail = email.trim().isNotEmpty
        ? email.trim().toLowerCase()
        : AppConfig.mobileAuthEmail(normalizedPhone);
    final created = AppUser(
      uid: 'cust-${_users.length + 1}',
      email: effectiveEmail,
      displayName: displayName.trim(),
      phone: normalizedPhone.isNotEmpty ? normalizedPhone : phone.trim(),
      role: UserRole.customer,
      shopId: null,
      isActive: true,
      areaId: areaId,
      areaName: areaName,
      verificationStatus: VerificationStatus.approved,
    );
    _users.add(created);
    _usersController.add(List<AppUser>.from(_users));
    setProfile(created);
    return created;
  }

  @override
  Future<AppUser> registerSellerApplication({
    required String ownerName,
    required String phone,
    String email = '',
    required String password,
    required String shopName,
    required String shopAddress,
    required String areaId,
    required String areaName,
    required String categoryId,
    required String categoryName,
    String shopPhotoUrl = '',
    List<String> verificationDocs = const <String>[],
  }) async {
    final normalizedPhone = AppConfig.normalizeMobile10(phone);
    final effectiveEmail = email.trim().isNotEmpty
        ? email.trim().toLowerCase()
        : AppConfig.mobileAuthEmail(normalizedPhone);
    final uid = 'seller-app-${_users.length + 1}';
    final shopId = 'pending-shop-${_users.length + 1}';
    final created = AppUser(
      uid: uid,
      email: effectiveEmail,
      displayName: ownerName.trim(),
      phone: normalizedPhone.isNotEmpty ? normalizedPhone : phone.trim(),
      role: UserRole.seller,
      shopId: shopId,
      requestedShopId: shopId,
      isActive: true,
      areaId: areaId,
      areaName: areaName,
      verificationStatus: VerificationStatus.pending,
    );
    _users.add(created);
    _usersController.add(List<AppUser>.from(_users));
    if (linkedShopRepo != null) {
      await linkedShopRepo!.createShop(
        adminUid: uid,
        shop: Shop(
          shopId: shopId,
          name: shopName.trim(),
          ownerName: ownerName.trim(),
          phone: created.phone,
          whatsapp: created.phone,
          address: shopAddress.trim(),
          imageUrl: shopPhotoUrl,
          isOpen: true,
          isApproved: false,
          isActive: true,
          sellerUid: uid,
          areaId: areaId,
          areaName: areaName,
          categoryId: categoryId,
          categoryName: categoryName,
          verificationStatus: VerificationStatus.pending,
          verificationDocs: verificationDocs,
        ),
      );
    }
    setProfile(created);
    return created;
  }

  @override
  Future<PhoneOtpChallenge> sendPhoneOtp({required String phone10}) async {
    return const PhoneOtpChallenge(verificationId: 'fake-verification-id');
  }

  @override
  Future<AppUser?> completePhoneOtpSignIn({
    required PhoneOtpChallenge challenge,
    required String smsCode,
    String displayName = '',
    String areaId = 'naurangia',
    String areaName = 'Naurangia',
  }) async {
    final created = AppUser(
      uid: 'otp-cust-${_users.length + 1}',
      email: 'm9876543210@user.naurangiabazaar.in',
      displayName: displayName.trim().isNotEmpty
          ? displayName.trim()
          : 'OTP Customer',
      phone: '9876543210',
      role: UserRole.customer,
      shopId: null,
      isActive: true,
      areaId: areaId,
      areaName: areaName,
    );
    _users.add(created);
    setProfile(created);
    return created;
  }

  @override
  Future<void> sendPasswordResetEmail(String identifierOrEmail) async {
    lastResetIdentifier = identifierOrEmail.trim();
    if (!identifierOrEmail.contains('@')) {
      throw const AuthActionException(
        'mobile-reset-unsupported',
        'Password reset emails require a registered email address.',
      );
    }
  }

  @override
  Future<AppUser?> signInWithGoogle({bool createCustomerIfMissing = true}) async =>
      _currentProfile;

  @override
  Future<void> updateCustomerProfile({
    required String uid,
    required String displayName,
    required String phone,
    required String areaId,
    required String areaName,
  }) async {
    final idx = _users.indexWhere((u) => u.uid == uid);
    if (idx >= 0) {
      _users[idx] = _users[idx].copyWith(
        displayName: displayName.trim(),
        phone: phone.trim(),
        areaId: areaId,
        areaName: areaName,
      );
      _usersController.add(List<AppUser>.from(_users));
    }
    if (_currentProfile?.uid == uid) {
      setProfile(
        _currentProfile!.copyWith(
          displayName: displayName.trim(),
          phone: phone.trim(),
          areaId: areaId,
          areaName: areaName,
        ),
      );
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> deleteOwnAccount({String? currentPassword}) async {
    final current = _currentProfile;
    if (current == null) {
      throw const AuthActionException(
        'not-authenticated',
        'Please sign in before deleting your account.',
      );
    }
    if (current.isAdmin) {
      throw const AuthActionException(
        'admin-protected',
        'Admin accounts cannot be self-deleted inside the app.',
      );
    }
    _users.removeWhere((u) => u.uid == current.uid);
    _usersController.add(List<AppUser>.from(_users));
    setProfile(null);
  }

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
        verificationStatus:
            isActive ? VerificationStatus.approved : VerificationStatus.suspended,
      );
      _usersController.add(List<AppUser>.from(_users));
    }
  }

  @override
  Future<void> updateUserRole({
    required String superAdminUid,
    required String targetUid,
    required UserRole newRole,
    required bool isActive,
  }) async {
    final idx = _users.indexWhere((u) => u.uid == targetUid);
    if (idx >= 0) {
      _users[idx] = _users[idx].copyWith(role: newRole, isActive: isActive);
      _usersController.add(List<AppUser>.from(_users));
    }
  }

  @override
  Future<void> updateStaffAccess({
    required AppUser actor,
    required String targetUid,
    required UserRole newRole,
    required String adminStatus,
    required Map<String, bool> permissions,
    required List<String> assignedAreas,
  }) async {
    if (!actor.isSuperAdmin) {
      throw const AuthActionException(
        'permission-denied',
        'Only Super Admin can modify staff roles and permissions.',
      );
    }
    final cleanStatus = adminStatus == 'suspended' ? 'suspended' : 'active';
    if (targetUid == actor.uid &&
        (newRole != UserRole.superAdmin || cleanStatus != 'active')) {
      throw const AuthActionException(
        'self-lockout',
        'Super Admin cannot demote or suspend their own account.',
      );
    }
    final idx = _users.indexWhere((u) => u.uid == targetUid);
    if (idx >= 0) {
      _users[idx] = _users[idx].copyWith(
        role: newRole,
        isActive: cleanStatus == 'active',
        adminStatus: cleanStatus,
        permissions: Map<String, bool>.from(permissions),
        assignedAreas: newRole == UserRole.areaManager
            ? List<String>.from(assignedAreas)
            : const <String>[],
      );
      if (_currentProfile?.uid == targetUid) {
        setProfile(_users[idx]);
      }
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
  Stream<List<Shop>> watchShopsByAreas(List<String> areaIds) async* {
    final clean = areaIds.map((e) => e.trim().toLowerCase()).toSet();
    yield _shops.where((s) => clean.contains(s.areaId.toLowerCase())).toList();
    yield* _controller.stream.map(
      (list) => list.where((s) => clean.contains(s.areaId.toLowerCase())).toList(),
    );
  }

  @override
  Stream<Shop?> watchShopById(String shopId) async* {
    yield _shops.where((s) => s.shopId == shopId).firstOrNull;
    yield* _controller.stream
        .map((list) => list.where((s) => s.shopId == shopId).firstOrNull);
  }

  @override
  Stream<ShopVerificationInfo?> watchShopVerification(String shopId) async* {
    ShopVerificationInfo? toInfo(List<Shop> list) {
      final shop = list.where((s) => s.shopId == shopId).firstOrNull;
      if (shop == null) return null;
      return ShopVerificationInfo(
        shopId: shop.shopId,
        sellerUid: shop.sellerUid,
        verificationDocs: shop.verificationDocs,
        rejectionReason: shop.rejectionReason,
      );
    }

    yield toInfo(_shops);
    yield* _controller.stream.map(toInfo);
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
      areaId: shop.areaId,
      areaName: shop.areaName,
      categoryId: shop.categoryId,
      categoryName: shop.categoryName,
      verificationStatus: shop.verificationStatus,
      verificationDocs: shop.verificationDocs,
      upiId: shop.upiId,
      upiQrUrl: shop.upiQrUrl,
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
    VerificationStatus? verificationStatus,
    String rejectionReason = '',
  }) async {
    await updateShopByAdmin(
      adminUid: adminUid,
      shop: shop.copyWith(
        isApproved: isApproved,
        isActive: isActive,
        verificationStatus: verificationStatus ??
            (isApproved
                ? (isActive
                    ? VerificationStatus.approved
                    : VerificationStatus.suspended)
                : VerificationStatus.rejected),
        rejectionReason: rejectionReason,
      ),
      action: 'shop_status',
      summary: 'Updated shop status',
    );
  }

  @override
  Future<void> updateShopOverride({
    required AppUser actor,
    required Shop shop,
    required bool storefrontPaused,
    required List<String> disabledActions,
  }) async {
    final idx = _shops.indexWhere((s) => s.shopId == shop.shopId);
    if (idx >= 0) {
      _shops[idx] = _shops[idx].copyWith(
        storefrontPaused: storefrontPaused,
        disabledActions: disabledActions,
      );
      _emit();
    }
  }

  @override
  Future<void> deleteShop({
    required String adminUid,
    required Shop shop,
  }) async {
    _shops.removeWhere((s) => s.shopId == shop.shopId);
    _emit();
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

  @override
  Future<void> deleteCategory({
    required String adminUid,
    required MarketCategory category,
  }) async {
    _categories.removeWhere((c) => c.categoryId == category.categoryId);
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
    yield _products.where((p) => p.isPubliclyVisible).toList();
    yield* _controller.stream
        .map((list) => list.where((p) => p.isPubliclyVisible).toList());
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
  Stream<List<Product>> watchProductsByAreas(List<String> areaIds) async* {
    final clean = areaIds.map((e) => e.trim().toLowerCase()).toSet();
    yield _products
        .where((p) => clean.contains(p.areaId.toLowerCase()))
        .toList();
    yield* _controller.stream.map(
      (list) =>
          list.where((p) => clean.contains(p.areaId.toLowerCase())).toList(),
    );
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
          mrp: product.mrp,
          quantity: product.quantity,
          unit: product.unit,
          availableStockCount: product.availableStockCount,
          stockStatus: product.stockStatus,
          imageUrl: product.imageUrl,
          imageUrls: product.imageUrls,
          description: product.description,
          isActive: product.isActive,
          approvalStatus: actorRole.isAdminLevel
              ? product.approvalStatus
              : ProductApprovalStatus.pending,
          isFeatured: product.isFeatured,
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
    double? newMrp,
    int? newAvailableStockCount,
  }) async {
    final idx =
        _products.indexWhere((p) => p.productId == previous.productId);
    if (idx >= 0) {
      _products[idx] = _products[idx].copyWith(
        price: newPrice,
        mrp: newMrp,
        availableStockCount: newAvailableStockCount,
        stockStatus: newStockStatus,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> toggleProductActive({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
    required bool isActive,
  }) async {
    final idx =
        _products.indexWhere((p) => p.productId == product.productId);
    if (idx >= 0) {
      _products[idx] = _products[idx].copyWith(isActive: isActive);
      _emit();
    }
  }

  @override
  Future<void> deleteProduct({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
  }) async {
    _products.removeWhere((p) => p.productId == product.productId);
    _emit();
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
        approvalStatus: isActive
            ? ProductApprovalStatus.approved
            : ProductApprovalStatus.rejected,
      );
      _emit();
    }
  }

  @override
  Future<void> reviewProductApproval({
    required String adminUid,
    required Product product,
    required ProductApprovalStatus status,
    String note = '',
    bool? isFeatured,
  }) async {
    final idx =
        _products.indexWhere((p) => p.productId == product.productId);
    if (idx >= 0) {
      _products[idx] = _products[idx].copyWith(
        approvalStatus: status,
        approvalNote: note,
        isModeratedBlocked: false,
        isActive: status == ProductApprovalStatus.approved
            ? true
            : (status == ProductApprovalStatus.rejected
                ? false
                : _products[idx].isActive),
        isFeatured: isFeatured ?? _products[idx].isFeatured,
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

  @override
  Future<int> migrateLegacyV1Data() async => 0;
}

class FakeAuditLogRepository implements AuditLogRepository {
  FakeAuditLogRepository([List<AuditLog> initial = const <AuditLog>[]])
      : _logs = List<AuditLog>.from(initial);

  final List<AuditLog> _logs;

  @override
  Stream<List<AuditLog>> watchAllAuditLogs({int limit = 200}) async* {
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
        mrp: product.effectiveMrp,
        imageUrl: product.imageUrl,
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
          mrp: product.effectiveMrp,
          imageUrl: product.imageUrl,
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

class FakeAreaRepository implements AreaRepository {
  FakeAreaRepository([List<MarketArea>? initial])
      : _areas = List<MarketArea>.from(
          initial ??
              AppConfig.defaultAreas
                  .asMap()
                  .entries
                  .map(
                    (e) => MarketArea(
                      areaId: e.value.id,
                      nameEn: e.value.en,
                      nameHi: e.value.hi,
                      deliveryMinutes: e.value.eta,
                      sortOrder: e.key,
                      isActive: true,
                    ),
                  )
                  .toList(),
        );

  final List<MarketArea> _areas;
  final _controller = StreamController<List<MarketArea>>.broadcast();

  void _emit() => _controller.add(List<MarketArea>.from(_areas));

  @override
  Stream<List<MarketArea>> watchActiveAreas() async* {
    yield _areas.where((a) => a.isActive).toList();
    yield* _controller.stream
        .map((list) => list.where((a) => a.isActive).toList());
  }

  @override
  Stream<List<MarketArea>> watchAllAreas() async* {
    yield List<MarketArea>.from(_areas);
    yield* _controller.stream;
  }

  @override
  Future<void> saveArea({
    required String adminUid,
    required MarketArea area,
    required bool isNew,
  }) async {
    if (isNew) {
      _areas.add(
        MarketArea(
          areaId: area.areaId.isEmpty ? 'area-${_areas.length + 1}' : area.areaId,
          nameEn: area.nameEn,
          nameHi: area.nameHi,
          pinCode: area.pinCode,
          deliveryMinutes: area.deliveryMinutes,
          sortOrder: area.sortOrder,
          isActive: area.isActive,
        ),
      );
    } else {
      final idx = _areas.indexWhere((a) => a.areaId == area.areaId);
      if (idx >= 0) _areas[idx] = area;
    }
    _emit();
  }

  @override
  Future<void> updateAreaOverride({
    required AppUser actor,
    required MarketArea area,
    required bool bannerEnabled,
    required bool deliveryEnabled,
    required bool ordersEnabled,
    required String customNotice,
  }) async {
    final idx = _areas.indexWhere((a) => a.areaId == area.areaId);
    if (idx >= 0) {
      _areas[idx] = _areas[idx].copyWith(
        bannerEnabled: bannerEnabled,
        deliveryEnabled: deliveryEnabled,
        ordersEnabled: ordersEnabled,
        customNotice: customNotice,
      );
      _emit();
    }
  }

  @override
  Future<void> deleteArea({
    required String adminUid,
    required MarketArea area,
  }) async {
    _areas.removeWhere((a) => a.areaId == area.areaId);
    _emit();
  }

  @override
  Future<void> seedDefaultAreasIfEmpty(String adminUid) async {}
}

class FakeBannerRepository implements BannerRepository {
  FakeBannerRepository([List<AdBanner> initial = const <AdBanner>[]])
      : _banners = List<AdBanner>.from(initial);

  final List<AdBanner> _banners;
  final _controller = StreamController<List<AdBanner>>.broadcast();

  void _emit() => _controller.add(List<AdBanner>.from(_banners));

  @override
  Stream<List<AdBanner>> watchActiveBanners() async* {
    yield _banners.where((b) => b.isCurrentlyScheduled()).toList();
    yield* _controller.stream
        .map((list) => list.where((b) => b.isCurrentlyScheduled()).toList());
  }

  @override
  Stream<List<AdBanner>> watchAllBanners() async* {
    yield List<AdBanner>.from(_banners);
    yield* _controller.stream;
  }

  @override
  Stream<List<AdBanner>> watchBannersByAreas(List<String> areaIds) async* {
    final clean = areaIds.map((e) => e.trim().toLowerCase()).toSet();
    yield _banners
        .where((b) => clean.contains(b.areaId.toLowerCase()))
        .toList();
    yield* _controller.stream.map(
      (list) =>
          list.where((b) => clean.contains(b.areaId.toLowerCase())).toList(),
    );
  }

  @override
  Future<void> saveBanner({
    required String adminUid,
    required AdBanner banner,
    required bool isNew,
  }) async {
    if (isNew) {
      _banners.add(
        AdBanner(
          bannerId:
              banner.bannerId.isEmpty ? 'ban-${_banners.length + 1}' : banner.bannerId,
          title: banner.title,
          titleHi: banner.titleHi,
          subtitle: banner.subtitle,
          subtitleHi: banner.subtitleHi,
          badgeText: banner.badgeText,
          imageUrl: banner.imageUrl,
          targetType: banner.targetType,
          targetId: banner.targetId,
          targetLabel: banner.targetLabel,
          sortOrder: banner.sortOrder,
          isActive: banner.isActive,
          startDate: banner.startDate,
          endDate: banner.endDate,
        ),
      );
    } else {
      final idx = _banners.indexWhere((b) => b.bannerId == banner.bannerId);
      if (idx >= 0) _banners[idx] = banner;
    }
    _emit();
  }

  @override
  Future<void> deleteBanner({
    required String adminUid,
    required AdBanner banner,
  }) async {
    _banners.removeWhere((b) => b.bannerId == banner.bannerId);
    _emit();
  }
}

class FakeOrderRepository implements OrderRepository {
  FakeOrderRepository({
    List<BazaarOrder> initialOrders = const <BazaarOrder>[],
    List<PaymentRecord> initialPayments = const <PaymentRecord>[],
    FakeBasketRepository? linkedBasketRepo,
  })  : _orders = List<BazaarOrder>.from(initialOrders),
        _payments = List<PaymentRecord>.from(initialPayments),
        _linkedBasket = linkedBasketRepo;

  final List<BazaarOrder> _orders;
  final List<PaymentRecord> _payments;
  final FakeBasketRepository? _linkedBasket;
  final _orderCtrl = StreamController<List<BazaarOrder>>.broadcast();
  final _payCtrl = StreamController<List<PaymentRecord>>.broadcast();

  void _emit() {
    _orderCtrl.add(List<BazaarOrder>.from(_orders));
    _payCtrl.add(List<PaymentRecord>.from(_payments));
  }

  @override
  Stream<List<BazaarOrder>> watchCustomerOrders(String customerUid) async* {
    yield _orders.where((o) => o.customerUid == customerUid).toList();
    yield* _orderCtrl.stream
        .map((list) => list.where((o) => o.customerUid == customerUid).toList());
  }

  @override
  Stream<List<BazaarOrder>> watchShopOrders(String shopId) async* {
    yield _orders.where((o) => o.shopId == shopId).toList();
    yield* _orderCtrl.stream
        .map((list) => list.where((o) => o.shopId == shopId).toList());
  }

  @override
  Stream<List<BazaarOrder>> watchAllOrders() async* {
    yield List<BazaarOrder>.from(_orders);
    yield* _orderCtrl.stream;
  }

  @override
  Stream<List<BazaarOrder>> watchOrdersByAreas(List<String> areaIds) async* {
    final clean = areaIds.map((e) => e.trim().toLowerCase()).toSet();
    yield _orders
        .where((o) => clean.contains(o.deliveryAreaId.toLowerCase()))
        .toList();
    yield* _orderCtrl.stream.map(
      (list) => list
          .where((o) => clean.contains(o.deliveryAreaId.toLowerCase()))
          .toList(),
    );
  }

  @override
  Stream<BazaarOrder?> watchOrderById(String orderId) async* {
    yield _orders.where((o) => o.orderId == orderId).firstOrNull;
    yield* _orderCtrl.stream
        .map((list) => list.where((o) => o.orderId == orderId).firstOrNull);
  }

  @override
  Stream<List<PaymentRecord>> watchAllPayments() async* {
    yield List<PaymentRecord>.from(_payments);
    yield* _payCtrl.stream;
  }

  @override
  Future<List<String>> placeOrdersFromCart({
    required AppUser customer,
    required List<BasketItem> cartItems,
    required Map<String, Product> liveProductsById,
    required Map<String, Shop> liveShopsById,
    required String deliveryAreaId,
    required String deliveryAreaName,
    required String deliveryAddress,
    required String contactPhone,
    required PaymentMethod paymentMethod,
    String deliveryNote = '',
    String upiTransactionRef = '',
    String paymentProofUrl = '',
    int estimatedDeliveryMinutes = 45,
  }) async {
    final grouped = <String, List<BasketItem>>{};
    for (final item in cartItems) {
      grouped.putIfAbsent(item.shopId, () => <BasketItem>[]).add(item);
    }
    final created = <String>[];
    for (final entry in grouped.entries) {
      final shopId = entry.key;
      final shop = liveShopsById[shopId];
      final items = entry.value.map((i) {
        final p = liveProductsById[i.productId];
        return OrderItem(
          productId: i.productId,
          productName: p?.name ?? i.productName,
          productNameHi: p?.nameHi ?? i.productNameHi,
          brand: p?.brand ?? i.brand,
          unitLabel: p?.formattedPack ?? i.unitLabel,
          quantity: i.quantityCount,
          unitPrice: p?.price ?? i.savedPrice,
          mrp: p?.effectiveMrp ?? i.effectiveMrp,
          imageUrl: p?.imageUrl ?? i.imageUrl,
        );
      }).toList();
      final total = items.fold<double>(0, (s, i) => s + i.lineTotal);
      final savings = items.fold<double>(0, (s, i) => s + i.lineSavings);
      final id = 'ord-${_orders.length + 1}';
      final payStatus = paymentMethod == PaymentMethod.upi &&
              upiTransactionRef.trim().isNotEmpty
          ? PaymentStatus.submitted
          : PaymentStatus.pending;
      _orders.insert(
        0,
        BazaarOrder(
          orderId: id,
          customerUid: customer.uid,
          customerName: customer.displayName,
          customerPhone: contactPhone,
          shopId: shopId,
          shopName: shop?.name ?? entry.value.first.shopName,
          deliveryAreaId: deliveryAreaId,
          deliveryAreaName: deliveryAreaName,
          deliveryAddress: deliveryAddress,
          deliveryNote: deliveryNote,
          items: items,
          subtotalAmount: total,
          totalSavings: savings,
          totalAmount: total,
          status: OrderStatus.placed,
          paymentMethod: paymentMethod,
          paymentStatus: payStatus,
          upiTransactionRef: upiTransactionRef,
          estimatedDeliveryMinutes: estimatedDeliveryMinutes,
          statusHistory: [
            OrderStatusEvent(
              status: OrderStatus.placed,
              note: 'Order placed',
              updatedByUid: customer.uid,
              at: DateTime.now(),
            ),
          ],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      _payments.insert(
        0,
        PaymentRecord(
          paymentId: id,
          orderId: id,
          customerUid: customer.uid,
          shopId: shopId,
          amount: total,
          method: paymentMethod,
          status: payStatus,
          upiTransactionRef: upiTransactionRef,
          proofImageUrl: paymentProofUrl,
          createdAt: DateTime.now(),
        ),
      );
      created.add(id);
    }
    if (_linkedBasket != null) {
      await _linkedBasket.clearItems(
        uid: customer.uid,
        productIds: cartItems.map((c) => c.productId).toList(),
      );
    }
    _emit();
    return created;
  }

  @override
  Future<String> placeShoppingListOrder({
    required AppUser customer,
    required List<ShoppingListItem> items,
    required Map<String, Product> liveProductsById,
    required Map<String, Shop> liveShopsById,
    required String deliveryAreaId,
    required String deliveryAreaName,
    required String landmark,
    required String deliverySlot,
    required String contactPhone,
    required double deliveryFee,
    required PaymentMethod paymentMethod,
    int estimatedDeliveryMinutes = 45,
  }) async {
    final grouped = <String, List<ShoppingListItem>>{};
    for (final item in items) {
      final sid = item.shopId.trim().isNotEmpty
          ? item.shopId.trim()
          : 'shop-1';
      grouped.putIfAbsent(sid, () => <ShoppingListItem>[]).add(item);
    }

    final createdIds = <String>[];
    var idx = 0;
    for (final entry in grouped.entries) {
      final primaryShopId = entry.key;
      final primaryShop = liveShopsById[primaryShopId];
      final orderItems = entry.value.map((i) {
        final p = liveProductsById[i.productId];
        return OrderItem(
          productId: i.productId,
          productName: p?.name ?? i.productName,
          productNameHi: p?.nameHi ?? i.productNameHi,
          brand: p?.brand ?? i.brand,
          unitLabel: p?.formattedPack ?? i.unitLabel,
          quantity: i.quantity,
          unitPrice: p?.price ?? i.unitPrice,
          mrp: p?.effectiveMrp ?? i.effectiveMrp,
          imageUrl: p?.imageUrl ?? i.imageUrl,
        );
      }).toList();
      final subtotal = orderItems.fold<double>(0, (s, i) => s + i.lineTotal);
      final savings = orderItems.fold<double>(0, (s, i) => s + i.lineSavings);
      final orderFee = idx == 0 ? deliveryFee : 0.0;
      final total = subtotal + orderFee;
      final id = 'ord-${_orders.length + 1}';
      _orders.insert(
        0,
        BazaarOrder(
          orderId: id,
          customerUid: customer.uid,
          customerName: customer.displayName,
          customerPhone: contactPhone,
          shopId: primaryShopId,
          shopName: primaryShop?.name ??
              (entry.value.first.shopName.isNotEmpty
                  ? entry.value.first.shopName
                  : 'Home Delivery'),
          deliveryAreaId: deliveryAreaId,
          deliveryAreaName: deliveryAreaName,
          deliveryAddress: landmark,
          landmark: landmark,
          deliverySlot: deliverySlot,
          deliveryNote: 'Slot: $deliverySlot',
          items: orderItems,
          subtotalAmount: subtotal,
          totalSavings: savings,
          deliveryFee: orderFee,
          totalAmount: total,
          status: OrderStatus.pending,
          paymentMethod: paymentMethod,
          paymentStatus: PaymentStatus.pending,
          estimatedDeliveryMinutes: estimatedDeliveryMinutes,
          statusHistory: [
            OrderStatusEvent(
              status: OrderStatus.pending,
              note: 'Order placed via Shopping List ($deliverySlot)',
              updatedByUid: customer.uid,
              at: DateTime.now(),
            ),
          ],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      _payments.insert(
        0,
        PaymentRecord(
          paymentId: id,
          orderId: id,
          customerUid: customer.uid,
          shopId: primaryShopId,
          amount: total,
          method: paymentMethod,
          status: PaymentStatus.pending,
          createdAt: DateTime.now(),
        ),
      );
      createdIds.add(id);
      idx++;
    }
    _emit();
    return createdIds.first;
  }

  @override
  Future<void> updateOrderStatus({
    required String actorUid,
    required UserRole actorRole,
    required BazaarOrder order,
    required OrderStatus nextStatus,
    String note = '',
  }) async {
    final idx = _orders.indexWhere((o) => o.orderId == order.orderId);
    if (idx >= 0) {
      _orders[idx] = _orders[idx].copyWith(
        status: nextStatus,
        paymentStatus: nextStatus == OrderStatus.delivered &&
                order.paymentMethod == PaymentMethod.cod
            ? PaymentStatus.paid
            : null,
        statusHistory: [
          ..._orders[idx].statusHistory,
          OrderStatusEvent(
            status: nextStatus,
            note: note,
            updatedByUid: actorUid,
            at: DateTime.now(),
          ),
        ],
      );
      _emit();
    }
  }

  @override
  Future<void> updatePaymentStatus({
    required String actorUid,
    required UserRole actorRole,
    required BazaarOrder order,
    required PaymentStatus nextPaymentStatus,
  }) async {
    final idx = _orders.indexWhere((o) => o.orderId == order.orderId);
    if (idx >= 0) {
      _orders[idx] = _orders[idx].copyWith(paymentStatus: nextPaymentStatus);
      _emit();
    }
  }

  @override
  Stream<List<BazaarOrder>> watchAvailableDeliveryOrders(
    List<String> assignedAreas,
  ) async* {
    final areaSet =
        assignedAreas.map((a) => a.trim().toLowerCase()).toSet();
    bool matches(BazaarOrder o) =>
        areaSet.contains(o.deliveryAreaId.trim().toLowerCase()) &&
        (o.deliveryBoyId == null || o.deliveryBoyId!.trim().isEmpty) &&
        (o.status == OrderStatus.pending || o.status == OrderStatus.confirmed);

    yield _orders.where(matches).toList();
    yield* _orderCtrl.stream.map((l) => l.where(matches).toList());
  }

  @override
  Stream<List<BazaarOrder>> watchMyDeliveries(String deliveryBoyId) async* {
    yield _orders.where((o) => o.deliveryBoyId == deliveryBoyId).toList();
    yield* _orderCtrl.stream.map(
      (l) => l.where((o) => o.deliveryBoyId == deliveryBoyId).toList(),
    );
  }

  @override
  Future<void> acceptDeliveryOrder({
    required AppUser deliveryBoy,
    required String orderId,
  }) async {
    final idx = _orders.indexWhere((o) => o.orderId == orderId);
    if (idx < 0) {
      throw StateError('Order not found');
    }
    final existing = _orders[idx];
    if ((existing.deliveryBoyId != null &&
            existing.deliveryBoyId!.trim().isNotEmpty) ||
        (existing.status != OrderStatus.pending &&
            existing.status != OrderStatus.confirmed)) {
      throw const OrderAlreadyAssignedException(
        'Yeh order kisi aur delivery boy ne accept kar liya hai',
      );
    }
    _orders[idx] = existing.copyWith(
      deliveryBoyId: deliveryBoy.uid,
      deliveryBoyName: deliveryBoy.displayName,
      deliveryBoyPhone: deliveryBoy.phone,
      status: OrderStatus.assigned,
      acceptedAt: DateTime.now(),
      statusHistory: [
        ...existing.statusHistory,
        OrderStatusEvent(
          status: OrderStatus.assigned,
          note: 'Accepted by ${deliveryBoy.displayName}',
          updatedByUid: deliveryBoy.uid,
          at: DateTime.now(),
        ),
      ],
    );
    _emit();
  }

  @override
  Future<void> updateDeliveryOrderProgress({
    required AppUser deliveryBoy,
    required BazaarOrder order,
    required OrderStatus nextStatus,
    bool paymentCollected = false,
  }) async {
    final idx = _orders.indexWhere((o) => o.orderId == order.orderId);
    if (idx < 0) return;
    _orders[idx] = _orders[idx].copyWith(
      status: nextStatus,
      paymentStatus: nextStatus == OrderStatus.delivered && paymentCollected
          ? PaymentStatus.paid
          : null,
      deliveredAt: nextStatus == OrderStatus.delivered ? DateTime.now() : null,
      statusHistory: [
        ..._orders[idx].statusHistory,
        OrderStatusEvent(
          status: nextStatus,
          note: nextStatus == OrderStatus.delivered
              ? 'Delivered by ${deliveryBoy.displayName}'
              : 'Out for delivery',
          updatedByUid: deliveryBoy.uid,
          at: DateTime.now(),
        ),
      ],
    );
    _emit();
  }

  @override
  Future<void> assignDeliveryBoyByAdmin({
    required AppUser actor,
    required BazaarOrder order,
    required AppUser deliveryBoy,
  }) async {
    final idx = _orders.indexWhere((o) => o.orderId == order.orderId);
    if (idx < 0) return;
    _orders[idx] = _orders[idx].copyWith(
      deliveryBoyId: deliveryBoy.uid,
      deliveryBoyName: deliveryBoy.displayName,
      deliveryBoyPhone: deliveryBoy.phone,
      status: OrderStatus.assigned,
      acceptedAt: DateTime.now(),
      statusHistory: [
        ..._orders[idx].statusHistory,
        OrderStatusEvent(
          status: OrderStatus.assigned,
          note: 'Assigned to ${deliveryBoy.displayName} by ${actor.displayName}',
          updatedByUid: actor.uid,
          at: DateTime.now(),
        ),
      ],
    );
    _emit();
  }

  @override
  Future<void> submitUpiPaymentReference({
    required String customerUid,
    required String orderId,
    required String upiTransactionRef,
  }) async {
    final refClean = upiTransactionRef.trim();
    if (refClean.length < 6) {
      throw ArgumentError('Invalid UTR');
    }
    final idx = _orders.indexWhere((o) => o.orderId == orderId);
    if (idx < 0) return;
    _orders[idx] = _orders[idx].copyWith(
      upiTransactionRef: refClean,
      paymentStatus: PaymentStatus.submitted,
    );
    _emit();
  }
}

class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository([List<Review> initial = const <Review>[]])
      : _reviews = List<Review>.from(initial);

  final List<Review> _reviews;
  final _ctrl = StreamController<List<Review>>.broadcast();

  void _emit() => _ctrl.add(List<Review>.from(_reviews));

  @override
  Stream<List<Review>> watchPublicReviews() async* {
    yield _reviews.where((r) => r.isVisible).toList();
    yield* _ctrl.stream.map((l) => l.where((r) => r.isVisible).toList());
  }

  @override
  Stream<List<Review>> watchPublicShopReviews(String shopId) async* {
    yield _reviews
        .where((r) => r.shopId == shopId && r.isVisible)
        .toList();
    yield* _ctrl.stream.map(
      (l) => l.where((r) => r.shopId == shopId && r.isVisible).toList(),
    );
  }

  @override
  Stream<List<Review>> watchAllReviews() async* {
    yield List<Review>.from(_reviews);
    yield* _ctrl.stream;
  }

  @override
  Future<void> submitReview({
    required AppUser customer,
    required Shop shop,
    Product? product,
    String? orderId,
    required int rating,
    required String comment,
  }) async {
    _reviews.insert(
      0,
      Review(
        reviewId: 'rev-${_reviews.length + 1}',
        shopId: shop.shopId,
        shopName: shop.name,
        productId: product?.productId,
        productName: product?.name ?? '',
        orderId: orderId,
        customerUid: customer.uid,
        customerName: customer.displayName,
        rating: rating,
        comment: comment,
        createdAt: DateTime.now(),
      ),
    );
    _emit();
  }

  @override
  Future<void> replyToReview({
    required String sellerUid,
    required Review review,
    required String reply,
  }) async {
    final idx = _reviews.indexWhere((r) => r.reviewId == review.reviewId);
    if (idx >= 0) {
      final cur = _reviews[idx];
      _reviews[idx] = Review(
        reviewId: cur.reviewId,
        shopId: cur.shopId,
        shopName: cur.shopName,
        productId: cur.productId,
        productName: cur.productName,
        orderId: cur.orderId,
        customerUid: cur.customerUid,
        customerName: cur.customerName,
        rating: cur.rating,
        comment: cur.comment,
        sellerReply: reply,
        isVisible: cur.isVisible,
        createdAt: cur.createdAt,
      );
      _emit();
    }
  }

  @override
  Future<void> moderateReview({
    required String adminUid,
    required Review review,
    required bool isVisible,
  }) async {
    final idx = _reviews.indexWhere((r) => r.reviewId == review.reviewId);
    if (idx >= 0) {
      final cur = _reviews[idx];
      _reviews[idx] = Review(
        reviewId: cur.reviewId,
        shopId: cur.shopId,
        shopName: cur.shopName,
        productId: cur.productId,
        productName: cur.productName,
        orderId: cur.orderId,
        customerUid: cur.customerUid,
        customerName: cur.customerName,
        rating: cur.rating,
        comment: cur.comment,
        sellerReply: cur.sellerReply,
        isVisible: isVisible,
        createdAt: cur.createdAt,
      );
      _emit();
    }
  }

  @override
  Future<void> deleteReview({
    required String adminUid,
    required Review review,
  }) async {
    _reviews.removeWhere((r) => r.reviewId == review.reviewId);
    _emit();
  }
}

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([List<AppNotification> initial = const <AppNotification>[]])
      : _items = List<AppNotification>.from(initial);

  final List<AppNotification> _items;
  final _ctrl = StreamController<List<AppNotification>>.broadcast();

  void _emit() => _ctrl.add(List<AppNotification>.from(_items));

  @override
  Stream<List<AppNotification>> watchUserNotifications({
    required String uid,
    required UserRole role,
    String? shopId,
  }) async* {
    yield List<AppNotification>.from(_items);
    yield* _ctrl.stream;
  }

  @override
  Stream<List<AppNotification>> watchAllNotifications() async* {
    yield List<AppNotification>.from(_items);
    yield* _ctrl.stream;
  }

  @override
  Future<void> sendNotification({
    required String senderAdminUid,
    required String recipientRole,
    String? recipientUid,
    String? shopId,
    required String title,
    required String body,
    String type = 'promo',
  }) async {
    _items.insert(
      0,
      AppNotification(
        notificationId: 'notif-${_items.length + 1}',
        recipientUid: recipientUid,
        recipientRole: recipientRole,
        shopId: shopId,
        title: title,
        body: body,
        type: type,
        createdAt: DateTime.now(),
      ),
    );
    _emit();
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    final idx =
        _items.indexWhere((n) => n.notificationId == notificationId);
    if (idx >= 0) {
      final cur = _items[idx];
      _items[idx] = AppNotification(
        notificationId: cur.notificationId,
        recipientUid: cur.recipientUid,
        recipientRole: cur.recipientRole,
        shopId: cur.shopId,
        title: cur.title,
        body: cur.body,
        type: cur.type,
        relatedId: cur.relatedId,
        isRead: true,
        createdAt: cur.createdAt,
      );
      _emit();
    }
  }
}

class FakeSupportTicketRepository implements SupportTicketRepository {
  FakeSupportTicketRepository([List<SupportTicket> initial = const <SupportTicket>[]])
      : _tickets = List<SupportTicket>.from(initial);

  final List<SupportTicket> _tickets;
  final _ctrl = StreamController<List<SupportTicket>>.broadcast();

  void _emit() => _ctrl.add(List<SupportTicket>.from(_tickets));

  @override
  Stream<List<SupportTicket>> watchUserTickets(String uid) async* {
    yield _tickets.where((t) => t.requesterUid == uid).toList();
    yield* _ctrl.stream
        .map((l) => l.where((t) => t.requesterUid == uid).toList());
  }

  @override
  Stream<List<SupportTicket>> watchAllTickets() async* {
    yield List<SupportTicket>.from(_tickets);
    yield* _ctrl.stream;
  }

  @override
  Future<String> createTicket({
    required AppUser user,
    required String subject,
    required String message,
    String category = 'general',
  }) async {
    final id = 'tkt-${_tickets.length + 1}';
    _tickets.insert(
      0,
      SupportTicket(
        ticketId: id,
        requesterUid: user.uid,
        requesterRole: user.role,
        requesterName: user.displayName,
        requesterPhone: user.phone,
        shopId: user.shopId,
        subject: subject,
        message: message,
        category: category,
        messages: [
          TicketMessage(
            senderUid: user.uid,
            senderRole: user.role.value,
            senderName: user.displayName,
            text: message,
            sentAt: DateTime.now(),
          ),
        ],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
    _emit();
    return id;
  }

  @override
  Future<void> addReply({
    required SupportTicket ticket,
    required AppUser sender,
    required String text,
    TicketStatus? nextStatus,
  }) async {
    final idx = _tickets.indexWhere((t) => t.ticketId == ticket.ticketId);
    if (idx >= 0) {
      final cur = _tickets[idx];
      _tickets[idx] = SupportTicket(
        ticketId: cur.ticketId,
        requesterUid: cur.requesterUid,
        requesterRole: cur.requesterRole,
        requesterName: cur.requesterName,
        requesterPhone: cur.requesterPhone,
        shopId: cur.shopId,
        subject: cur.subject,
        message: cur.message,
        category: cur.category,
        status: nextStatus ??
            (sender.role.isAdminLevel ? TicketStatus.inProgress : cur.status),
        adminReply: sender.role.isAdminLevel ? text : cur.adminReply,
        messages: [
          ...cur.messages,
          TicketMessage(
            senderUid: sender.uid,
            senderRole: sender.role.value,
            senderName: sender.displayName,
            text: text,
            sentAt: DateTime.now(),
          ),
        ],
        createdAt: cur.createdAt,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }

  @override
  Future<void> updateStatus({
    required String adminUid,
    required SupportTicket ticket,
    required TicketStatus status,
  }) async {
    final idx = _tickets.indexWhere((t) => t.ticketId == ticket.ticketId);
    if (idx >= 0) {
      final cur = _tickets[idx];
      _tickets[idx] = SupportTicket(
        ticketId: cur.ticketId,
        requesterUid: cur.requesterUid,
        requesterRole: cur.requesterRole,
        requesterName: cur.requesterName,
        requesterPhone: cur.requesterPhone,
        shopId: cur.shopId,
        subject: cur.subject,
        message: cur.message,
        category: cur.category,
        status: status,
        adminReply: cur.adminReply,
        messages: cur.messages,
        createdAt: cur.createdAt,
        updatedAt: DateTime.now(),
      );
      _emit();
    }
  }
}

class FakeAiListingRepository implements AiListingRepository {
  FakeAiListingRepository({
    List<ProductImportJob> initialJobs = const <ProductImportJob>[],
    Map<String, List<ProductImportItem>>? initialItemsByJob,
    List<ProductAuditLogEntry> initialLogs = const <ProductAuditLogEntry>[],
  })  : _jobs = List<ProductImportJob>.from(initialJobs),
        _itemsByJob = <String, List<ProductImportItem>>{
          if (initialItemsByJob != null)
            for (final e in initialItemsByJob.entries)
              e.key: List<ProductImportItem>.from(e.value),
        },
        _logs = List<ProductAuditLogEntry>.from(initialLogs);

  final List<ProductImportJob> _jobs;
  final Map<String, List<ProductImportItem>> _itemsByJob;
  final List<ProductAuditLogEntry> _logs;
  AiRuntimeConfigModel _config = const AiRuntimeConfigModel();

  final _jobsCtrl = StreamController<List<ProductImportJob>>.broadcast();
  final _itemsCtrl =
      StreamController<Map<String, List<ProductImportItem>>>.broadcast();
  final _logsCtrl = StreamController<List<ProductAuditLogEntry>>.broadcast();
  final _configCtrl = StreamController<AiRuntimeConfigModel>.broadcast();

  void _emit() {
    _jobsCtrl.add(List<ProductImportJob>.unmodifiable(_jobs));
    _itemsCtrl.add(Map<String, List<ProductImportItem>>.unmodifiable(_itemsByJob));
    _logsCtrl.add(List<ProductAuditLogEntry>.unmodifiable(_logs));
    _configCtrl.add(_config);
  }

  List<ProductImportItem> _allPendingItems() {
    return _itemsByJob.values
        .expand((l) => l)
        .where((i) => i.status == ImportJobStatus.pendingAdminReview)
        .toList();
  }

  @override
  Stream<List<ProductImportJob>> watchShopImportJobs(
    String shopId, {
    int limit = 25,
  }) async* {
    yield _jobs.where((j) => j.shopId == shopId).toList();
    await for (final list in _jobsCtrl.stream) {
      yield list.where((j) => j.shopId == shopId).toList();
    }
  }

  @override
  Stream<List<ProductImportJob>> watchAllImportJobs({int limit = 50}) async* {
    yield List<ProductImportJob>.unmodifiable(_jobs);
    yield* _jobsCtrl.stream;
  }

  @override
  Stream<List<ProductImportItem>> watchJobItems(
    String jobId, {
    int limit = 150,
  }) async* {
    yield List<ProductImportItem>.unmodifiable(
      _itemsByJob[jobId] ?? const <ProductImportItem>[],
    );
    await for (final map in _itemsCtrl.stream) {
      yield List<ProductImportItem>.unmodifiable(
        map[jobId] ?? const <ProductImportItem>[],
      );
    }
  }

  @override
  Stream<List<ProductImportItem>> watchAdminReviewQueue({
    int limit = 120,
  }) async* {
    yield _allPendingItems();
    await for (final _ in _itemsCtrl.stream) {
      yield _allPendingItems();
    }
  }

  @override
  Stream<List<ProductAuditLogEntry>> watchProductAuditLogs({
    String? shopId,
    String? jobId,
    int limit = 60,
  }) async* {
    yield List<ProductAuditLogEntry>.unmodifiable(_logs);
    yield* _logsCtrl.stream;
  }

  @override
  Stream<AiUsageQuotaModel?> watchShopQuota(String shopId) =>
      Stream<AiUsageQuotaModel?>.value(
        AiUsageQuotaModel(
          shopId: shopId,
          dayKey: '2026-12-25',
          jobsToday: _jobs.length,
          aiItemsToday: _itemsByJob.values.fold(0, (t, l) => t + l.length),
          enhancementsToday: 0,
          tokensUsedAllTime: 1200,
          estimatedCostUsdAllTime: 0.002,
        ),
      );

  @override
  Stream<AiRuntimeConfigModel> watchAiConfig() async* {
    yield _config;
    yield* _configCtrl.stream;
  }

  @override
  Stream<List<AiMonthlyUsageModel>> watchMonthlyUsage({int limit = 6}) =>
      Stream<List<AiMonthlyUsageModel>>.value(const [
        AiMonthlyUsageModel(
          monthKey: '2026-12',
          totalJobs: 1,
          totalTokens: 1200,
          totalCostUsd: 0.002,
          totalEnhancements: 1,
          lastModelUsed: 'gemini-helium',
        ),
      ]);

  @override
  Future<({String jobId, int totalItems, List<String> warnings})>
      createAndProcessImportJob({
    required String shopId,
    required List<AiUploadFileInput> files,
    String sellerNotes = '',
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(1.0);
    final jobId = 'job-${_jobs.length + 1}';
    _jobs.insert(
      0,
      ProductImportJob(
        jobId: jobId,
        sellerUid: 'seller-1',
        shopId: shopId,
        status: ImportJobStatus.draft,
        sourceType: 'csv',
        files: const [],
        totalItems: 1,
        draftCount: 1,
        confirmedCount: 0,
        approvedCount: 0,
        publishedCount: 0,
        rejectedCount: 0,
        needsCorrectionCount: 0,
        missingInfoCount: 0,
        duplicateAlertCount: 0,
        retryCount: 0,
        maxRetries: 3,
        errorMessage: '',
        aiModelUsed: 'gemini-helium',
        estimatedTokens: 320,
        estimatedCostUsd: 0.001,
        sellerNotes: sellerNotes,
        adminReviewNote: '',
      ),
    );
    _itemsByJob[jobId] = [
      ProductImportItem(
        itemId: 'item-1',
        jobId: jobId,
        sellerUid: 'seller-1',
        shopId: shopId,
        status: ImportJobStatus.draft,
        name: 'Sharbati Atta',
        nameHi: 'शरबती आटा',
        brand: 'Aashirvaad',
        categoryId: 'cat-1',
        suggestedCategoryName: 'Grocery',
        categoryConfidence: 0.92,
        price: 245,
        mrp: 280,
        discountPercent: 13,
        quantity: 5,
        unit: 'kg',
        availableStockCount: 20,
        stockStatus: StockStatus.inStock,
        description: 'Whole wheat chapati flour.',
        comparisonKey: 'aashirvaad_sharbati-atta_5_kg',
        originalImagePaths: const [],
        originalImageUrls: const [],
        enhancedImagePath: '',
        enhancedImageUrl: '',
        selectedImageMode: 'original',
        imageEnhancementStatus: 'none',
        imageMatchConfidence: 0,
        imageWidth: 0,
        imageHeight: 0,
        imageSizeBytes: 0,
        missingFields: const ['image'],
        validationErrors: const [],
        duplicateCandidates: const [],
        sellerConfirmed: false,
        adminApproved: false,
        adminNote: '',
        publishedProductId: '',
      ),
    ];
    _emit();
    return (jobId: jobId, totalItems: 1, warnings: const <String>[]);
  }

  @override
  Future<({String jobId, int totalItems, List<String> warnings})>
      retryFailedImportJob({
    required String jobId,
    bool enhanceImages = true,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  }) async {
    return (jobId: jobId, totalItems: 1, warnings: const <String>[]);
  }

  @override
  Future<({String enhancedImageUrl, bool usedAiBgRemoval, List<String> warnings})>
      enhanceImportItemImage({
    required String jobId,
    required String itemId,
    bool whiteBackground = true,
    bool useAiBackgroundRemoval = false,
  }) async {
    return (
      enhancedImageUrl: 'https://example.com/enhanced.webp',
      usedAiBgRemoval: useAiBackgroundRemoval,
      warnings: const <String>[],
    );
  }

  @override
  Future<SellerAiChatTurnResult> sendSellerAiChat({
    required String message,
    bool createDraftJob = false,
    List<AiUploadFileInput> images = const <AiUploadFileInput>[],
  }) async {
    return SellerAiChatTurnResult(
      replyEn: 'Prepared draft for "$message".',
      replyHi: '"$message" के लिए ड्राफ़्ट तैयार है।',
      createdJobId: createDraftJob ? 'job-chat-1' : null,
      extractedCount: 1,
      suggestedNames: const ['Amul Gold Milk'],
    );
  }

  @override
  Future<void> updateDraftItem({
    required String sellerUid,
    required ProductImportItem item,
    required ProductImportItem previous,
  }) async {
    final list = _itemsByJob[item.jobId];
    if (list == null) return;
    final idx = list.indexWhere((e) => e.itemId == item.itemId);
    if (idx >= 0) {
      list[idx] = item;
      _emit();
    }
  }

  @override
  Future<void> archiveImportJob({
    required String sellerUid,
    required ProductImportJob job,
  }) async {}

  @override
  Future<({int submittedCount, List<String> rejectedSummaries})>
      submitJobForReview({
    required String jobId,
    List<String>? itemIds,
  }) async {
    final list = _itemsByJob[jobId] ?? const <ProductImportItem>[];
    int count = 0;
    for (int i = 0; i < list.length; i++) {
      final it = list[i];
      if (itemIds == null || itemIds.contains(it.itemId)) {
        list[i] = it.copyWith(
          status: ImportJobStatus.pendingAdminReview,
          sellerConfirmed: true,
        );
        count++;
      }
    }
    _emit();
    return (submittedCount: count, rejectedSummaries: const <String>[]);
  }

  @override
  Future<({int processedCount, List<String> publishedProductIds})>
      adminReviewItems({
    required String jobId,
    required String action,
    required List<String> itemIds,
    String note = '',
  }) async {
    final list = _itemsByJob[jobId] ?? const <ProductImportItem>[];
    final nextStatus = switch (action) {
      'approve_and_publish' => ImportJobStatus.published,
      'approve_only' => ImportJobStatus.approved,
      'reject' => ImportJobStatus.rejected,
      _ => ImportJobStatus.needsCorrection,
    };
    int count = 0;
    final pubIds = <String>[];
    for (int i = 0; i < list.length; i++) {
      final it = list[i];
      if (itemIds.contains(it.itemId)) {
        list[i] = it.copyWith(status: nextStatus);
        count++;
        if (nextStatus == ImportJobStatus.published) {
          pubIds.add('prod-ai-${it.itemId}');
        }
      }
    }
    _logs.insert(
      0,
      ProductAuditLogEntry(
        logId: 'log-${_logs.length + 1}',
        jobId: jobId,
        shopId: list.isNotEmpty ? list.first.shopId : 'shop-1',
        actorUid: 'admin-1',
        actorRole: 'admin',
        action: 'admin_$action',
        fromStatus: 'PENDING_ADMIN_REVIEW',
        toStatus: nextStatus.value,
        details: 'Moderated $count item(s).',
        timestamp: DateTime.now(),
      ),
    );
    _emit();
    return (processedCount: count, publishedProductIds: pubIds);
  }

  @override
  Future<({int processedCount, List<String> publishedProductIds})>
      publishApprovedItems({
    required String jobId,
    List<String>? itemIds,
  }) async =>
      adminReviewItems(
        jobId: jobId,
        action: 'approve_and_publish',
        itemIds: itemIds ?? const <String>[],
      );

  @override
  Future<void> saveAiConfig(AiRuntimeConfigModel config) async {
    _config = config;
    _emit();
  }
}

class FakeSpotlightRepository implements SpotlightRepository {
  FakeSpotlightRepository([DailySpotlight? initial])
      : _current = initial ?? const DailySpotlight();

  DailySpotlight _current;
  final _controller = StreamController<DailySpotlight>.broadcast();

  @override
  Stream<DailySpotlight> watchDailySpotlight() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  Future<void> saveDailySpotlight({
    required String adminUid,
    required DailySpotlight spotlight,
  }) async {
    _current = spotlight;
    _controller.add(_current);
  }
}

class FakeBazaarFeedRepository implements BazaarFeedRepository {
  FakeBazaarFeedRepository([List<BazaarFeedItem> initial = const []])
      : _items = List<BazaarFeedItem>.from(initial);

  final List<BazaarFeedItem> _items;
  final _controller = StreamController<List<BazaarFeedItem>>.broadcast();

  void _emit() => _controller.add(List<BazaarFeedItem>.from(_items));

  List<BazaarFeedItem> _sortedByType(BazaarFeedType type, int limit) {
    final list = _items
        .where((item) => item.type == type && item.isPublished)
        .toList()
      ..sort((a, b) {
        final prio = b.priority.compareTo(a.priority);
        if (prio != 0) return prio;
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
    return list.take(limit).toList();
  }

  @override
  Stream<List<BazaarFeedItem>> watchPublishedFeedByType(
    BazaarFeedType type, {
    int limit = 25,
  }) async* {
    yield _sortedByType(type, limit);
    yield* _controller.stream.map((_) => _sortedByType(type, limit));
  }

  @override
  Stream<List<BazaarFeedItem>> watchAllFeedItems({int limit = 100}) async* {
    yield _items.take(limit).toList();
    yield* _controller.stream.map((_) => _items.take(limit).toList());
  }

  @override
  Future<String> saveFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
    required bool isNew,
  }) async {
    final id = item.feedId.trim().isEmpty
        ? 'feed-${_items.length + 1}'
        : item.feedId.trim();
    final saved = item.feedId.trim().isEmpty
        ? BazaarFeedItem(
            feedId: id,
            type: item.type,
            title: item.title,
            titleHi: item.titleHi,
            summary: item.summary,
            content: item.content,
            imageUrl: item.imageUrl,
            youtubeUrl: item.youtubeUrl,
            linkedShopId: item.linkedShopId,
            area: item.area,
            isPublished: item.isPublished,
            priority: item.priority,
            createdAt: item.createdAt,
            updatedAt: item.updatedAt,
          )
        : item;
    final idx = _items.indexWhere((e) => e.feedId == id);
    if (idx >= 0) {
      _items[idx] = saved;
    } else {
      _items.insert(0, saved);
    }
    _emit();
    return id;
  }

  @override
  Future<void> deleteFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
  }) async {
    _items.removeWhere((e) => e.feedId == item.feedId);
    _emit();
  }
}

class FakeUiControlsRepository implements UiControlsRepository {
  FakeUiControlsRepository([UiControlsConfig? initial])
      : _config = initial ?? UiControlsConfig.defaults();

  UiControlsConfig _config;
  int fetchCount = 0;

  @override
  Future<UiControlsConfig> fetchUiControls({
    bool forceRefresh = false,
    bool preferLiveFirestore = false,
  }) async {
    fetchCount++;
    return _config;
  }

  @override
  Future<UiControlsPublishResult> saveUiControls({
    required AppUser actor,
    required UiControlsConfig nextConfig,
    required UiControlsConfig previousConfig,
    List<String> changedKeys = const <String>[],
  }) async {
    if (!actor.isSuperAdmin) {
      throw const AuthActionException(
        'permission-denied',
        'Only Super Admin can publish UI & System Controls.',
      );
    }
    _config = nextConfig.copyWith(
      configVersion: previousConfig.configVersion + 1,
      updatedByUid: actor.uid,
      updatedAt: DateTime.now(),
    );
    return UiControlsPublishResult(
      config: _config,
      cdnModeEnabled: AppConfig.useCdnCatalog,
      publishedAt: DateTime.now(),
    );
  }

  @override
  Future<UiControlsPublishResult> resetToDefaults({
    required AppUser actor,
    required UiControlsConfig previousConfig,
  }) async {
    if (!actor.isSuperAdmin) {
      throw const AuthActionException(
        'permission-denied',
        'Only Super Admin can reset UI & System Controls.',
      );
    }
    _config = UiControlsConfig.defaults().copyWith(
      configVersion: previousConfig.configVersion + 1,
      updatedByUid: actor.uid,
      updatedAt: DateTime.now(),
    );
    return UiControlsPublishResult(
      config: _config,
      cdnModeEnabled: AppConfig.useCdnCatalog,
      publishedAt: DateTime.now(),
    );
  }
}

