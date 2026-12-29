import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:naurangia_bazaar/firebase_options.dart';

/// Environment and Firebase runtime configuration for Naurangia Bazaar.
class AppConfig {
  const AppConfig._();

  static const String appVersion = '2.0.0';
  static const String brandName = 'NAURANGIA BAZAAR';
  static const String brandTagline = 'Your Local Market, Now Digital.';
  static const String locationLabel = 'Naurangia Chauraha, Uttar Pradesh';

  static const bool useFirebaseEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );

  static const String emulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '127.0.0.1',
  );

  static const int authEmulatorPort = int.fromEnvironment(
    'AUTH_EMULATOR_PORT',
    defaultValue: 9099,
  );

  static const int firestoreEmulatorPort = int.fromEnvironment(
    'FIRESTORE_EMULATOR_PORT',
    defaultValue: 8080,
  );

  static const String firestoreDatabaseId =
      DefaultFirebaseOptions.firestoreDatabaseId;

  /// Version 1 / Directory mode: orders & cart hidden when false.
  static const bool enableOrders = bool.fromEnvironment(
    'ENABLE_ORDERS',
    defaultValue: false,
  );

  /// Cloudflare Pages static JSON & images base URL (e.g. https://naurangia-bazaar.pages.dev).
  static const String cdnBaseUrl = String.fromEnvironment(
    'CDN_BASE_URL',
    defaultValue: '',
  );

  /// Switch Customer App catalog reads to Cloudflare Pages static JSON (0 Firestore reads).
  /// Remains false until CDN URL is deployed & verified on test APK.
  static const bool useCdnCatalog = bool.fromEnvironment(
    'USE_CDN_CATALOG',
    defaultValue: false,
  );

  static const String defaultPublicSiteUrl = 'https://naurangia-bazaar.pages.dev';
  static const String publicSupportEmail = 'Naurangiabazaar@gmail.com';
  static const String publicSupportWhatsapp = '917237042303';

  static String get resolvedPublicBaseUrl {
    final trimmed = cdnBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return trimmed.isEmpty ? defaultPublicSiteUrl : trimmed;
  }

  static String get privacyPolicyUrl => '$resolvedPublicBaseUrl/privacy-policy';
  static String get accountDeletionUrl => '$resolvedPublicBaseUrl/account-deletion';

  static const List<String> supportedUnits = <String>[
    'kg',
    'g',
    'litre',
    'ml',
    'pcs',
    'pack',
    'dozen',
    'box',
    'bottle',
    'bag',
  ];

  static bool _emulatorsConnected = false;

  /// Initializes the default Firebase App and wires optional Emulator Suite hosts.
  static Future<void> initializeFirebase() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    final firestore = getFirestore();
    if (!kIsWeb) {
      // Enable offline disk persistence for low-end Android phones on patchy networks.
      firestore.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: 25 * 1024 * 1024,
      );
    }

    if (useFirebaseEmulators && !_emulatorsConnected) {
      final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? (emulatorHost == '127.0.0.1' ? '10.0.2.2' : emulatorHost)
          : emulatorHost;
      await FirebaseAuth.instance.useAuthEmulator(host, authEmulatorPort);
      firestore.useFirestoreEmulator(host, firestoreEmulatorPort);
      _emulatorsConnected = true;
    }
  }

  /// Returns the named Firestore Enterprise database used by Naurangia Bazaar.
  static FirebaseFirestore getFirestore([FirebaseApp? app]) {
    final targetApp = app ?? Firebase.app();
    return FirebaseFirestore.instanceFor(
      app: targetApp,
      databaseId: firestoreDatabaseId,
    );
  }

  /// Returns or initializes a secondary FirebaseApp used solely by Admins when
  /// creating seller credentials so the active Admin session stays signed in.
  static Future<FirebaseApp> getSecondaryProvisioningApp() async {
    const appName = 'sellerProvisioner';
    for (final existing in Firebase.apps) {
      if (existing.name == appName) {
        return existing;
      }
    }
    final secondaryApp = await Firebase.initializeApp(
      name: appName,
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (useFirebaseEmulators) {
      final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? (emulatorHost == '127.0.0.1' ? '10.0.2.2' : emulatorHost)
          : emulatorHost;
      await FirebaseAuth.instanceFor(app: secondaryApp)
          .useAuthEmulator(host, authEmulatorPort);
    }
    return secondaryApp;
  }

  static const String superAdminEmail = 'viveksingh02026@gmail.com';

  static const List<({String id, String en, String hi, int eta})> defaultAreas = [
    (id: 'naurangia', en: 'Naurangia', hi: 'नौरंगिया', eta: 35),
    (id: 'baluar', en: 'Baluar', hi: 'बलुआर', eta: 45),
    (id: 'panihawa', en: 'Panihawa', hi: 'पनिहवा', eta: 45),
    (id: 'goite', en: 'Goite', hi: 'गोइती', eta: 40),
    (id: 'kushinagar', en: 'Kushinagar', hi: 'कुशीनगर', eta: 55),
  ];

  /// Normalizes a 10-digit Indian mobile number (`+91 9876543210`, `09876543210`, `9876543210` -> `9876543210`).
  static String normalizeMobile10(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return digits;
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    return digits;
  }

  static bool isValidMobile10(String raw) =>
      RegExp(r'^[6-9][0-9]{9}$').hasMatch(normalizeMobile10(raw));

  /// Deterministic Firebase Email/Password alias so users can log in with 10-digit Mobile + Password for free.
  static String mobileAuthEmail(String rawMobile) {
    final digits = normalizeMobile10(rawMobile);
    return 'm$digits@user.naurangiabazaar.in';
  }
}
