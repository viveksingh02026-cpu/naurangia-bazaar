import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app_admin.dart';
import 'package:naurangia_bazaar/core/config/ai_backend_config.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/config/app_variant.dart';
import 'package:naurangia_bazaar/core/config/web_host_normalizer.dart';

/// Dedicated entry point for the **Naurangia Admin** side-by-side Android/Web app.
/// Uses the same Firebase project (`naurangia-bazaar-new`), models, and repositories,
/// while restricting access strictly to `super_admin`, `sub_admin`, and `area_manager`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb && redirectLoopbackIpToLocalhost()) {
    return;
  }

  await AppConfig.initializeFirebase();
  await AiBackendConfig.initializeAiBackend();

  runApp(
    ProviderScope(
      overrides: [
        appVariantProvider.overrideWithValue(AppVariant.admin),
      ],
      child: const NaurangiaAdminApp(),
    ),
  );
}
