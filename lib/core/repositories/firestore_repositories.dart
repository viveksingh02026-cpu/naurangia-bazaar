import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/utils/firestore_error_logger.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? AppConfig.getFirestore();

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');
  CollectionReference<Map<String, dynamic>> get _shops =>
      _firestore.collection('shops');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  @override
  User? get currentFirebaseUser => _auth.currentUser;

  @override
  Stream<AppUser?> watchUserProfile(String uid) {
    return _users.doc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      return AppUser.fromDocument(snap);
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'users/$uid',
        auth: _auth,
      );
    });
  }

  @override
  Future<AppUser?> fetchUserProfile(String uid) async {
    try {
      final snap = await _users.doc(uid).get();
      if (!snap.exists) return null;
      return AppUser.fromDocument(snap);
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'users/$uid',
        auth: _auth,
      );
    }
  }

  @override
  Future<AppUser?> ensureBootstrapAdminProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final existing = await fetchUserProfile(user.uid);
    if (existing != null) return existing;

    final email = (user.email ?? '').trim().toLowerCase();
    if (email == 'viveksingh02026@gmail.com' && user.emailVerified) {
      final adminUser = AppUser(
        uid: user.uid,
        email: email,
        displayName: (user.displayName ?? '').trim().isNotEmpty
            ? user.displayName!.trim()
            : 'Market Admin',
        phone: user.phoneNumber ?? '',
        role: UserRole.admin,
        shopId: null,
        isActive: true,
      );
      await _users.doc(user.uid).set(adminUser.toCreateFirestoreMap());
      return adminUser;
    }
    return null;
  }

  @override
  Future<AppUser?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null) return null;
      return await ensureBootstrapAdminProfile();
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    }
  }

  @override
  Future<AppUser?> registerCustomerWithEmailAndPassword({
    required String email,
    required String password,
    required String displayName,
    String phone = '',
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final cleanName = displayName.trim();
    if (normalizedEmail == 'viveksingh02026@gmail.com') {
      throw const AuthActionException(
        'reserved-email',
        'Please sign in with Google for the admin account.',
      );
    }
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) return null;
      if (cleanName.isNotEmpty) {
        await user.updateDisplayName(cleanName);
      }
      final customerUser = AppUser(
        uid: user.uid,
        email: normalizedEmail,
        displayName:
            cleanName.isNotEmpty ? cleanName : normalizedEmail.split('@').first,
        phone: phone.trim(),
        role: UserRole.customer,
        shopId: null,
        isActive: true,
      );
      await _users.doc(user.uid).set(customerUser.toCreateFirestoreMap());
      return customerUser;
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    } catch (err) {
      if (err is AuthActionException) rethrow;
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.create,
        'users',
        auth: _auth,
      );
    }
  }

  @override
  Future<AppUser?> signInWithGoogle({bool createCustomerIfMissing = true}) async {
    try {
      final provider = GoogleAuthProvider()
        ..setCustomParameters(
          const <String, String>{'prompt': 'select_account'},
        );
      final credential = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);
      final user = credential.user;
      if (user == null) return null;

      final existing = await ensureBootstrapAdminProfile();
      if (existing != null || !createCustomerIfMissing) {
        return existing;
      }

      final normalizedEmail = (user.email ?? '').trim().toLowerCase();
      if (normalizedEmail.isEmpty ||
          normalizedEmail == 'viveksingh02026@gmail.com') {
        return null;
      }

      final cleanName = (user.displayName ?? '').trim();
      final customerUser = AppUser(
        uid: user.uid,
        email: normalizedEmail,
        displayName:
            cleanName.isNotEmpty ? cleanName : normalizedEmail.split('@').first,
        phone: (user.phoneNumber ?? '').trim(),
        role: UserRole.customer,
        shopId: null,
        isActive: true,
      );
      await _users.doc(user.uid).set(customerUser.toCreateFirestoreMap());
      return customerUser;
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw const AuthActionException(
        'not-authenticated',
        'Please sign in again before changing your password.',
      );
    }
    try {
      final cred = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<AppUser> createSellerAccount({
    required String adminUid,
    required String email,
    required String password,
    required String displayName,
    required String phone,
    required String shopId,
  }) async {
    if (shopId.trim().isEmpty) {
      throw const AuthActionException(
        'invalid-shop',
        'Every seller must be assigned to a verified shop.',
      );
    }
    try {
      final secondaryApp = await AppConfig.getSecondaryProvisioningApp();
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final sellerUid = cred.user?.uid;
      if (sellerUid == null || sellerUid.isEmpty) {
        throw const AuthActionException(
          'create-failed',
          'Could not obtain seller account ID.',
        );
      }
      await cred.user?.updateDisplayName(displayName.trim());
      await secondaryAuth.signOut();

      final sellerUser = AppUser(
        uid: sellerUid,
        email: email.trim(),
        displayName: displayName.trim(),
        phone: phone.trim(),
        role: UserRole.seller,
        shopId: shopId.trim(),
        isActive: true,
      );

      final shopSnap = await _shops.doc(shopId.trim()).get();
      final priorSellerUid = (shopSnap.data()?['sellerUid'] as String?)?.trim();

      final batch = _firestore.batch();
      if (priorSellerUid != null &&
          priorSellerUid.isNotEmpty &&
          priorSellerUid != sellerUid) {
        batch.update(_users.doc(priorSellerUid), <String, dynamic>{
          'isActive': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      batch.set(_users.doc(sellerUid), sellerUser.toCreateFirestoreMap());
      batch.update(_shops.doc(shopId.trim()), <String, dynamic>{
        'sellerUid': sellerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'seller_create',
          entityType: 'user',
          entityId: sellerUid,
          shopId: shopId.trim(),
          summary: 'Created seller account $sellerUid for shop $shopId',
          newValue: 'shopId=$shopId',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      return sellerUser;
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    } catch (err) {
      if (err is AuthActionException) rethrow;
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'users',
        auth: _auth,
      );
    }
  }

  @override
  Stream<List<AppUser>> watchAllUsers() {
    return _users
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(AppUser.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'users',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> updateSellerStatus({
    required String adminUid,
    required String targetUid,
    required bool isActive,
    String? reassignShopId,
  }) async {
    try {
      final normalizedShopId = reassignShopId?.trim();
      final hasReassignShop =
          normalizedShopId != null && normalizedShopId.isNotEmpty;
      final batch = _firestore.batch();
      final updates = <String, dynamic>{
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (hasReassignShop) {
        final shopSnap = await _shops.doc(normalizedShopId).get();
        final priorSellerUid =
            (shopSnap.data()?['sellerUid'] as String?)?.trim();
        if (priorSellerUid != null &&
            priorSellerUid.isNotEmpty &&
            priorSellerUid != targetUid) {
          batch.update(_users.doc(priorSellerUid), <String, dynamic>{
            'isActive': false,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        updates['shopId'] = normalizedShopId;
        batch.update(_shops.doc(normalizedShopId), <String, dynamic>{
          'sellerUid': targetUid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      batch.update(_users.doc(targetUid), updates);

      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'seller_status',
          entityType: 'user',
          entityId: targetUid,
          shopId: hasReassignShop ? normalizedShopId : null,
          summary: isActive
              ? 'Activated seller account $targetUid'
              : 'Suspended seller account $targetUid',
          newValue: 'isActive=$isActive',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'users/$targetUid',
        auth: _auth,
      );
    }
  }

  @visibleForTesting
  static String mapFirebaseAuthError(FirebaseAuthException e) =>
      _friendlyAuthError(e);

  static String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Invalid email or password. Please check your credentials.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact the market admin.';
      case 'email-already-in-use':
        return 'An account already exists with this email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters long.';
      case 'operation-not-allowed':
        return 'Email/Password sign-in is not yet enabled in Authentication providers for this project.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a minute and try again.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Sign-in was cancelled.';
      case 'popup-blocked':
        return 'Sign-in popup was blocked by your browser. Please allow popups or open in a browser tab.';
      case 'unauthorized-domain':
        return 'This domain is not yet authorized for sign-in.';
      case 'requires-recent-login':
        return 'Please verify your current password to continue.';
      case 'invalid-cert-hash':
        return 'Android app signing certificate SHA-1 is not registered in Firebase for this build.';
      default:
        final msg = e.message ?? '';
        if (msg.contains('package certificate hash') ||
            msg.contains('INVALID_CERT_HASH')) {
          return 'Android app signing certificate SHA-1 does not match Firebase configuration. Use the official CI release APK or register your local keystore SHA-1.';
        }
        return msg.isNotEmpty ? msg : 'Authentication failed (${e.code}).';
    }
  }
}

class FirestoreShopRepository implements ShopRepository {
  FirestoreShopRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _shops =>
      _firestore.collection('shops');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<Shop>> watchPublicShops() {
    return _shops
        .where('isApproved', isEqualTo: true)
        .where('isActive', isEqualTo: true)
        .orderBy('name')
        .snapshots()
        .map((snap) => snap.docs.map(Shop.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'shops',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<Shop>> watchAllShops() {
    return _shops
        .orderBy('name')
        .snapshots()
        .map((snap) => snap.docs.map(Shop.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'shops',
        auth: _auth,
      );
    });
  }

  @override
  Stream<Shop?> watchShopById(String shopId) {
    return _shops.doc(shopId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return Shop.fromDocument(snap);
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'shops/$shopId',
        auth: _auth,
      );
    });
  }

  @override
  Future<String> createShop({
    required String adminUid,
    required Shop shop,
  }) async {
    try {
      final docRef = shop.shopId.trim().isEmpty
          ? _shops.doc()
          : _shops.doc(shop.shopId.trim());
      final toSave = Shop(
        shopId: docRef.id,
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

      final batch = _firestore.batch();
      batch.set(docRef, toSave.toCreateFirestoreMap());
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'shop_create',
          entityType: 'shop',
          entityId: docRef.id,
          shopId: docRef.id,
          summary: 'Created shop ${shop.name}',
          newValue: 'approved=${shop.isApproved}, active=${shop.isActive}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      return docRef.id;
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.create,
        'shops',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> updateShopByAdmin({
    required String adminUid,
    required Shop shop,
    required String action,
    required String summary,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(_shops.doc(shop.shopId), <String, dynamic>{
        'name': shop.name,
        'nameHi': shop.nameHi,
        'ownerName': shop.ownerName,
        'phone': shop.phone,
        'whatsapp': shop.whatsapp,
        'address': shop.address,
        'landmark': shop.landmark,
        'description': shop.description,
        'openingHours': shop.openingHours,
        'imageUrl': shop.imageUrl,
        'posterUrl': shop.posterUrl,
        'isOpen': shop.isOpen,
        'isApproved': shop.isApproved,
        'isActive': shop.isActive,
        'sellerUid': shop.sellerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final shopProducts = await _firestore
          .collection('products')
          .where('shopId', isEqualTo: shop.shopId)
          .get();
      for (final pDoc in shopProducts.docs) {
        batch.update(pDoc.reference, <String, dynamic>{
          'shopPublic': shop.isPubliclyVisible,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: action,
          entityType: 'shop',
          entityId: shop.shopId,
          shopId: shop.shopId,
          summary: summary,
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'shops/${shop.shopId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> updateShopBySeller({
    required String sellerUid,
    required Shop shop,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(_shops.doc(shop.shopId), shop.toSellerPermittedUpdateMap());
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: sellerUid,
          actorRole: UserRole.seller,
          action: 'shop_update',
          entityType: 'shop',
          entityId: shop.shopId,
          shopId: shop.shopId,
          summary: 'Seller updated shop profile (${shop.name})',
          newValue: 'isOpen=${shop.isOpen}, hours=${shop.openingHours}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'shops/${shop.shopId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> setShopApprovalAndActive({
    required String adminUid,
    required Shop shop,
    required bool isApproved,
    required bool isActive,
  }) async {
    final updated = shop.copyWith(isApproved: isApproved, isActive: isActive);
    await updateShopByAdmin(
      adminUid: adminUid,
      shop: updated,
      action: 'shop_status',
      summary:
          'Updated shop ${shop.name}: approved=$isApproved, active=$isActive',
    );
  }
}

class FirestoreCategoryRepository implements CategoryRepository {
  FirestoreCategoryRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _categories =>
      _firestore.collection('categories');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<MarketCategory>> watchActiveCategories() {
    return _categories
        .where('isActive', isEqualTo: true)
        .orderBy('sortOrder')
        .snapshots()
        .map((snap) => snap.docs.map(MarketCategory.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'categories',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<MarketCategory>> watchAllCategories() {
    return _categories
        .orderBy('sortOrder')
        .snapshots()
        .map((snap) => snap.docs.map(MarketCategory.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'categories',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> saveCategory({
    required String adminUid,
    required MarketCategory category,
    required bool isNew,
  }) async {
    try {
      final docRef = category.categoryId.trim().isEmpty
          ? _categories.doc()
          : _categories.doc(category.categoryId.trim());
      final toSave = MarketCategory(
        categoryId: docRef.id,
        nameEn: category.nameEn,
        nameHi: category.nameHi,
        iconKey: category.iconKey,
        sortOrder: category.sortOrder,
        isActive: category.isActive,
      );
      final batch = _firestore.batch();
      if (isNew) {
        batch.set(docRef, toSave.toCreateFirestoreMap());
      } else {
        batch.update(docRef, toSave.toUpdateFirestoreMap());
      }
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: isNew ? 'category_create' : 'category_update',
          entityType: 'category',
          entityId: docRef.id,
          summary:
              '${isNew ? "Created" : "Updated"} category ${category.nameEn}',
          newValue: 'active=${category.isActive}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'categories',
        auth: _auth,
      );
    }
  }
}

class FirestoreProductRepository implements ProductRepository {
  FirestoreProductRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _products =>
      _firestore.collection('products');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<Product>> watchPublicProducts() {
    return _products
        .where('isActive', isEqualTo: true)
        .where('isModeratedBlocked', isEqualTo: false)
        .where('shopPublic', isEqualTo: true)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Product.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'products',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<Product>> watchShopProducts(String shopId) {
    return _products
        .where('shopId', isEqualTo: shopId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Product.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'products(shopId=$shopId)',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<Product>> watchAllProducts() {
    return _products
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Product.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'products',
        auth: _auth,
      );
    });
  }

  @override
  Stream<Product?> watchProductById(String productId) {
    return _products.doc(productId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return Product.fromDocument(snap);
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'products/$productId',
        auth: _auth,
      );
    });
  }

  @override
  Future<String> saveProduct({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
    Product? previous,
  }) async {
    try {
      final isNew = previous == null;
      final docRef = product.productId.trim().isEmpty
          ? _products.doc()
          : _products.doc(product.productId.trim());
      final shopSnap = await _firestore
          .collection('shops')
          .doc(product.shopId)
          .get();
      final shopData = shopSnap.data();
      final shopPublic = shopData != null &&
          shopData['isApproved'] == true &&
          shopData['isActive'] == true;
      final toSave = Product(
        productId: docRef.id,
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
        isModeratedBlocked: product.isModeratedBlocked,
        shopPublic: shopPublic,
      );

      final batch = _firestore.batch();
      if (isNew) {
        batch.set(docRef, toSave.toCreateFirestoreMap());
      } else {
        batch.update(docRef, toSave.toUpdateFirestoreMap());
      }

      final logRef = _logs.doc();
      final action = isNew
          ? 'product_create'
          : (previous.price != toSave.price
              ? 'price_update'
              : (previous.stockStatus != toSave.stockStatus
                  ? 'stock_update'
                  : 'product_edit'));
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actorUid,
          actorRole: actorRole,
          action: action,
          entityType: 'product',
          entityId: docRef.id,
          shopId: toSave.shopId,
          productId: docRef.id,
          summary: isNew
              ? 'Added ${toSave.brand} ${toSave.name} (${toSave.formattedPack}) at ₹${toSave.price}'
              : 'Updated ${toSave.brand} ${toSave.name} (${toSave.formattedPack})',
          previousValue: isNew
              ? null
              : '₹${previous.price} | ${previous.stockStatus.value}',
          newValue: '₹${toSave.price} | ${toSave.stockStatus.value}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      return docRef.id;
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'products',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> quickUpdatePriceAndStock({
    required String actorUid,
    required UserRole actorRole,
    required Product previous,
    required double newPrice,
    required StockStatus newStockStatus,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(_products.doc(previous.productId), <String, dynamic>{
        'price': newPrice,
        'stockStatus': newStockStatus.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final priceChanged = previous.price != newPrice;
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actorUid,
          actorRole: actorRole,
          action: priceChanged ? 'price_update' : 'stock_update',
          entityType: 'product',
          entityId: previous.productId,
          shopId: previous.shopId,
          productId: previous.productId,
          summary:
              '${previous.brand} ${previous.name} (${previous.formattedPack}): ₹${previous.price} → ₹$newPrice, ${newStockStatus.value}',
          previousValue: '₹${previous.price} | ${previous.stockStatus.value}',
          newValue: '₹$newPrice | ${newStockStatus.value}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'products/${previous.productId}',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> moderateProduct({
    required String adminUid,
    required Product product,
    required bool isActive,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(_products.doc(product.productId), <String, dynamic>{
        'isActive': isActive,
        'isModeratedBlocked': !isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'product_moderate',
          entityType: 'product',
          entityId: product.productId,
          shopId: product.shopId,
          productId: product.productId,
          summary:
              '${isActive ? "Approved/Enabled" : "Disabled"} product ${product.name}',
          previousValue: 'isActive=${product.isActive}',
          newValue: 'isActive=$isActive',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'products/${product.productId}',
        auth: _auth,
      );
    }
  }
}

class FirestoreSettingsRepository implements SettingsRepository {
  FirestoreSettingsRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>> get _publicDoc =>
      _firestore.collection('settings').doc('public');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<AppSettings> watchPublicSettings() {
    return _publicDoc.snapshots().map((snap) {
      if (!snap.exists) return const AppSettings();
      return AppSettings.fromDocument(snap);
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'settings/public',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> updateSettings({
    required String adminUid,
    required AppSettings settings,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.set(_publicDoc, settings.toFirestoreMap(), SetOptions(merge: true));
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'settings_update',
          entityType: 'settings',
          entityId: 'public',
          summary: 'Updated marketplace settings',
          newValue: 'maintenanceMode=${settings.maintenanceMode}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'settings/public',
        auth: _auth,
      );
    }
  }
}

class FirestoreAuditLogRepository implements AuditLogRepository {
  FirestoreAuditLogRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<AuditLog>> watchAllAuditLogs({int limit = 150}) {
    return _logs
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(AuditLog.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'auditLogs',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<AuditLog>> watchShopAuditLogs(String shopId, {int limit = 100}) {
    return _logs
        .where('shopId', isEqualTo: shopId)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(AuditLog.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'auditLogs(shopId=$shopId)',
        auth: _auth,
      );
    });
  }
}

class FirestoreBasketRepository implements BasketRepository {
  FirestoreBasketRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _basketCol(String uid) =>
      _firestore.collection('users').doc(uid).collection('basket');

  @override
  Stream<List<BasketItem>> watchBasket(String uid) {
    return _basketCol(uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(BasketItem.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'users/$uid/basket',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> addOrIncrementItem({
    required String uid,
    required Product product,
    required Shop? shop,
    int quantityDelta = 1,
  }) async {
    final docRef = _basketCol(uid).doc(product.productId);
    try {
      final snap = await docRef.get();
      if (snap.exists) {
        final existingQty =
            (snap.data()?['quantityCount'] as num?)?.toInt() ?? 1;
        final nextQty = (existingQty + quantityDelta).clamp(1, 999);
        await docRef.update(<String, dynamic>{
          'quantityCount': nextQty,
          'isChecked': false,
          'productName': product.name.trim(),
          'productNameHi': product.nameHi.trim(),
          'brand': product.brand.trim(),
          'shopName': (shop?.name ?? '').trim(),
          'shopNameHi': (shop?.nameHi ?? '').trim(),
          'unitLabel': product.formattedPack.trim(),
          'savedPrice': product.price,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        final item = BasketItem(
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
        );
        await docRef.set(item.toCreateFirestoreMap());
      }
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'users/$uid/basket/${product.productId}',
        auth: _auth,
      );
    }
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
    try {
      await _basketCol(uid).doc(productId).update(<String, dynamic>{
        'quantityCount': quantityCount.clamp(1, 999),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'users/$uid/basket/$productId',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> toggleChecked({
    required String uid,
    required String productId,
    required bool isChecked,
  }) async {
    try {
      await _basketCol(uid).doc(productId).update(<String, dynamic>{
        'isChecked': isChecked,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'users/$uid/basket/$productId',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> setNote({
    required String uid,
    required String productId,
    required String note,
  }) async {
    final trimmed = note.trim();
    final bounded = trimmed.length > 120 ? trimmed.substring(0, 120) : trimmed;
    try {
      await _basketCol(uid).doc(productId).update(<String, dynamic>{
        'note': bounded,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'users/$uid/basket/$productId',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> removeItem({
    required String uid,
    required String productId,
  }) async {
    try {
      await _basketCol(uid).doc(productId).delete();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'users/$uid/basket/$productId',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> clearItems({
    required String uid,
    required List<String> productIds,
  }) async {
    if (productIds.isEmpty) return;
    try {
      final batch = _firestore.batch();
      for (final id in productIds) {
        if (id.trim().isNotEmpty) {
          batch.delete(_basketCol(uid).doc(id.trim()));
        }
      }
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'users/$uid/basket',
        auth: _auth,
      );
    }
  }
}
