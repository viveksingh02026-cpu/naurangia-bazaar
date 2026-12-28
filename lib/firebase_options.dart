import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase project options generated from the provisioned Google Cloud / Firebase project.
class DefaultFirebaseOptions {
  static const String firestoreDatabaseId = '(default)';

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
    apiKey: 'AIzaSyA5daKxX9IR9duiq9C-DrI3UawO26ZQfAY',
    appId: '1:492841239770:web:8ad3cc22d199c11f1391e3',
    messagingSenderId: '492841239770',
    projectId: 'naurangia-bazaar-new',
    authDomain: 'naurangia-bazaar-new.firebaseapp.com',
    storageBucket: 'naurangia-bazaar-new.firebasestorage.app',
    measurementId: 'G-PERCJJWJR0',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCCVftz3dYReTJTlHX7YGTq6ZC1Ru-ECOw',
    appId: '1:492841239770:android:0847a4607db069f41391e3',
    messagingSenderId: '492841239770',
    projectId: 'naurangia-bazaar-new',
    storageBucket: 'naurangia-bazaar-new.firebasestorage.app',
  );
}
