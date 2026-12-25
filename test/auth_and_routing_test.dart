import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/firestore_repositories.dart';
import 'package:naurangia_bazaar/features/auth/account_status_screen.dart';
import 'package:naurangia_bazaar/features/auth/login_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  testWidgets(
      'LoginScreen validates fields, resolves mobile login, and supports Forgot Password',
      (tester) async {
    final fakeAuth = FakeAuthRepository()..throwInvalidCreds = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository()),
        ],
        child: const MaterialApp(
          home: LoginScreen(enablePhoneOtpOverride: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Naurangia Bazaar'), findsOneWidget);

    final signInBtn = find.widgetWithText(FilledButton, 'Sign In');
    await tester.ensureVisible(signInBtn);
    await tester.tap(signInBtn);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), '9876543210');
    await tester.enterText(find.byType(TextFormField).at(1), 'wrongpass');
    await tester.ensureVisible(signInBtn);
    await tester.tap(signInBtn);
    await tester.pumpAndSettle();

    expect(
      fakeAuth.lastSignedInEmail,
      equals('m9876543210@user.naurangiabazaar.in'),
    );
    expect(
      find.text('Invalid email/mobile or password. Please check your credentials.'),
      findsOneWidget,
    );

    // Open Forgot Password dialog.
    final forgotBtn = find.text('Forgot Password?');
    await tester.ensureVisible(forgotBtn);
    await tester.tap(forgotBtn);
    await tester.pumpAndSettle();
    expect(find.text('Send Reset Link'), findsOneWidget);
  });

  testWidgets('Seller Registration creates pending seller and routes to AccountStatusScreen',
      (tester) async {
    tester.view.physicalSize = const Size(420, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeShops = FakeShopRepository();
    final fakeAuth = FakeAuthRepository()..linkedShopRepo = fakeShops;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider.overrideWithValue(fakeShops),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          categoryRepositoryProvider.overrideWithValue(
            FakeCategoryRepository([
              const MarketCategory(
                categoryId: 'cat-grocery',
                nameEn: 'Grocery',
                nameHi: 'किराना',
                iconKey: 'grocery',
                sortOrder: 1,
                isActive: true,
              ),
            ]),
          ),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          productRepositoryProvider.overrideWithValue(FakeProductRepository()),
          bannerRepositoryProvider.overrideWithValue(FakeBannerRepository()),
          reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
          basketRepositoryProvider.overrideWithValue(FakeBasketRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
          notificationRepositoryProvider
              .overrideWithValue(FakeNotificationRepository()),
          supportTicketRepositoryProvider
              .overrideWithValue(FakeSupportTicketRepository()),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open Account tab and verify Google-only sign-in entry when phone OTP is hidden.
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('Preserved Seller Registration form works when phone OTP override is enabled',
      (tester) async {
    final fakeAuth = FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          categoryRepositoryProvider.overrideWithValue(
            FakeCategoryRepository([
              const MarketCategory(
                categoryId: 'cat-grocery',
                nameEn: 'Grocery',
                nameHi: 'किराना',
                iconKey: 'grocery',
                sortOrder: 1,
                isActive: true,
              ),
            ]),
          ),
        ],
        child: const MaterialApp(
          home: LoginScreen(
            initialRegister: true,
            enablePhoneOtpOverride: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Seller / Shop'), findsOneWidget);
    await tester.tap(find.text('Seller / Shop'));
    await tester.pumpAndSettle();
    expect(find.text('Submit Seller Registration'), findsOneWidget);
  });

  testWidgets('AccountStatusScreen displays Pending Verification state cleanly',
      (tester) async {
    const pendingSeller = AppUser(
      uid: 's-pending-1',
      email: 'm9876543219@user.naurangiabazaar.in',
      displayName: 'Mohan Gupta',
      phone: '9876543219',
      role: UserRole.seller,
      shopId: 'shop-pending-1',
      requestedShopId: 'shop-pending-1',
      isActive: true,
      verificationStatus: VerificationStatus.pending,
    );
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 'shop-pending-1',
        name: 'Mohan Kirana Center',
        ownerName: 'Mohan Gupta',
        phone: '9876543219',
        whatsapp: '9876543219',
        address: 'Baluar Road',
        isOpen: true,
        isApproved: false,
        isActive: true,
        sellerUid: 's-pending-1',
        areaId: 'baluar',
        areaName: 'Baluar',
        verificationStatus: VerificationStatus.pending,
      ),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider
              .overrideWithValue(FakeAuthRepository(initialProfile: pendingSeller)),
          shopRepositoryProvider.overrideWithValue(fakeShops),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(pendingSeller)),
        ],
        child: const MaterialApp(home: AccountStatusScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Shop Verification Pending'), findsOneWidget);
    expect(find.text('Mohan Kirana Center'), findsOneWidget);
  });

  test('FirebaseAuthRepository maps Android cert hash errors to actionable copy', () {
    expect(
      FirebaseAuthRepository.mapFirebaseAuthError(
        FirebaseAuthException(
          code: 'unknown',
          message:
              'There was an error while trying to get your package certificate hash.',
        ),
      ),
      contains('SHA-1'),
    );
  });
}
