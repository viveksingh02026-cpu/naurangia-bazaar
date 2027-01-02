import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/services/media_sync_service.dart';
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
  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('notifications');

  String _resolveLoginEmail(String identifier) {
    final trimmed = identifier.trim();
    if (trimmed.contains('@')) {
      return trimmed.toLowerCase();
    }
    if (AppConfig.isValidMobile10(trimmed)) {
      return AppConfig.mobileAuthEmail(trimmed);
    }
    return trimmed;
  }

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
    if (email == AppConfig.superAdminEmail && user.emailVerified) {
      final adminUser = AppUser(
        uid: user.uid,
        email: email,
        displayName: (user.displayName ?? '').trim().isNotEmpty
            ? user.displayName!.trim()
            : 'Market Super Admin',
        phone: user.phoneNumber ?? '',
        role: UserRole.superAdmin,
        shopId: null,
        isActive: true,
        verificationStatus: VerificationStatus.approved,
      );
      await _users.doc(user.uid).set(adminUser.toCreateFirestoreMap());
      return adminUser;
    }
    return null;
  }

  String? _bestProviderEmail(User user, {String? extraEmail}) {
    final top = (user.email ?? '').trim().toLowerCase();
    if (top.isNotEmpty) return top;
    for (final p in user.providerData) {
      final pe = (p.email ?? '').trim().toLowerCase();
      if (pe.isNotEmpty) return pe;
    }
    final extra = (extraEmail ?? '').trim().toLowerCase();
    if (extra.isNotEmpty) return extra;
    return null;
  }

  String _bestDisplayNameForAuthUser(
    User user, {
    String? extraName,
    String? fallbackEmail,
  }) {
    final top = (user.displayName ?? '').trim();
    if (top.isNotEmpty) return top;
    for (final p in user.providerData) {
      final pn = (p.displayName ?? '').trim();
      if (pn.isNotEmpty) return pn;
    }
    final extra = (extraName ?? '').trim();
    if (extra.isNotEmpty) return extra;
    final email = (fallbackEmail ?? '').trim();
    if (email.contains('@') && !email.endsWith('@user.naurangiabazaar.in')) {
      return email.split('@').first;
    }
    return 'Naurangia Customer';
  }

  Future<AppUser?> _createApprovedCustomerProfileIfAllowed(
    User user, {
    String? extraEmail,
    String? extraName,
    bool allowSyntheticUidEmail = false,
  }) async {
    final tokenEmail = (user.email ?? '').trim().toLowerCase();
    final providerEmail =
        _bestProviderEmail(user, extraEmail: extraEmail) ?? '';
    if (tokenEmail == AppConfig.superAdminEmail ||
        providerEmail == AppConfig.superAdminEmail ||
        tokenEmail.endsWith('@user.naurangiabazaar.in')) {
      return null;
    }
    final String effectiveEmail;
    if (tokenEmail.isNotEmpty) {
      effectiveEmail = tokenEmail;
    } else if (allowSyntheticUidEmail && !user.isAnonymous) {
      // Multi-account linking in Firebase Auth can leave top-level token email empty
      // for Google OAuth sign-ins; bind strictly to uid synthetic email for rules check.
      effectiveEmail = '${user.uid.toLowerCase()}@user.naurangiabazaar.in';
    } else {
      return null;
    }

    final customerUser = AppUser(
      uid: user.uid,
      email: effectiveEmail,
      displayName: _bestDisplayNameForAuthUser(
        user,
        extraName: extraName,
        fallbackEmail: providerEmail,
      ),
      phone: (user.phoneNumber ?? '').trim(),
      role: UserRole.customer,
      shopId: null,
      isActive: true,
      verificationStatus: VerificationStatus.approved,
    );
    await _users.doc(user.uid).set(customerUser.toCreateFirestoreMap());
    return customerUser;
  }

  @override
  Future<AppUser?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final resolvedEmail = _resolveLoginEmail(email);
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: resolvedEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) return null;
      final existing = await ensureBootstrapAdminProfile();
      if (existing != null) return existing;
      return await _createApprovedCustomerProfileIfAllowed(user);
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
    String areaId = 'naurangia',
    String areaName = 'Naurangia',
  }) async {
    final normalizedPhone = AppConfig.normalizeMobile10(phone);
    final rawEmail = email.trim().toLowerCase();
    final effectiveEmail = rawEmail.isNotEmpty
        ? rawEmail
        : (AppConfig.isValidMobile10(normalizedPhone)
            ? AppConfig.mobileAuthEmail(normalizedPhone)
            : '');
    final cleanName = displayName.trim();
    if (effectiveEmail == AppConfig.superAdminEmail) {
      throw const AuthActionException(
        'reserved-email',
        'Please sign in with Google for the admin account.',
      );
    }
    if (effectiveEmail.isEmpty || !effectiveEmail.contains('@')) {
      throw const AuthActionException(
        'invalid-email',
        'Please provide a valid 10-digit mobile number or email address.',
      );
    }
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: effectiveEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) return null;
      if (cleanName.isNotEmpty) {
        await user.updateDisplayName(cleanName);
      }
      final customerUser = AppUser(
        uid: user.uid,
        email: effectiveEmail,
        displayName:
            cleanName.isNotEmpty ? cleanName : effectiveEmail.split('@').first,
        phone: normalizedPhone.isNotEmpty ? normalizedPhone : phone.trim(),
        role: UserRole.customer,
        shopId: null,
        isActive: true,
        areaId: areaId.trim().isEmpty ? 'naurangia' : areaId.trim(),
        areaName: areaName.trim().isEmpty ? 'Naurangia' : areaName.trim(),
        verificationStatus: VerificationStatus.approved,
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
    final rawEmail = email.trim().toLowerCase();
    final effectiveEmail = rawEmail.isNotEmpty
        ? rawEmail
        : AppConfig.mobileAuthEmail(normalizedPhone);
    if (effectiveEmail == AppConfig.superAdminEmail) {
      throw const AuthActionException(
        'reserved-email',
        'Admin email cannot be used for seller registration.',
      );
    }
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: effectiveEmail,
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthActionException(
          'register-failed',
          'Could not create seller authentication account.',
        );
      }
      await user.updateDisplayName(ownerName.trim());

      final shopRef = _shops.doc();
      final shopId = shopRef.id;
      final sellerUser = AppUser(
        uid: user.uid,
        email: effectiveEmail,
        displayName: ownerName.trim(),
        phone: normalizedPhone.isNotEmpty ? normalizedPhone : phone.trim(),
        role: UserRole.seller,
        shopId: shopId,
        requestedShopId: shopId,
        isActive: true,
        areaId: areaId.trim().isEmpty ? 'naurangia' : areaId.trim(),
        areaName: areaName.trim().isEmpty ? 'Naurangia' : areaName.trim(),
        verificationStatus: VerificationStatus.pending,
      );
      final pendingShop = Shop(
        shopId: shopId,
        name: shopName.trim(),
        ownerName: ownerName.trim(),
        phone: normalizedPhone.isNotEmpty ? normalizedPhone : phone.trim(),
        whatsapp: normalizedPhone.isNotEmpty ? normalizedPhone : phone.trim(),
        address: shopAddress.trim(),
        imageUrl: shopPhotoUrl.trim(),
        isOpen: true,
        isApproved: false,
        isActive: true,
        sellerUid: user.uid,
        areaId: sellerUser.areaId,
        areaName: sellerUser.areaName,
        categoryId: categoryId.trim(),
        categoryName: categoryName.trim(),
        verificationStatus: VerificationStatus.pending,
        verificationDocs: verificationDocs,
      );

      final batch = _firestore.batch();
      batch.set(_users.doc(user.uid), sellerUser.toCreateFirestoreMap());
      batch.set(shopRef, pendingShop.toSellerApplicationCreateMap());
      batch.set(
        shopRef.collection('private').doc('verification'),
        ShopVerificationInfo(
          shopId: shopId,
          sellerUid: user.uid,
          verificationDocs: verificationDocs,
          rejectionReason: '',
        ).toCreateFirestoreMap(),
      );

      final notifRef = _notifications.doc();
      batch.set(
        notifRef,
        AppNotification(
          notificationId: notifRef.id,
          recipientRole: 'admin',
          shopId: shopId,
          title: 'New Seller Registration: ${shopName.trim()}',
          body: '${ownerName.trim()} (${sellerUser.areaName}) submitted shop details for approval.',
          type: 'approval',
          relatedId: shopId,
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
        FirestoreOperationType.create,
        'shops',
        auth: _auth,
      );
    }
  }

  @override
  Future<PhoneOtpChallenge> sendPhoneOtp({required String phone10}) async {
    final normalized = AppConfig.normalizeMobile10(phone10);
    if (!AppConfig.isValidMobile10(normalized)) {
      throw const AuthActionException(
        'invalid-phone-number',
        'Enter a valid 10-digit Indian mobile number.',
      );
    }
    final e164 = '+91$normalized';
    try {
      if (kIsWeb) {
        final confirmation = await _auth.signInWithPhoneNumber(e164);
        return PhoneOtpChallenge(webConfirmationResult: confirmation);
      }

      final completer = Completer<PhoneOtpChallenge>();
      await _auth.verifyPhoneNumber(
        phoneNumber: e164,
        verificationCompleted: (PhoneAuthCredential credential) async {
          if (!completer.isCompleted) {
            await _auth.signInWithCredential(credential);
            completer.complete(const PhoneOtpChallenge(verificationId: ''));
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!completer.isCompleted) {
            completer.completeError(
              AuthActionException(e.code, _friendlyAuthError(e)),
            );
          }
        },
        codeSent: (String verificationId, int? resendToken) {
          if (!completer.isCompleted) {
            completer.complete(
              PhoneOtpChallenge(verificationId: verificationId),
            );
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          if (!completer.isCompleted) {
            completer.complete(
              PhoneOtpChallenge(verificationId: verificationId),
            );
          }
        },
      );
      return await completer.future;
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    }
  }

  @override
  Future<AppUser?> completePhoneOtpSignIn({
    required PhoneOtpChallenge challenge,
    required String smsCode,
    String displayName = '',
    String areaId = 'naurangia',
    String areaName = 'Naurangia',
  }) async {
    try {
      UserCredential credential;
      if (challenge.webConfirmationResult != null) {
        credential = await challenge.webConfirmationResult!.confirm(smsCode);
      } else {
        final vid = challenge.verificationId;
        if (vid == null || vid.isEmpty) {
          return await fetchUserProfile(_auth.currentUser?.uid ?? '');
        }
        final phoneCred = PhoneAuthProvider.credential(
          verificationId: vid,
          smsCode: smsCode.trim(),
        );
        credential = await _auth.signInWithCredential(phoneCred);
      }

      final user = credential.user;
      if (user == null) return null;
      final existing = await fetchUserProfile(user.uid);
      if (existing != null) return existing;

      final normalizedPhone = AppConfig.normalizeMobile10(
        user.phoneNumber ?? '',
      );
      final cleanName = displayName.trim().isNotEmpty
          ? displayName.trim()
          : (normalizedPhone.isNotEmpty
              ? 'Shopper $normalizedPhone'
              : 'Naurangia Shopper');
      final fallbackEmail = AppConfig.isValidMobile10(normalizedPhone)
          ? AppConfig.mobileAuthEmail(normalizedPhone)
          : '${user.uid}@user.naurangiabazaar.in';

      final customerUser = AppUser(
        uid: user.uid,
        email: (user.email ?? '').trim().isNotEmpty
            ? user.email!.trim().toLowerCase()
            : fallbackEmail,
        displayName: cleanName,
        phone: normalizedPhone,
        role: UserRole.customer,
        shopId: null,
        isActive: true,
        areaId: areaId.trim().isEmpty ? 'naurangia' : areaId.trim(),
        areaName: areaName.trim().isEmpty ? 'Naurangia' : areaName.trim(),
        verificationStatus: VerificationStatus.approved,
      );
      await _users.doc(user.uid).set(customerUser.toCreateFirestoreMap());
      return customerUser;
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String identifierOrEmail) async {
    final trimmed = identifierOrEmail.trim();
    if (!trimmed.contains('@')) {
      throw const AuthActionException(
        'mobile-reset-unsupported',
        'Password reset emails can only be sent to a registered email address. If you registered with mobile only, contact the Market Admin for assistance.',
      );
    }
    try {
      await _auth.sendPasswordResetEmail(email: trimmed.toLowerCase());
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    }
  }

  @override
  Future<AppUser?> signInWithGoogle({bool createCustomerIfMissing = true}) async {
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile')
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

      final profileMap = credential.additionalUserInfo?.profile;
      final extraEmail = profileMap?['email']?.toString();
      final extraName = profileMap?['name']?.toString();

      return await _createApprovedCustomerProfileIfAllowed(
        user,
        extraEmail: extraEmail,
        extraName: extraName,
        allowSyntheticUidEmail: true,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthActionException(e.code, _friendlyAuthError(e));
    }
  }

  @override
  Future<void> updateCustomerProfile({
    required String uid,
    required String displayName,
    required String phone,
    required String areaId,
    required String areaName,
  }) async {
    try {
      await _users.doc(uid).update(<String, dynamic>{
        'displayName': displayName.trim(),
        'phone': AppConfig.normalizeMobile10(phone).isNotEmpty
            ? AppConfig.normalizeMobile10(phone)
            : phone.trim(),
        'areaId': areaId.trim().isEmpty ? 'naurangia' : areaId.trim(),
        'areaName': areaName.trim().isEmpty ? 'Naurangia' : areaName.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'users/$uid',
        auth: _auth,
      );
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
  Future<void> deleteOwnAccount({String? currentPassword}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthActionException(
        'not-authenticated',
        'Please sign in before deleting your account.',
      );
    }

    final userDocRef = _users.doc(user.uid);
    final userSnap = await userDocRef.get();
    final data = userSnap.data();
    final role = (data?['role'] as String?)?.trim() ?? 'customer';
    final email = (data?['email'] as String?)?.trim().toLowerCase() ??
        (user.email ?? '').trim().toLowerCase();
    final hasAdminStatus = data != null && data.containsKey('adminStatus');

    if (role == 'admin' ||
        role == 'super_admin' ||
        hasAdminStatus ||
        email == AppConfig.superAdminEmail.toLowerCase()) {
      throw const AuthActionException(
        'admin-protected',
        'Admin and Staff accounts cannot be self-deleted inside the app. Please contact the Super Admin.',
      );
    }

    final hasPasswordProvider = user.providerData.any(
      (p) => p.providerId == 'password',
    );
    if (hasPasswordProvider) {
      if (currentPassword == null || currentPassword.isEmpty) {
        throw const AuthActionException(
          'password-required',
          'Please enter your current password to confirm permanent account deletion.',
        );
      }
      final authEmail = user.email?.trim() ?? '';
      if (authEmail.isEmpty) {
        throw const AuthActionException(
          'requires-recent-login',
          'Please sign out and sign in again before deleting your account.',
        );
      }
      try {
        final cred = EmailAuthProvider.credential(
          email: authEmail,
          password: currentPassword,
        );
        await user.reauthenticateWithCredential(cred);
      } on FirebaseAuthException catch (e) {
        throw AuthActionException(e.code, _friendlyAuthError(e));
      }
    } else {
      final lastSignIn = user.metadata.lastSignInTime;
      final isRecent = lastSignIn != null &&
          DateTime.now().toUtc().difference(lastSignIn.toUtc()) <=
              const Duration(minutes: 4);
      if (!isRecent) {
        throw const AuthActionException(
          'requires-recent-login',
          'For your security, please Sign Out and Sign In again, then immediately tap Delete Account.',
        );
      }
    }

    try {
      final basketSnap = await userDocRef.collection('basket').get();
      if (basketSnap.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in basketSnap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
      if (userSnap.exists) {
        await userDocRef.delete();
      }
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw const AuthActionException(
          'requires-recent-login',
          'For your security, please Sign Out and Sign In again, then immediately tap Delete Account.',
        );
      }
      throw AuthActionException(e.code, _friendlyAuthError(e));
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'users/${user.uid}',
        auth: _auth,
      );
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
    final resolvedEmail = _resolveLoginEmail(email);
    try {
      final secondaryApp = await AppConfig.getSecondaryProvisioningApp();
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: resolvedEmail,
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
        email: resolvedEmail,
        displayName: displayName.trim(),
        phone: phone.trim(),
        role: UserRole.seller,
        shopId: shopId.trim(),
        isActive: true,
        verificationStatus: VerificationStatus.approved,
      );

      final shopRef = _shops.doc(shopId.trim());
      final privateRef = shopRef.collection('private').doc('verification');
      final shopSnap = await shopRef.get();
      final privateSnap = await privateRef.get();
      final priorSellerUid = (shopSnap.data()?['sellerUid'] as String?)?.trim();

      final batch = _firestore.batch();
      if (priorSellerUid != null &&
          priorSellerUid.isNotEmpty &&
          priorSellerUid != sellerUid) {
        batch.update(_users.doc(priorSellerUid), <String, dynamic>{
          'isActive': false,
          'verificationStatus': VerificationStatus.suspended.value,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      batch.set(_users.doc(sellerUid), sellerUser.toCreateFirestoreMap());
      batch.update(shopRef, <String, dynamic>{
        'sellerUid': sellerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (privateSnap.exists) {
        batch.update(privateRef, <String, dynamic>{
          'sellerUid': sellerUid,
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
        'verificationStatus': isActive
            ? VerificationStatus.approved.value
            : VerificationStatus.suspended.value,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (hasReassignShop) {
        final shopRef = _shops.doc(normalizedShopId);
        final privateRef = shopRef.collection('private').doc('verification');
        final shopSnap = await shopRef.get();
        final privateSnap = await privateRef.get();
        final priorSellerUid =
            (shopSnap.data()?['sellerUid'] as String?)?.trim();
        if (priorSellerUid != null &&
            priorSellerUid.isNotEmpty &&
            priorSellerUid != targetUid) {
          batch.update(_users.doc(priorSellerUid), <String, dynamic>{
            'isActive': false,
            'verificationStatus': VerificationStatus.suspended.value,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        updates['shopId'] = normalizedShopId;
        updates['role'] = UserRole.seller.value;
        batch.update(shopRef, <String, dynamic>{
          'sellerUid': targetUid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (privateSnap.exists) {
          batch.update(privateRef, <String, dynamic>{
            'sellerUid': targetUid,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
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

  @override
  Future<void> updateUserRole({
    required String superAdminUid,
    required String targetUid,
    required UserRole newRole,
    required bool isActive,
  }) async {
    try {
      final userRef = _users.doc(targetUid);
      final updates = <String, dynamic>{
        'role': newRole.value,
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newRole != UserRole.seller) {
        updates['shopId'] = null;
      } else {
        final existing = await userRef.get();
        final existingShopId =
            (existing.data()?['shopId'] as String?)?.trim() ?? '';
        if (existingShopId.isEmpty) {
          throw const AuthActionException(
            'missing-shop',
            'Assign a shop to this user before changing their role to seller.',
          );
        }
      }
      final batch = _firestore.batch();
      batch.update(userRef, updates);
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: superAdminUid,
          actorRole: UserRole.admin,
          action: 'role_update',
          entityType: 'user',
          entityId: targetUid,
          summary: 'Super Admin updated user $targetUid role to ${newRole.value}',
          newValue: 'role=${newRole.value}, active=$isActive',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      if (err is AuthActionException) rethrow;
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'users/$targetUid',
        auth: _auth,
      );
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

    try {
      final userRef = _users.doc(targetUid);
      final existingSnap = await userRef.get();
      if (!existingSnap.exists) {
        throw const AuthActionException(
          'not-found',
          'Target user profile not found.',
        );
      }
      final existingUser = AppUser.fromDocument(existingSnap);
      if (existingUser.email.trim().toLowerCase() == AppConfig.superAdminEmail &&
          (newRole != UserRole.superAdmin || cleanStatus != 'active')) {
        throw const AuthActionException(
          'protected-super-admin',
          'Primary Super Admin account cannot be demoted or suspended.',
        );
      }

      final needsAssignedAreas =
          newRole == UserRole.areaManager || newRole == UserRole.deliveryBoy;
      final normalizedAreas = needsAssignedAreas
          ? assignedAreas
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList()
          : const <String>[];
      if (needsAssignedAreas &&
          cleanStatus == 'active' &&
          normalizedAreas.isEmpty) {
        throw AuthActionException(
          'missing-areas',
          newRole == UserRole.deliveryBoy
              ? 'Assign at least one area to an active Delivery Boy.'
              : 'Assign at least one area to an active Area Manager.',
        );
      }

      final normalizedPerms = newRole.isAdminLevel
          ? Map<String, bool>.from(permissions)
          : const <String, bool>{};

      final updates = <String, dynamic>{
        'role': newRole.value,
        'isActive': cleanStatus == 'active',
        'adminStatus': cleanStatus,
        'permissions': normalizedPerms,
        'assignedAreas': normalizedAreas,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newRole != UserRole.seller) {
        updates['shopId'] = null;
      }

      final batch = _firestore.batch();
      batch.update(userRef, updates);
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actor.uid,
          actorRole: actor.role,
          action: 'staff_access_update',
          entityType: 'user',
          entityId: targetUid,
          summary:
              'Updated ${existingUser.email.isNotEmpty ? existingUser.email : targetUid} -> ${newRole.value} ($cleanStatus)',
          previousValue:
              'role=${existingUser.role.value}, status=${existingUser.adminStatus}',
          newValue: 'role=${newRole.value}, status=$cleanStatus',
          assignedAreas: normalizedAreas,
          changedKeys: const <String>[
            'role',
            'isActive',
            'adminStatus',
            'permissions',
            'assignedAreas',
          ],
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      if (err is AuthActionException) rethrow;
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
        return 'Invalid email/mobile or password. Please check your credentials.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact the market admin.';
      case 'email-already-in-use':
        return 'An account already exists with this mobile number or email address.';
      case 'weak-password':
        return 'Password must be at least 6 characters long.';
      case 'operation-not-allowed':
        return 'This sign-in provider (such as SMS OTP) is not enabled on this project yet. Use Mobile + Password or Google Sign-In.';
      case 'billing-not-enabled':
      case 'quota-exceeded':
        return 'Free SMS OTP quota is unavailable on the free plan right now. Please use Mobile + Password or Google Sign-In.';
      case 'invalid-verification-code':
        return 'Incorrect OTP code. Please check the 6-digit SMS code.';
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
    MediaSyncService? mediaSync,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance,
        _mediaSync = mediaSync ??
            MediaSyncService(firestore: firestore ?? AppConfig.getFirestore());

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final MediaSyncService _mediaSync;

  CollectionReference<Map<String, dynamic>> get _shops =>
      _firestore.collection('shops');
  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');
  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('notifications');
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
  Stream<ShopVerificationInfo?> watchShopVerification(String shopId) {
    return _shops
        .doc(shopId)
        .collection('private')
        .doc('verification')
        .snapshots()
        .map((snap) {
      if (!snap.exists) return null;
      return ShopVerificationInfo.fromDocument(snap, fallbackShopId: shopId);
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'shops/$shopId/private/verification',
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
        areaId: shop.areaId,
        areaName: shop.areaName,
        categoryId: shop.categoryId,
        categoryName: shop.categoryName,
        verificationStatus: shop.isApproved
            ? VerificationStatus.approved
            : VerificationStatus.pending,
        verificationDocs: shop.verificationDocs,
        upiId: shop.upiId,
        upiQrUrl: shop.upiQrUrl,
      );

      final batch = _firestore.batch();
      batch.set(docRef, toSave.toCreateFirestoreMap());
      batch.set(
        docRef.collection('private').doc('verification'),
        ShopVerificationInfo(
          shopId: docRef.id,
          sellerUid: shop.sellerUid,
          verificationDocs: shop.verificationDocs,
          rejectionReason: shop.rejectionReason.trim(),
        ).toCreateFirestoreMap(),
      );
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
      await _syncShopMedia(toSave);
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
        'areaId': shop.areaId,
        'areaName': shop.areaName,
        'categoryId': shop.categoryId,
        'categoryName': shop.categoryName,
        'verificationStatus': shop.effectiveVerificationStatus.value,
        'rejectionReason': FieldValue.delete(),
        'verificationDocs': FieldValue.delete(),
        'upiId': shop.upiId,
        'upiQrUrl': shop.upiQrUrl,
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
      await _syncShopMedia(shop);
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
      await _syncShopMedia(shop);
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.update,
        'shops/${shop.shopId}',
        auth: _auth,
      );
    }
  }

  Future<void> _syncShopMedia(Shop shop) async {
    await _mediaSync.syncImage(
      mediaId: MediaSyncService.shopLogoMediaId(shop.shopId),
      shopId: shop.shopId,
      targetType: 'shop_logo',
      targetId: shop.shopId,
      imageValue: shop.imageUrl,
    );
    await _mediaSync.syncImage(
      mediaId: MediaSyncService.shopPosterMediaId(shop.shopId),
      shopId: shop.shopId,
      targetType: 'shop_poster',
      targetId: shop.shopId,
      imageValue: shop.posterUrl,
    );
  }

  @override
  Stream<List<Shop>> watchShopsByAreas(List<String> areaIds) {
    final clean = areaIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(10)
        .toList();
    if (clean.isEmpty) {
      return Stream<List<Shop>>.value(const <Shop>[]);
    }
    return _shops
        .where('areaId', whereIn: clean)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(Shop.fromDocument).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'shops(areaId in $clean)',
        auth: _auth,
      );
    });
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
    final resolvedVerification = verificationStatus ??
        (isApproved
            ? (isActive ? VerificationStatus.approved : VerificationStatus.suspended)
            : (rejectionReason.trim().isNotEmpty
                ? VerificationStatus.rejected
                : VerificationStatus.pending));
    final updated = shop.copyWith(
      isApproved: isApproved,
      isActive: isActive,
      verificationStatus: resolvedVerification,
      rejectionReason: rejectionReason.trim(),
    );
    await updateShopByAdmin(
      adminUid: adminUid,
      shop: updated,
      action: 'shop_status',
      summary:
          'Updated shop ${shop.name}: approved=$isApproved, active=$isActive (${resolvedVerification.value})',
    );

    final privateRef =
        _shops.doc(shop.shopId).collection('private').doc('verification');
    final privateSnap = await privateRef.get();
    final verificationPayload = <String, dynamic>{
      'shopId': shop.shopId,
      'sellerUid': shop.sellerUid,
      'rejectionReason': rejectionReason.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (!privateSnap.exists || shop.verificationDocs.isNotEmpty) {
      verificationPayload['verificationDocs'] = shop.verificationDocs;
    }

    final batch = _firestore.batch();
    batch.set(
      privateRef,
      verificationPayload,
      SetOptions(merge: true),
    );
    if (shop.sellerUid != null && shop.sellerUid!.trim().isNotEmpty) {
      final sellerUid = shop.sellerUid!.trim();
      batch.update(_users.doc(sellerUid), <String, dynamic>{
        'shopId': shop.shopId,
        'isActive': isActive,
        'verificationStatus': resolvedVerification.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final notifRef = _notifications.doc();
      batch.set(
        notifRef,
        AppNotification(
          notificationId: notifRef.id,
          recipientUid: sellerUid,
          recipientRole: 'seller',
          shopId: shop.shopId,
          title: isApproved && isActive
              ? 'Shop Approved — ${shop.name}'
              : 'Shop Status Updated — ${shop.name}',
          body: isApproved && isActive
              ? 'Your seller verification is approved! Add your products now.'
              : (rejectionReason.trim().isNotEmpty
                  ? 'Application status: ${resolvedVerification.value}. Note: ${rejectionReason.trim()}'
                  : 'Your shop visibility changed (${resolvedVerification.value}).'),
          type: 'approval',
          relatedId: shop.shopId,
        ).toCreateFirestoreMap(),
      );
    }
    await batch.commit();
  }

  @override
  Future<void> updateShopOverride({
    required AppUser actor,
    required Shop shop,
    required bool storefrontPaused,
    required List<String> disabledActions,
  }) async {
    try {
      final cleanActions = disabledActions
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      final batch = _firestore.batch();
      batch.update(_shops.doc(shop.shopId), <String, dynamic>{
        'storefrontPaused': storefrontPaused,
        'disabledActions': cleanActions,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actor.uid,
          actorRole: actor.role,
          action: 'shop_override_update',
          entityType: 'shop',
          entityId: shop.shopId,
          shopId: shop.shopId,
          summary:
              'Updated shop overrides for ${shop.name}: paused=$storefrontPaused, blocked=${cleanActions.length}',
          newValue:
              'paused=$storefrontPaused, actions=${cleanActions.join(',')}',
          assignedAreas: actor.assignedAreas,
          changedKeys: const <String>[
            'storefrontPaused',
            'disabledActions',
          ],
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
  Future<void> deleteShop({
    required String adminUid,
    required Shop shop,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.delete(_shops.doc(shop.shopId));
      batch.delete(
        _shops.doc(shop.shopId).collection('private').doc('verification'),
      );
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'shop_delete',
          entityType: 'shop',
          entityId: shop.shopId,
          shopId: shop.shopId,
          summary: 'Deleted shop ${shop.name}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      await _mediaSync.softDelete(MediaSyncService.shopLogoMediaId(shop.shopId));
      await _mediaSync.softDelete(
        MediaSyncService.shopPosterMediaId(shop.shopId),
      );
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'shops/${shop.shopId}',
        auth: _auth,
      );
    }
  }
}

class FirestoreCategoryRepository implements CategoryRepository {
  FirestoreCategoryRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    MediaSyncService? mediaSync,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance,
        _mediaSync = mediaSync ??
            MediaSyncService(firestore: firestore ?? AppConfig.getFirestore());

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final MediaSyncService _mediaSync;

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
        imageUrl: category.imageUrl,
        bgColorHex: category.bgColorHex,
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
      if (!(isNew && toSave.imageUrl.trim().isEmpty)) {
        await _mediaSync.syncImage(
          mediaId: MediaSyncService.categoryLogoMediaId(docRef.id),
          shopId: '__admin__',
          targetType: 'category',
          targetId: docRef.id,
          imageValue: toSave.imageUrl,
        );
      }
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'categories',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> deleteCategory({
    required String adminUid,
    required MarketCategory category,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.delete(_categories.doc(category.categoryId));
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'category_delete',
          entityType: 'category',
          entityId: category.categoryId,
          summary: 'Deleted category ${category.nameEn}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      await _mediaSync.softDelete(
        MediaSyncService.categoryLogoMediaId(category.categoryId),
      );
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'categories/${category.categoryId}',
        auth: _auth,
      );
    }
  }
}

class FirestoreProductRepository implements ProductRepository {
  FirestoreProductRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    MediaSyncService? mediaSync,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance,
        _mediaSync = mediaSync ??
            MediaSyncService(firestore: firestore ?? AppConfig.getFirestore());

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final MediaSyncService _mediaSync;

  CollectionReference<Map<String, dynamic>> get _products =>
      _firestore.collection('products');
  CollectionReference<Map<String, dynamic>> get _shops =>
      _firestore.collection('shops');
  CollectionReference<Map<String, dynamic>> get _notifications =>
      _firestore.collection('notifications');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<Product>> watchPublicProducts() {
    return _products
        .where('isActive', isEqualTo: true)
        .where('isModeratedBlocked', isEqualTo: false)
        .where('shopPublic', isEqualTo: true)
        .where('approvalStatus', isEqualTo: 'approved')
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
      final shopSnap = await _shops.doc(product.shopId).get();
      final shopData = shopSnap.data();
      final shopPublic = shopData != null &&
          shopData['isApproved'] == true &&
          shopData['isActive'] == true &&
          shopData['storefrontPaused'] != true;
      final resolvedAreaId = product.areaId.trim().isNotEmpty
          ? product.areaId.trim()
          : (shopData?['areaId'] as String? ?? '').trim();

      final catalogIdentityChanged = previous != null &&
          (product.name.trim() != previous.name.trim() ||
              product.nameHi.trim() != previous.nameHi.trim() ||
              product.brand.trim() != previous.brand.trim() ||
              product.categoryId.trim() != previous.categoryId.trim() ||
              product.quantity != previous.quantity ||
              product.unit.trim() != previous.unit.trim() ||
              product.description.trim() != previous.description.trim() ||
              product.imageUrl.trim() != previous.imageUrl.trim() ||
              !listEquals(product.imageUrls, previous.imageUrls));

      bool autoApproveEnabled = false;
      if (!actorRole.isAdminLevel && isNew) {
        try {
          final uiDoc =
              await _firestore.collection('settings').doc('ui_controls').get();
          final sellerCfg = uiDoc.data()?['seller'];
          if (sellerCfg is Map && sellerCfg['autoApproveProducts'] == true) {
            autoApproveEnabled = true;
          }
        } catch (_) {}
      }

      final ProductApprovalStatus nextApproval;
      if (actorRole.isAdminLevel) {
        nextApproval = product.approvalStatus;
      } else if (isNew && autoApproveEnabled) {
        nextApproval = ProductApprovalStatus.approved;
      } else if (isNew ||
          catalogIdentityChanged ||
          previous.approvalStatus == ProductApprovalStatus.rejected ||
          previous.approvalStatus == ProductApprovalStatus.changesRequested) {
        nextApproval = ProductApprovalStatus.pending;
      } else {
        nextApproval = previous.approvalStatus;
      }

      final isSellerQuickEdit = !isNew &&
          !actorRole.isAdminLevel &&
          !catalogIdentityChanged &&
          previous.approvalStatus == nextApproval &&
          previous.approvalStatus != ProductApprovalStatus.rejected;

      final toSave = Product(
        productId: docRef.id,
        shopId: product.shopId,
        areaId: resolvedAreaId,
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
        isModeratedBlocked: product.isModeratedBlocked,
        shopPublic: shopPublic,
        approvalStatus: nextApproval,
        approvalNote: nextApproval == ProductApprovalStatus.pending
            ? ''
            : (isSellerQuickEdit
                ? previous.approvalNote
                : product.approvalNote),
        isFeatured: actorRole.isAdminLevel
            ? product.isFeatured
            : (previous?.isFeatured ?? false),
        orderCount: previous?.orderCount ?? product.orderCount,
      );

      final batch = _firestore.batch();
      if (isNew) {
        batch.set(docRef, toSave.toCreateFirestoreMap());
      } else if (isSellerQuickEdit) {
        batch.update(docRef, <String, dynamic>{
          'price': toSave.price,
          'mrp': toSave.effectiveMrp,
          'discountPercent': toSave.discountPercent,
          'availableStockCount': toSave.availableStockCount,
          'stockStatus': toSave.stockStatus.value,
          'isActive': toSave.isActive,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        final updateMap = toSave.toUpdateFirestoreMap();
        if (!actorRole.isAdminLevel) {
          updateMap.remove('isFeatured');
          updateMap.remove('shopPublic');
        }
        batch.update(docRef, updateMap);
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
          actorRole: actorRole.isAdminLevel ? UserRole.admin : UserRole.seller,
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

      if (!actorRole.isAdminLevel &&
          nextApproval == ProductApprovalStatus.pending) {
        final notifRef = _notifications.doc();
        batch.set(
          notifRef,
          AppNotification(
            notificationId: notifRef.id,
            recipientRole: 'admin',
            shopId: toSave.shopId,
            title: isNew
                ? 'New Product Pending Approval'
                : 'Updated Product Pending Approval',
            body:
                '${toSave.brand} ${toSave.name} (${toSave.formattedPack}) awaits moderation.',
            type: 'approval',
            relatedId: docRef.id,
          ).toCreateFirestoreMap(),
        );
      }

      await batch.commit();
      final hadNoPreviousImage =
          previous == null || previous.imageUrl.trim().isEmpty;
      final shouldSkipEmptyMediaDelete =
          hadNoPreviousImage && toSave.imageUrl.trim().isEmpty;
      if (!isSellerQuickEdit && !shouldSkipEmptyMediaDelete) {
        final imageUnchanged =
            previous != null && previous.imageUrl.trim() == toSave.imageUrl.trim();
        await _mediaSync.syncImage(
          mediaId: MediaSyncService.productPhotoMediaId(docRef.id, 0),
          shopId: toSave.shopId,
          targetType: 'product_photo',
          targetId: docRef.id,
          imageValue: toSave.imageUrl,
          skipIfUnchangedAndExists: imageUnchanged,
        );
      }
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
  Stream<List<Product>> watchProductsByAreas(List<String> areaIds) {
    final clean = areaIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(10)
        .toList();
    if (clean.isEmpty) {
      return Stream<List<Product>>.value(const <Product>[]);
    }
    return _products
        .where('areaId', whereIn: clean)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(Product.fromDocument).toList();
      list.sort((a, b) {
        final at = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bt = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
      return list;
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'products(areaId in $clean)',
        auth: _auth,
      );
    });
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
    try {
      final batch = _firestore.batch();
      final effectiveMrp = (newMrp != null && newMrp > newPrice)
          ? newMrp
          : (previous.mrp != null && previous.mrp! > newPrice
              ? previous.mrp!
              : newPrice);
      final discountPercent = effectiveMrp > newPrice && effectiveMrp > 0
          ? (((effectiveMrp - newPrice) / effectiveMrp) * 100)
              .round()
              .clamp(1, 95)
          : 0;
      final updates = <String, dynamic>{
        'price': newPrice,
        'mrp': effectiveMrp,
        'discountPercent': discountPercent,
        'stockStatus': newStockStatus.value,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newAvailableStockCount != null) {
        updates['availableStockCount'] =
            newAvailableStockCount < 0 ? 0 : newAvailableStockCount;
      }
      batch.update(_products.doc(previous.productId), updates);

      final priceChanged = previous.price != newPrice;
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actorUid,
          actorRole: actorRole.isAdminLevel ? UserRole.admin : UserRole.seller,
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
  Future<void> toggleProductActive({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
    required bool isActive,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.update(_products.doc(product.productId), <String, dynamic>{
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actorUid,
          actorRole: actorRole.isAdminLevel ? UserRole.admin : UserRole.seller,
          action: 'product_edit',
          entityType: 'product',
          entityId: product.productId,
          shopId: product.shopId,
          productId: product.productId,
          summary:
              '${isActive ? "Activated" : "Deactivated"} ${product.brand} ${product.name}',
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

  @override
  Future<void> deleteProduct({
    required String actorUid,
    required UserRole actorRole,
    required Product product,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.delete(_products.doc(product.productId));
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: actorUid,
          actorRole: actorRole.isAdminLevel ? UserRole.admin : UserRole.seller,
          action: 'product_delete',
          entityType: 'product',
          entityId: product.productId,
          shopId: product.shopId,
          summary: 'Deleted product ${product.brand} ${product.name}',
          previousValue: '₹${product.price}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'products/${product.productId}',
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
        'approvalStatus': isActive
            ? ProductApprovalStatus.approved.value
            : ProductApprovalStatus.rejected.value,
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

  @override
  Future<void> reviewProductApproval({
    required String adminUid,
    required Product product,
    required ProductApprovalStatus status,
    String note = '',
    bool? isFeatured,
  }) async {
    try {
      final isApproved = status == ProductApprovalStatus.approved;
      final isRejected = status == ProductApprovalStatus.rejected;
      final batch = _firestore.batch();
      final updates = <String, dynamic>{
        'approvalStatus': status.value,
        'approvalNote': note.trim(),
        'isModeratedBlocked': false,
        'isActive': isApproved ? true : (isRejected ? false : product.isActive),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (isFeatured != null) {
        updates['isFeatured'] = isFeatured;
      }
      batch.update(_products.doc(product.productId), updates);

      final shopSnap = await _shops.doc(product.shopId).get();
      final sellerUid = (shopSnap.data()?['sellerUid'] as String?)?.trim();
      if (sellerUid != null && sellerUid.isNotEmpty) {
        final notifRef = _notifications.doc();
        batch.set(
          notifRef,
          AppNotification(
            notificationId: notifRef.id,
            recipientUid: sellerUid,
            recipientRole: 'seller',
            shopId: product.shopId,
            title: isApproved
                ? 'Product Approved: ${product.name}'
                : 'Product Review Update: ${product.name}',
            body: isApproved
                ? '${product.brand} ${product.name} is now live in Naurangia Bazaar.'
                : (note.trim().isNotEmpty
                    ? 'Status: ${status.value} — ${note.trim()}'
                    : 'Admin updated approval status to ${status.value}.'),
            type: 'approval',
            relatedId: product.productId,
          ).toCreateFirestoreMap(),
        );
      }

      final rawSummary =
          'Admin set ${product.name} approval to ${status.value}${note.trim().isNotEmpty ? " (${note.trim()})" : ""}';
      final boundedSummary = rawSummary.length > 290
          ? '${rawSummary.substring(0, 287)}...'
          : rawSummary;
      final logRef = _logs.doc();
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'product_approval',
          entityType: 'product',
          entityId: product.productId,
          shopId: product.shopId,
          productId: product.productId,
          summary: boundedSummary,
          previousValue: product.approvalStatus.value,
          newValue: status.value,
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
          newValue: 'maintenanceMode=${settings.maintenanceMode}, eta=${settings.defaultDeliveryMinutes}m',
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

  @override
  Future<int> migrateLegacyV1Data() async {
    try {
      final shopsSnap = await _firestore.collection('shops').get();
      final usersSnap = await _firestore.collection('users').get();
      final productsSnap = await _firestore.collection('products').get();

      final approvedShopIds = <String>{};
      final ops = <void Function(WriteBatch)>[];

      for (final doc in shopsSnap.docs) {
        final d = doc.data();
        final isApproved = d['isApproved'] == true;
        final rawActive = d['isActive'];
        final isActive = rawActive is bool ? rawActive : true;
        if (isApproved) approvedShopIds.add(doc.id);

        final verRaw = (d['verificationStatus'] as String?)?.trim() ?? '';
        final hasLegacyDocs = d.containsKey('verificationDocs');
        final hasLegacyReason = d.containsKey('rejectionReason');

        if (verRaw.isEmpty || hasLegacyDocs || hasLegacyReason) {
          final rawDocs = d['verificationDocs'];
          final docs = rawDocs is List
              ? rawDocs.whereType<String>().take(2).toList()
              : const <String>[];
          final reason = (d['rejectionReason'] as String?)?.trim() ?? '';
          final privateRef =
              doc.reference.collection('private').doc('verification');
          final privateSnap = await privateRef.get();

          ops.add((WriteBatch batch) {
            if (!privateSnap.exists && (docs.isNotEmpty || reason.isNotEmpty)) {
              batch.set(privateRef, <String, dynamic>{
                'shopId': doc.id,
                if (d['sellerUid'] is String &&
                    (d['sellerUid'] as String).trim().isNotEmpty)
                  'sellerUid': (d['sellerUid'] as String).trim(),
                'verificationDocs': docs,
                'rejectionReason': reason,
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }
            final patch = <String, dynamic>{
              'updatedAt': FieldValue.serverTimestamp(),
            };
            if (verRaw.isEmpty) {
              patch['verificationStatus'] = isApproved
                  ? (isActive ? 'approved' : 'suspended')
                  : 'pending';
            }
            if (hasLegacyDocs) patch['verificationDocs'] = FieldValue.delete();
            if (hasLegacyReason) patch['rejectionReason'] = FieldValue.delete();
            batch.update(doc.reference, patch);
          });
        }
      }

      for (final doc in usersSnap.docs) {
        final d = doc.data();
        final verRaw = (d['verificationStatus'] as String?)?.trim() ?? '';
        if (verRaw.isEmpty) {
          final role = (d['role'] as String?)?.trim() ?? 'customer';
          final isActive = d['isActive'] == true;
          final shopId = (d['shopId'] as String?)?.trim();
          final String targetStatus;
          if (role == 'seller') {
            targetStatus = isActive &&
                    shopId != null &&
                    approvedShopIds.contains(shopId)
                ? 'approved'
                : (isActive ? 'pending' : 'suspended');
          } else {
            targetStatus = isActive ? 'approved' : 'suspended';
          }
          ops.add((WriteBatch batch) {
            batch.update(doc.reference, <String, dynamic>{
              'verificationStatus': targetStatus,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          });
        }
      }

      for (final doc in productsSnap.docs) {
        final d = doc.data();
        final approvalRaw = (d['approvalStatus'] as String?)?.trim() ?? '';
        if (approvalRaw.isEmpty) {
          final isPublicApproved = d['isActive'] == true &&
              d['isModeratedBlocked'] != true &&
              d['shopPublic'] == true;
          ops.add((WriteBatch batch) {
            batch.update(doc.reference, <String, dynamic>{
              'approvalStatus': isPublicApproved ? 'approved' : 'pending',
              if (!d.containsKey('approvalNote')) 'approvalNote': '',
              'updatedAt': FieldValue.serverTimestamp(),
            });
          });
        }
      }

      for (var i = 0; i < ops.length; i += 400) {
        final batch = _firestore.batch();
        final chunkEnd = (i + 400 < ops.length) ? i + 400 : ops.length;
        for (var j = i; j < chunkEnd; j++) {
          ops[j](batch);
        }
        await batch.commit();
      }
      return ops.length;
    } catch (_) {
      return 0;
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
  Stream<List<AuditLog>> watchAllAuditLogs({int limit = 200}) {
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
          'mrp': product.effectiveMrp,
          'imageUrl': product.imageUrl.trim(),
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
          mrp: product.effectiveMrp,
          imageUrl: product.imageUrl.trim(),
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

class FirestoreSpotlightRepository implements SpotlightRepository {
  FirestoreSpotlightRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>> get _spotlightDoc =>
      _firestore.collection('settings').doc('daily_spotlight');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<DailySpotlight> watchDailySpotlight() {
    return _spotlightDoc.snapshots().map((snap) {
      if (!snap.exists) return const DailySpotlight();
      return DailySpotlight.fromDocument(snap);
    }).handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.get,
        'settings/daily_spotlight',
        auth: _auth,
      );
    });
  }

  @override
  Future<void> saveDailySpotlight({
    required String adminUid,
    required DailySpotlight spotlight,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.set(_spotlightDoc, spotlight.toFirestoreMap());

      final logRef = _logs.doc();
      final parts = <String>[
        if (spotlight.shopOfTheDay.isActive)
          'Shop=${spotlight.shopOfTheDay.shopName}',
        if (spotlight.productOfTheDay.isActive)
          'Product=${spotlight.productOfTheDay.productName}',
      ];
      final summary = parts.isEmpty
          ? 'Cleared/paused daily spotlight'
          : 'Updated daily spotlight: ${parts.join(', ')}';
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'spotlight_update',
          entityType: 'settings',
          entityId: 'daily_spotlight',
          summary: summary.length > 290
              ? '${summary.substring(0, 287)}...'
              : summary,
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'settings/daily_spotlight',
        auth: _auth,
      );
    }
  }
}

class NoopSpotlightRepository implements SpotlightRepository {
  @override
  Stream<DailySpotlight> watchDailySpotlight() =>
      Stream<DailySpotlight>.value(const DailySpotlight());

  @override
  Future<void> saveDailySpotlight({
    required String adminUid,
    required DailySpotlight spotlight,
  }) async {}
}

class FirestoreBazaarFeedRepository implements BazaarFeedRepository {
  FirestoreBazaarFeedRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? AppConfig.getFirestore(),
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _feed =>
      _firestore.collection('bazaar_feed');
  CollectionReference<Map<String, dynamic>> get _logs =>
      _firestore.collection('auditLogs');

  @override
  Stream<List<BazaarFeedItem>> watchPublishedFeedByType(
    BazaarFeedType type, {
    int limit = 25,
  }) {
    return _feed
        .where('type', isEqualTo: type.value)
        .where('isPublished', isEqualTo: true)
        .orderBy('priority', descending: true)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(BazaarFeedItem.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'bazaar_feed(${type.value})',
        auth: _auth,
      );
    });
  }

  @override
  Stream<List<BazaarFeedItem>> watchAllFeedItems({int limit = 100}) {
    return _feed
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(BazaarFeedItem.fromDocument).toList())
        .handleError((Object err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.list,
        'bazaar_feed(all)',
        auth: _auth,
      );
    });
  }

  @override
  Future<String> saveFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
    required bool isNew,
  }) async {
    try {
      final docRef = isNew || item.feedId.trim().isEmpty
          ? _feed.doc()
          : _feed.doc(item.feedId.trim());
      final toSave = BazaarFeedItem(
        feedId: docRef.id,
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
      );

      final batch = _firestore.batch();
      if (isNew) {
        batch.set(docRef, toSave.toCreateFirestoreMap());
      } else {
        batch.update(docRef, toSave.toUpdateFirestoreMap());
      }

      final logRef = _logs.doc();
      final summary =
          '${isNew ? "Created" : "Updated"} ${toSave.type.value}: ${toSave.title}';
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: isNew ? 'feed_create' : 'feed_update',
          entityType: 'bazaar_feed',
          entityId: docRef.id,
          shopId: toSave.linkedShopId.trim().isEmpty
              ? null
              : toSave.linkedShopId.trim(),
          summary: summary.length > 290
              ? '${summary.substring(0, 287)}...'
              : summary,
          newValue: 'published=${toSave.isPublished}, area=${toSave.area}',
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
      return docRef.id;
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.write,
        'bazaar_feed',
        auth: _auth,
      );
    }
  }

  @override
  Future<void> deleteFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.delete(_feed.doc(item.feedId));
      final logRef = _logs.doc();
      final summary = 'Deleted ${item.type.value}: ${item.title}';
      batch.set(
        logRef,
        AuditLog(
          logId: logRef.id,
          actorUid: adminUid,
          actorRole: UserRole.admin,
          action: 'feed_delete',
          entityType: 'bazaar_feed',
          entityId: item.feedId,
          summary: summary.length > 290
              ? '${summary.substring(0, 287)}...'
              : summary,
        ).toCreateFirestoreMap(),
      );
      await batch.commit();
    } catch (err) {
      FirestoreErrorLogger.logAndRethrow(
        err,
        FirestoreOperationType.delete,
        'bazaar_feed/${item.feedId}',
        auth: _auth,
      );
    }
  }
}

class NoopBazaarFeedRepository implements BazaarFeedRepository {
  @override
  Stream<List<BazaarFeedItem>> watchPublishedFeedByType(
    BazaarFeedType type, {
    int limit = 25,
  }) =>
      Stream<List<BazaarFeedItem>>.value(const <BazaarFeedItem>[]);

  @override
  Stream<List<BazaarFeedItem>> watchAllFeedItems({int limit = 100}) =>
      Stream<List<BazaarFeedItem>>.value(const <BazaarFeedItem>[]);

  @override
  Future<String> saveFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
    required bool isNew,
  }) async =>
      item.feedId;

  @override
  Future<void> deleteFeedItem({
    required String adminUid,
    required BazaarFeedItem item,
  }) async {}
}

