import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/config/ai_backend_config.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/config/web_host_normalizer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb && redirectLoopbackIpToLocalhost()) {
    return;
  }

  await AppConfig.initializeFirebase();
  await AiBackendConfig.initializeAiBackend();

  runApp(
    const ProviderScope(
      child: NaurangiaBazaarApp(),
    ),
  );
}
