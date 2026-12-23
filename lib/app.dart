import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/routing/app_router.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

class NaurangiaBazaarApp extends ConsumerWidget {
  const NaurangiaBazaarApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final router = ref.watch(appRouterProvider);
    final strings = ref.watch(appStringsProvider);

    return MaterialApp.router(
      title: strings.brandName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: locale,
      routerConfig: router,
    );
  }
}
