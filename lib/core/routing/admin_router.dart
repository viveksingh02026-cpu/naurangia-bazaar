import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_shell_screen.dart';
import 'package:naurangia_bazaar/features/auth/account_status_screen.dart';
import 'package:naurangia_bazaar/features/auth/change_password_screen.dart';
import 'package:naurangia_bazaar/features/auth/login_screen.dart';

class _AdminRouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Dedicated router for the standalone **Naurangia Admin** app.
/// Strictly permits only `super_admin`, `sub_admin`, and `area_manager` roles.
final adminRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AdminRouterRefreshNotifier();
  ref
    ..listen(firebaseAuthStateProvider, (_, _) => refreshNotifier.refresh())
    ..listen(currentUserProfileProvider, (_, _) => refreshNotifier.refresh())
    ..onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/admin',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final path = state.uri.path;
      final authAsync = ref.read(firebaseAuthStateProvider);
      final profileAsync = ref.read(currentUserProfileProvider);

      final authUser = authAsync.value;
      final profile = profileAsync.value;
      final isLoading = authAsync.isLoading ||
          (authUser != null && profileAsync.isLoading);

      if (isLoading) return null;

      if (authUser == null) {
        if (path == '/login') return null;
        return '/login';
      }

      if (profile == null || !profile.isActive || profile.isStaffSuspended) {
        if (path == '/account-status') return null;
        return '/account-status';
      }

      // Non-admin users (customer, seller, delivery_boy) are strictly blocked.
      if (!profile.isAdmin) {
        if (path == '/admin-only') return null;
        return '/admin-only';
      }

      if (path == '/login' || path == '/' || path == '/admin-only') {
        return '/admin';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(
          initialRegister: false,
        ),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminShellScreen(),
      ),
      GoRoute(
        path: '/admin-only',
        builder: (context, state) => const AdminAccessOnlyScreen(),
      ),
      GoRoute(
        path: '/account-status',
        builder: (context, state) => const AccountStatusScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
    ],
  );
});

/// Shown inside the Admin App whenever a non-admin role tries to sign in.
class AdminAccessOnlyScreen extends ConsumerWidget {
  const AdminAccessOnlyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).value;
    final roleLabel = profile?.role.value ?? 'user';

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: AppColors.redSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: AppColors.red,
                        size: 36,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Admin access only',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Yeh app sirf Naurangia Bazaar Admins (Super Admin, Sub-Admin, Area Manager) ke liye hai. Aapka account role "$roleLabel" hai — kripya main Naurangia Bazaar app use karein.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          await ref.read(authRepositoryProvider).signOut();
                          if (context.mounted) context.go('/login');
                        },
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Sign Out'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Loading helper exported for reuse in admin boot tests if needed.
Widget buildAdminLoadingFallback() => const Scaffold(body: AppLoadingState());
