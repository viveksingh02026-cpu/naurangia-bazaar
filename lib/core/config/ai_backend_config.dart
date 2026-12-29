import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';

class AiBackendConfig {
  const AiBackendConfig._();

  static const String functionsRegion = 'asia-southeast1';
  static const String aiWorkerUrl = String.fromEnvironment(
    'AI_WORKER_URL',
    defaultValue: '',
  );
  static bool get useWorkerAiBackend => aiWorkerUrl.trim().isNotEmpty;
  static const bool enableAppCheck =
      bool.fromEnvironment('ENABLE_APP_CHECK', defaultValue: false);
  static const String recaptchaSiteKey =
      String.fromEnvironment('RECAPTCHA_SITE_KEY', defaultValue: '');

  static bool _configured = false;

  static FirebaseFunctions getFunctions() {
    return FirebaseFunctions.instanceFor(region: functionsRegion);
  }

  static FirebaseStorage getStorage() {
    return FirebaseStorage.instance;
  }

  static Future<void> initializeAiBackend() async {
    if (_configured) return;
    _configured = true;

    if (AppConfig.useFirebaseEmulators) {
      final host = kIsWeb
          ? '127.0.0.1'
          : (defaultTargetPlatform == TargetPlatform.android
              ? '10.0.2.2'
              : '127.0.0.1');
      getFunctions().useFunctionsEmulator(host, 5001);
      await getStorage().useStorageEmulator(host, 9199);
      return;
    }

    if (enableAppCheck) {
      try {
        if (kIsWeb && recaptchaSiteKey.isNotEmpty) {
          await FirebaseAppCheck.instance.activate(
            providerWeb: ReCaptchaV3Provider(recaptchaSiteKey),
          );
        } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          await FirebaseAppCheck.instance.activate(
            providerAndroid: kDebugMode
                ? const AndroidDebugProvider()
                : const AndroidPlayIntegrityProvider(),
          );
        }
      } catch (err) {
        if (kDebugMode) {
          debugPrint('AppCheck initialization skipped: $err');
        }
      }
    }
  }
}
