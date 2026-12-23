import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/firestore_repositories.dart';
import 'package:naurangia_bazaar/features/auth/login_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  testWidgets('LoginScreen validates empty fields and displays auth errors',
      (tester) async {
    final fakeAuth = FakeAuthRepository()..throwInvalidCreds = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
        ],
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign In').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'seller@naurangia.in',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'wrongpass',
    );
    await tester.tap(find.text('Sign In').last);
    await tester.pumpAndSettle();

    expect(fakeAuth.lastSignedInEmail, equals('seller@naurangia.in'));
    expect(
      find.text('Invalid email or password. Please check your credentials.'),
      findsOneWidget,
    );
  });

  testWidgets('Unauthenticated user sees public entry and can open /login',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final fakeAuth = FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeAuth),
          shopRepositoryProvider.overrideWithValue(FakeShopRepository()),
          categoryRepositoryProvider
              .overrideWithValue(FakeCategoryRepository()),
          productRepositoryProvider.overrideWithValue(FakeProductRepository()),
          settingsRepositoryProvider
              .overrideWithValue(FakeSettingsRepository()),
          basketRepositoryProvider.overrideWithValue(FakeBasketRepository()),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(null)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsOneWidget);
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Naurangia Bazaar Account'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
  });

  test('FirebaseAuthRepository maps Android cert hash errors to actionable copy',
      () {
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
    expect(
      FirebaseAuthRepository.mapFirebaseAuthError(
        FirebaseAuthException(code: 'invalid-cert-hash'),
      ),
      contains('SHA-1'),
    );
  });
}
