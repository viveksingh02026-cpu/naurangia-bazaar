import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase project options generated from the provisioned Google Cloud / Firebase project.
class DefaultFirebaseOptions {
  static const String firestoreDatabaseId = 'naurangia-bazaar-db';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are configured for Android and Web only.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBJQcF7s9sq9Rv8nf0zirOfS2WH8_IggW0',
    appId: '1:948627089034:web:633716e3d32c29ac0cef73',
    messagingSenderId: '948627089034',
    projectId: 'gentle-seat-dlcf1',
    authDomain: 'gentle-seat-dlcf1.firebaseapp.com',
    storageBucket: 'gentle-seat-dlcf1.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBayjvzPy_KCd9jwmTQ4MRUJPo-BjiuUSc',
    appId: '1:948627089034:android:d71a53735c7345490cef73',
    messagingSenderId: '948627089034',
    projectId: 'gentle-seat-dlcf1',
    storageBucket: 'gentle-seat-dlcf1.firebasestorage.app',
  );
}
