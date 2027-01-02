import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/features/customer/screens/community_feed_screens.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/admin/admin_shell_screen.dart';
import 'package:naurangia_bazaar/features/auth/account_status_screen.dart';
import 'package:naurangia_bazaar/features/auth/change_password_screen.dart';
import 'package:naurangia_bazaar/features/auth/login_screen.dart';
import 'package:naurangia_bazaar/features/customer/customer_shell.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_account_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_basket_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/order_confirmation_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/shopping_checkout_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/shopping_list_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_categories_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_compare_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_home_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_order_detail_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_product_detail_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_search_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_shop_detail_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_shops_screen.dart';
import 'package:naurangia_bazaar/features/seller/ai/seller_ai_assistant_screen.dart';
import 'package:naurangia_bazaar/features/seller/seller_shell_screen.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

String _resolveCustomerNextPath(String? rawNext) {
  final next = rawNext?.trim();
  if (next != null &&
      next.startsWith('/') &&
      !next.startsWith('//') &&
      !next.startsWith('/login') &&
      !next.startsWith('/register') &&
      !next.startsWith('/admin') &&
      !next.startsWith('/seller') &&
      !next.startsWith('/account-status')) {
    return next;
  }
  return '/';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref
    ..listen(firebaseAuthStateProvider, (_, _) => refreshNotifier.refresh())
    ..listen(currentUserProfileProvider, (_, _) => refreshNotifier.refresh())
    ..onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final path = state.uri.path;
      final authAsync = ref.read(firebaseAuthStateProvider);
      final profileAsync = ref.read(currentUserProfileProvider);

      final authUser = authAsync.value;
      final profile = profileAsync.value;
      final isLoadingAuth = authAsync.isLoading ||
          (authUser != null && profileAsync.isLoading);

      final isAdminRoute = path.startsWith('/admin');
      final isSellerRoute = path.startsWith('/seller');
      final isOrderDetailRoute = path.startsWith('/orders/');
      final isCartRoute = path == '/cart' || path == '/basket';
      if (!ref.read(enableOrdersProvider) &&
          (isOrderDetailRoute || isCartRoute)) {
        return '/';
      }
      final isProtectedRoute = isAdminRoute ||
          isSellerRoute ||
          isOrderDetailRoute ||
          path == '/change-password';

      if (isLoadingAuth && isProtectedRoute) {
        return null;
      }

      if (isProtectedRoute && authUser == null) {
        return '/login?next=${Uri.encodeQueryComponent(state.uri.toString())}';
      }

      if (authUser != null && isProtectedRoute) {
        if (profile == null || !profile.isActive || profile.isStaffSuspended) {
          return '/account-status';
        }
        if (isAdminRoute && !profile.isAdmin) {
          if (profile.isVerifiedSeller) return '/seller';
          if (profile.isPendingSeller) return '/account-status';
          if (profile.isCustomer) return '/';
          return '/account-status';
        }
        if (isSellerRoute && !profile.isVerifiedSeller) {
          if (profile.isAdmin) return '/admin';
          if (profile.isPendingSeller || !profile.isActive) {
            return '/account-status';
          }
          if (profile.isCustomer) return '/';
          return '/account-status';
        }
      }

      if ((path == '/login' || path == '/register') &&
          authUser != null &&
          !isLoadingAuth) {
        if (profile == null || !profile.isActive || profile.isStaffSuspended) {
          return '/account-status';
        }
        if (profile.isAdmin) return '/admin';
        if (profile.isVerifiedSeller) return '/seller';
        if (profile.isPendingSeller) return '/account-status';
        if (profile.isCustomer) {
          return _resolveCustomerNextPath(state.uri.queryParameters['next']);
        }
        return '/account-status';
      }

      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) => CustomerShell(
          currentPath: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const CustomerHomeScreen(),
          ),
          GoRoute(
            path: '/categories',
            builder: (context, state) => CustomerCategoriesScreen(
              initialCategoryId: state.uri.queryParameters['id'],
            ),
          ),
          GoRoute(
            path: '/shops',
            builder: (context, state) => const CustomerShopsScreen(),
          ),
          GoRoute(
            path: '/cart',
            builder: (context, state) =>
                const CustomerBasketScreen(embeddedInShell: true),
          ),
          GoRoute(
            path: '/basket',
            builder: (context, state) =>
                const CustomerBasketScreen(embeddedInShell: true),
          ),
          GoRoute(
            path: '/account',
            builder: (context, state) => const CustomerAccountScreen(),
          ),
          GoRoute(
            path: '/search',
            builder: (context, state) => CustomerSearchScreen(
              initialQuery: state.uri.queryParameters['q'] ?? '',
            ),
          ),
          GoRoute(
            path: '/compare',
            builder: (context, state) => const CustomerCompareScreen(),
          ),
          GoRoute(
            path: '/how-to-use',
            builder: (context, state) => const CustomerTutorialsScreen(),
          ),
          GoRoute(
            path: '/updates',
            builder: (context, state) => const CustomerLocalUpdatesScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/shopping-list',
        builder: (context, state) => const ShoppingListScreen(),
      ),
      GoRoute(
        path: '/checkout',
        builder: (context, state) => const ShoppingCheckoutScreen(),
      ),
      GoRoute(
        path: '/order-confirmation',
        builder: (context, state) {
          final extra = state.extra;
          return OrderConfirmationScreen(
            args: extra is OrderConfirmationArgs ? extra : null,
          );
        },
      ),
      GoRoute(
        path: '/stories/:feedId',
        builder: (context, state) {
          final feedId = state.pathParameters['feedId'] ?? '';
          final extra = state.extra;
          return CustomerStoryReaderScreen(
            feedId: feedId,
            initialStory: extra is BazaarFeedItem ? extra : null,
          );
        },
      ),
      GoRoute(
        path: '/orders/:orderId',
        builder: (context, state) => CustomerOrderDetailScreen(
          orderId: state.pathParameters['orderId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/shops/:shopId',
        builder: (context, state) => CustomerShopDetailScreen(
          shopId: state.pathParameters['shopId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/products/:productId',
        builder: (context, state) => CustomerProductDetailScreen(
          productId: state.pathParameters['productId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginScreen(
          nextPath: state.uri.queryParameters['next'],
          initialRegister: state.uri.queryParameters['mode'] == 'register',
        ),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => LoginScreen(
          nextPath: state.uri.queryParameters['next'],
          initialRegister: true,
        ),
      ),
      GoRoute(
        path: '/account-status',
        builder: (context, state) => const AccountStatusScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminShellScreen(),
      ),
      GoRoute(
        path: '/seller',
        builder: (context, state) => const SellerShellScreen(),
      ),
      GoRoute(
        path: '/seller/ai-assistant',
        builder: (context, state) => const SellerAiAssistantScreen(),
      ),
    ],
  );
});
