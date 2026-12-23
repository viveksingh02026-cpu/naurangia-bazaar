import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';

import 'helpers/fake_repositories.dart';

void main() {
  testWidgets(
      'NaurangiaBazaarApp renders empty marketplace without fake data and toggles Hindi',
      (tester) async {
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
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(null)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('NAURANGIA BAZAAR'), findsWidgets);
    expect(find.text('Your Local Market, Now Digital.'), findsOneWidget);
    expect(find.text('No approved shops are listed yet.'), findsOneWidget);

    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();

    expect(find.text('नौरंगिया बाज़ार'), findsWidgets);
  });
}
