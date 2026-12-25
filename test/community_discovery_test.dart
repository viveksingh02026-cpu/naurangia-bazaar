import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/auth_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/utils/youtube_utils.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';
import 'package:naurangia_bazaar/features/admin/tabs/admin_spotlight_and_feed_tab.dart';
import 'package:naurangia_bazaar/features/auth/login_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/community_feed_screens.dart';
import 'package:naurangia_bazaar/features/customer/widgets/community_discovery_widgets.dart';

import 'helpers/fake_repositories.dart';

void main() {
  group('Auth Feature Flag & Google-Only Login Layout', () {
    test('kEnablePhoneOtpLogin defaults to false', () {
      expect(kEnablePhoneOtpLogin, isFalse);
    });

    testWidgets(
      'LoginScreen keeps Seller Login ID & Password visible alongside Google Sign-In while hiding Mobile OTP and Create Account',
      (tester) async {
        final fakeAuth = FakeAuthRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(fakeAuth),
            ],
            child: MaterialApp.router(
              routerConfig: GoRouter(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (_, _) => const LoginScreen(),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('Shop Seller / Admin Login'), findsOneWidget);
        expect(find.text('Seller Login ID / Email *'), findsOneWidget);
        expect(find.text('Password *'), findsOneWidget);
        expect(find.text('Forgot Password?'), findsOneWidget);
        expect(find.text('Sign In with Login ID'), findsOneWidget);

        expect(find.text('Mobile OTP'), findsNothing);
        expect(find.text('Send OTP'), findsNothing);
        expect(find.text('Create Account'), findsNothing);
        expect(find.text('Mobile Number (10 digits) *'), findsNothing);
        expect(find.text('OR'), findsNothing);
      },
    );

    testWidgets(
      'Shop Seller can sign in using Login ID and Password while kEnablePhoneOtpLogin is false',
      (tester) async {
        const sellerUser = AppUser(
          uid: 'seller-1',
          displayName: 'Verma Kirana Owner',
          email: 'm9876543210@user.naurangiabazaar.in',
          phone: '9876543210',
          role: UserRole.seller,
          shopId: 'shop-1',
          isActive: true,
          verificationStatus: VerificationStatus.approved,
        );
        final fakeAuth = FakeAuthRepository(initialUsers: [sellerUser]);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(fakeAuth),
            ],
            child: MaterialApp.router(
              routerConfig: GoRouter(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (_, _) => const LoginScreen(),
                  ),
                  GoRoute(
                    path: '/seller',
                    builder: (_, _) => const Scaffold(
                      body: Center(child: Text('Seller Panel')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField).at(0), '9876543210');
        await tester.enterText(find.byType(TextFormField).at(1), 'sellerpass1');
        final sellerSignInBtn = find.text('Sign In with Login ID');
        await tester.ensureVisible(sellerSignInBtn);
        await tester.tap(sellerSignInBtn);
        await tester.pumpAndSettle();

        expect(
          fakeAuth.lastSignedInEmail,
          'm9876543210@user.naurangiabazaar.in',
        );
        expect(find.text('Seller Panel'), findsOneWidget);
      },
    );

    testWidgets(
      'LoginScreen keeps Phone/OTP and OR divider functional when flag is true',
      (tester) async {
        final fakeAuth = FakeAuthRepository();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(fakeAuth),
            ],
            child: MaterialApp.router(
              routerConfig: GoRouter(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (_, _) =>
                        const LoginScreen(enablePhoneOtpOverride: true),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('OR'), findsOneWidget);
        expect(find.text('Sign in with Google'), findsOneWidget);
      },
    );
  });

  group('YoutubeUtils Parser & Thumbnail Helper', () {
    test('extractVideoId handles standard, short, shorts, and embed URLs', () {
      expect(
        YoutubeUtils.extractVideoId(
          'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        ),
        'dQw4w9WgXcQ',
      );
      expect(
        YoutubeUtils.extractVideoId(
          'https://youtu.be/dQw4w9WgXcQ?si=sharetoken',
        ),
        'dQw4w9WgXcQ',
      );
      expect(
        YoutubeUtils.extractVideoId(
          'https://youtube.com/shorts/9bZkp7q19f0?feature=share',
        ),
        '9bZkp7q19f0',
      );
      expect(
        YoutubeUtils.extractVideoId(
          'https://m.youtube.com/embed/kJQP7kiw5Fk',
        ),
        'kJQP7kiw5Fk',
      );
      expect(
        YoutubeUtils.extractVideoId('https://example.com/video/123'),
        isNull,
      );
      expect(YoutubeUtils.extractVideoId(''), isNull);
    });

    test('thumbnailUrl generates YouTube hqdefault thumbnail URL', () {
      expect(
        YoutubeUtils.thumbnailUrl('https://youtu.be/dQw4w9WgXcQ'),
        'https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
      );
      expect(
        YoutubeUtils.thumbnailUrl('https://invalid.example/page'),
        isNull,
      );
    });
  });

  group('DailySpotlight & BazaarFeedItem Models', () {
    test('DailySpotlight discount and active states compute accurately', () {
      const empty = DailySpotlight();
      expect(empty.hasAnyActive, isFalse);

      const spotlight = DailySpotlight(
        shopOfTheDay: SpotlightShop(
          shopId: 'shop-1',
          shopName: 'Gupta Kirana',
          area: 'Naurangia',
          isActive: true,
        ),
        productOfTheDay: SpotlightProduct(
          productId: 'prod-1',
          shopId: 'shop-1',
          shopName: 'Gupta Kirana',
          productName: 'Basmati Rice 5kg',
          price: 400,
          mrp: 500,
          area: 'Naurangia',
          isActive: true,
        ),
      );
      expect(spotlight.hasAnyActive, isTrue);
      expect(spotlight.productOfTheDay.hasDiscount, isTrue);
      expect(spotlight.productOfTheDay.discountPercent, 20);
    });

    test('BazaarFeedItem matchesArea handles all and area matching cleanly', () {
      const allItem = BazaarFeedItem(
        feedId: 'f1',
        type: BazaarFeedType.localUpdate,
        title: 'Market Open Early',
        area: 'all',
      );
      const naurangiaItem = BazaarFeedItem(
        feedId: 'f2',
        type: BazaarFeedType.localUpdate,
        title: 'New Dairy Opened',
        area: 'Naurangia',
      );

      expect(allItem.matchesArea('baluar'), isTrue);
      expect(naurangiaItem.matchesArea('naurangia'), isTrue);
      expect(naurangiaItem.matchesArea('baluar'), isFalse);
    });
  });

  group('Customer Discovery Widgets & Screens', () {
    testWidgets(
      'Customer discovery sections render spotlight, stories, tutorials, and area-filtered updates',
      (tester) async {
        final fakeSpotlight = FakeSpotlightRepository(
          const DailySpotlight(
            shopOfTheDay: SpotlightShop(
              shopId: 'shop-1',
              shopName: 'Mishra Electronics',
              area: 'Naurangia',
              tagline: 'Best appliances in Chauraha',
              isActive: true,
            ),
            productOfTheDay: SpotlightProduct(
              productId: 'prod-1',
              shopId: 'shop-1',
              shopName: 'Mishra Electronics',
              productName: 'LED Bulb Pack',
              price: 160,
              mrp: 200,
              area: 'Naurangia',
              isActive: true,
            ),
          ),
        );

        final fakeFeed = FakeBazaarFeedRepository([
          BazaarFeedItem(
            feedId: 'story-1',
            type: BazaarFeedType.sellerStory,
            title: 'Mishra Ji Journey',
            summary: 'Serving Naurangia for 15 years.',
            content: 'Started with a small counter in Naurangia Chauraha.',
            linkedShopId: 'shop-1',
            area: 'Naurangia',
            isPublished: true,
            priority: 5,
            createdAt: DateTime(2026, 12, 20),
          ),
          BazaarFeedItem(
            feedId: 'upd-1',
            type: BazaarFeedType.localUpdate,
            title: 'New Sweet Corner Opened',
            summary: 'Fresh sweets near Naurangia bus stand.',
            area: 'naurangia',
            isPublished: true,
            priority: 4,
            createdAt: DateTime(2026, 12, 24),
          ),
          BazaarFeedItem(
            feedId: 'upd-2',
            type: BazaarFeedType.localUpdate,
            title: 'Baluar Grain Mandi Timing',
            summary: 'Special morning opening in Baluar.',
            area: 'baluar',
            isPublished: true,
            priority: 3,
            createdAt: DateTime(2026, 12, 23),
          ),
          BazaarFeedItem(
            feedId: 'tut-1',
            type: BazaarFeedType.howToUse,
            title: 'How to Compare Shop Prices',
            summary: 'Compare nearby kirana rates in seconds.',
            youtubeUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
            isPublished: true,
            priority: 10,
            createdAt: DateTime(2026, 12, 22),
          ),
        ]);

        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    DailySpotlightSection(),
                    SellerStoriesStrip(),
                    CompactHowToUseCard(),
                    LocalUpdatesHomeSection(),
                  ],
                ),
              ),
            ),
            GoRoute(
              path: '/stories/:feedId',
              builder: (_, state) => CustomerStoryReaderScreen(
                feedId: state.pathParameters['feedId'] ?? '',
                initialStory: state.extra as BazaarFeedItem?,
              ),
            ),
            GoRoute(
              path: '/how-to-use',
              builder: (_, _) => const Scaffold(
                body: CustomerTutorialsScreen(),
              ),
            ),
            GoRoute(
              path: '/updates',
              builder: (_, _) => const Scaffold(
                body: CustomerLocalUpdatesScreen(),
              ),
            ),
            GoRoute(
              path: '/shops/:shopId',
              builder: (_, state) => Scaffold(
                body: Center(
                  child: Text('Shop ${state.pathParameters['shopId']}'),
                ),
              ),
            ),
            GoRoute(
              path: '/products/:productId',
              builder: (_, state) => Scaffold(
                body: Center(
                  child: Text('Product ${state.pathParameters['productId']}'),
                ),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              spotlightRepositoryProvider.overrideWithValue(fakeSpotlight),
              bazaarFeedRepositoryProvider.overrideWithValue(fakeFeed),
              publicShopsProvider.overrideWith((_) => Stream.value(const [])),
              publicProductsProvider.overrideWith((_) => Stream.value(const [])),
              activeAreasProvider.overrideWith((_) => Stream.value(const [])),
              selectedAreaIdProvider.overrideWith(
                _FixedNaurangiaAreaNotifier.new,
              ),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        // Today's Highlights visible with discount & shop
        expect(find.text('Mishra Electronics'), findsWidgets);
        expect(find.text('LED Bulb Pack'), findsOneWidget);
        expect(find.text('-20%'), findsOneWidget);

        // Area filtering hides Baluar update while showing Naurangia update
        expect(find.text('New Sweet Corner Opened'), findsOneWidget);
        expect(find.text('Baluar Grain Mandi Timing'), findsNothing);

        // Tap Seller Story -> opens Story Reader with Visit Shop button
        await tester.ensureVisible(find.text('Mishra Ji Journey'));
        await tester.tap(find.text('Mishra Ji Journey'));
        await tester.pumpAndSettle();

        expect(
          find.text('Started with a small counter in Naurangia Chauraha.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Visit Shop'));
        await tester.pumpAndSettle();
        expect(find.text('Shop shop-1'), findsOneWidget);

        // Return to Home and open How to Use guides
        router.go('/');
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('How to Use App'));
        await tester.tap(find.text('How to Use App'));
        await tester.pumpAndSettle();
        expect(find.text('How to Compare Shop Prices'), findsOneWidget);
        expect(find.text('Watch Video'), findsOneWidget);

        // Navigate to See All Local Updates and toggle All Areas
        router.go('/updates');
        await tester.pumpAndSettle();
        expect(find.text('New Sweet Corner Opened'), findsOneWidget);
        expect(find.text('Baluar Grain Mandi Timing'), findsNothing);

        await tester.tap(find.text('All Areas'));
        await tester.pumpAndSettle();
        expect(find.text('Baluar Grain Mandi Timing'), findsOneWidget);
      },
    );
  });

  group('AdminSpotlightAndFeedTab', () {
    testWidgets(
      'displays Daily Picks, Stories & Updates, and How to Use (YouTube) tabs',
      (tester) async {
        final fakeSpotlight = FakeSpotlightRepository(const DailySpotlight());
        final fakeFeed = FakeBazaarFeedRepository([
          const BazaarFeedItem(
            feedId: 'story-a',
            type: BazaarFeedType.sellerStory,
            title: 'Verma Kirana Story',
            area: 'Naurangia',
            isPublished: true,
          ),
          const BazaarFeedItem(
            feedId: 'guide-a',
            type: BazaarFeedType.howToUse,
            title: 'Searching Local Shops',
            youtubeUrl: 'https://youtu.be/dQw4w9WgXcQ',
            priority: 8,
            isPublished: true,
          ),
        ]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              spotlightRepositoryProvider.overrideWithValue(fakeSpotlight),
              bazaarFeedRepositoryProvider.overrideWithValue(fakeFeed),
              adminShopsProvider.overrideWith((_) => Stream.value(const [])),
              adminProductsProvider.overrideWith((_) => Stream.value(const [])),
              adminAreasProvider.overrideWith((_) => Stream.value(const [])),
              activeAreasProvider.overrideWith((_) => Stream.value(const [])),
              currentUserProfileProvider.overrideWith(
                (_) => Stream.value(
                  const AppUser(
                    uid: 'admin-1',
                    displayName: 'Admin',
                    email: 'admin@naurangiabazaar.in',
                    phone: '',
                    role: UserRole.admin,
                    shopId: '',
                    isActive: true,
                  ),
                ),
              ),
              appStringsProvider.overrideWithValue(const AppStrings('en')),
            ],
            child: const MaterialApp(
              home: Scaffold(
                body: AdminSpotlightAndFeedTab(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bazaar Spotlight & Feed'), findsOneWidget);
        expect(find.text('Daily Picks'), findsOneWidget);
        expect(find.text('Stories & Updates'), findsOneWidget);
        expect(find.text('How to Use (YouTube)'), findsOneWidget);

        // Switch to Stories & Updates tab
        await tester.tap(find.text('Stories & Updates'));
        await tester.pumpAndSettle();
        expect(find.text('Verma Kirana Story'), findsOneWidget);

        // Switch to How to Use (YouTube) tab & verify Video Guide dialog live ID
        await tester.tap(find.text('How to Use (YouTube)'));
        await tester.pumpAndSettle();
        expect(find.text('Searching Local Shops'), findsOneWidget);
        expect(find.text('Priority 8'), findsOneWidget);

        await tester.tap(find.text('Add Video Guide'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'YouTube URL *'),
          'https://youtube.com/shorts/9bZkp7q19f0',
        );
        await tester.pumpAndSettle();
        expect(find.text('Extracted Video ID: 9bZkp7q19f0'), findsOneWidget);
      },
    );
  });
}

class _FixedNaurangiaAreaNotifier extends SelectedAreaNotifier {
  @override
  String build() => 'naurangia';
}
