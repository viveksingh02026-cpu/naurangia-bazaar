import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/routing/admin_router.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';

/// Root widget for the standalone **Naurangia Admin** app (`lib/main_admin.dart`).
class NaurangiaAdminApp extends ConsumerWidget {
  const NaurangiaAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final router = ref.watch(adminRouterProvider);

    return MaterialApp.router(
      title: 'Naurangia Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: locale,
      routerConfig: router,
    );
  }
}
