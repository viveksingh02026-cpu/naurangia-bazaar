import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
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
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(null)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Naurangia'), findsWidgets);
    expect(find.text('Bazaar'), findsWidgets);
    expect(find.text('Apna Bazaar, Ab Apne Mobile Par.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('No verified shops found in this area yet.'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text('No verified shops found in this area yet.'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('हि'));
    await tester.pumpAndSettle();

    expect(find.text('नौरंगिया'), findsWidgets);
    expect(find.text('बाज़ार'), findsWidgets);
  });
}
