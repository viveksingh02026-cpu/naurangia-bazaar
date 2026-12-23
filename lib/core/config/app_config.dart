import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:naurangia_bazaar/firebase_options.dart';

/// Environment and Firebase runtime configuration for Naurangia Bazaar.
class AppConfig {
  const AppConfig._();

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
}
