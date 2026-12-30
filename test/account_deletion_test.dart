import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/features/auth/account_status_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_account_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  testWidgets('Customer account shows Privacy Policy and In-App Delete Account option',
      (tester) async {
    final customer = AppUser(
      uid: 'cust-del-1',
      email: 'cust@example.com',
      displayName: 'Test Customer',
      phone: '9876543210',
      role: UserRole.customer,
      shopId: null,
      isActive: true,
    );
    final fakeAuth = FakeAuthRepository(
      initialProfile: customer,
      initialUsers: [customer],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(customer)),
          activeAreasProvider.overrideWith((ref) => Stream.value(const <MarketArea>[])),
          customerOrdersProvider.overrideWith((ref) => Stream.value(const <BazaarOrder>[])),
          userNotificationsProvider.overrideWith((ref) => Stream.value(const <AppNotification>[])),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: CustomerAccountScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Delete Account'), findsOneWidget);
    expect(
      AppConfig.privacyPolicyUrl,
      'https://naurangia-bazaar.pages.dev/privacy-policy',
    );
    expect(
      AppConfig.accountDeletionUrl,
      'https://naurangia-bazaar.pages.dev/account-deletion',
    );
  });

  test('FakeAuthRepository deleteOwnAccount removes customer and blocks admin', () async {
    final customer = AppUser(
      uid: 'cust-1',
      email: 'cust@example.com',
      displayName: 'Cust',
      phone: '9876543210',
      role: UserRole.customer,
      shopId: null,
      isActive: true,
    );
    final repo = FakeAuthRepository(
      initialProfile: customer,
      initialUsers: [customer],
    );
    await repo.deleteOwnAccount();
    expect(await repo.fetchUserProfile('cust-1'), isNull);

    final admin = AppUser(
      uid: 'admin-1',
      email: 'viveksingh02026@gmail.com',
      displayName: 'Admin',
      phone: '9999999999',
      role: UserRole.admin,
      shopId: null,
      isActive: true,
    );
    final adminRepo = FakeAuthRepository(initialProfile: admin);
    await expectLater(
      () => adminRepo.deleteOwnAccount(),
      throwsException,
    );
  });

  testWidgets('AccountStatusScreen avoids empty () when profile and email are missing',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          firebaseAuthStateProvider.overrideWith((ref) => Stream.value(null)),
          currentUserProfileProvider.overrideWith((ref) => Stream.value(null)),
          publicSettingsProvider.overrideWith((ref) => Stream.value(const AppSettings())),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: AccountStatusScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Account Not Assigned Yet'), findsOneWidget);
    expect(find.textContaining('Your sign-in (unknown)'), findsOneWidget);
  });
}
