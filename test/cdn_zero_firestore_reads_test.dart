import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/app.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/cdn_catalog_repository.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_home_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_product_detail_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_search_screen.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_shop_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_repositories.dart';

class _ReadTracker {
  int count = 0;
  Never fail(String op) {
    count += 1;
    throw StateError('Unexpected Firestore read in USE_CDN_CATALOG=true: $op');
  }
}

class _CountingAreaRepo extends FakeAreaRepository {
  _CountingAreaRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<MarketArea>> watchActiveAreas() => tracker.fail('watchActiveAreas');
}

class _CountingShopRepo extends FakeShopRepository {
  _CountingShopRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<Shop>> watchPublicShops() => tracker.fail('watchPublicShops');
}

class _CountingProductRepo extends FakeProductRepository {
  _CountingProductRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<Product>> watchPublicProducts() =>
      tracker.fail('watchPublicProducts');
}

class _CountingCategoryRepo extends FakeCategoryRepository {
  _CountingCategoryRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<MarketCategory>> watchActiveCategories() =>
      tracker.fail('watchActiveCategories');
}

class _CountingBannerRepo extends FakeBannerRepository {
  _CountingBannerRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<AdBanner>> watchActiveBanners() =>
      tracker.fail('watchActiveBanners');
}

class _CountingSettingsRepo extends FakeSettingsRepository {
  _CountingSettingsRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<AppSettings> watchPublicSettings() =>
      tracker.fail('watchPublicSettings');
}

class _CountingReviewRepo extends FakeReviewRepository {
  _CountingReviewRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<Review>> watchPublicReviews() => tracker.fail('watchPublicReviews');
}

class _CountingSpotlightRepo extends FakeSpotlightRepository {
  _CountingSpotlightRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<DailySpotlight> watchDailySpotlight() =>
      tracker.fail('watchDailySpotlight');
}

class _CountingFeedRepo extends FakeBazaarFeedRepository {
  _CountingFeedRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<BazaarFeedItem>> watchPublishedFeedByType(
    BazaarFeedType type, {
    int limit = 20,
  }) =>
      tracker.fail('watchPublishedFeedByType');
}

class _CountingNotificationRepo extends FakeNotificationRepository {
  _CountingNotificationRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<AppNotification>> watchUserNotifications({
    required String uid,
    required UserRole role,
    String? shopId,
  }) =>
      tracker.fail('watchUserNotifications');
}

class _CountingTicketRepo extends FakeSupportTicketRepository {
  _CountingTicketRepo(this.tracker);
  final _ReadTracker tracker;
  @override
  Stream<List<SupportTicket>> watchUserTickets(String uid) =>
      tracker.fail('watchUserTickets');
}

void main() {
  testWidgets(
      'USE_CDN_CATALOG=true serves Home, Area filter, Shops, Shop Detail, Product Detail, Search & Refresh with 0 Firestore reads',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final tracker = _ReadTracker();
    final requestedPaths = <String>[];
    var downloadedBytes = 0;

    http.Response jsonUtf8(Map<String, dynamic> body) {
      final bytes = utf8.encode(jsonEncode(body));
      downloadedBytes += bytes.length;
      return http.Response.bytes(
        bytes,
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    }

    final mockClient = MockClient((req) async {
      requestedPaths.add(req.url.path);
      switch (req.url.path) {
        case '/data/manifest.json':
          return jsonUtf8({
            'version': 'abc123',
            'publishedAt': '2026-12-28T21:00:00.000Z',
          });
        case '/data/categories.json':
          return jsonUtf8({
            'categories': [
              {
                'categoryId': 'cat-grocery',
                'nameEn': 'Grocery',
                'nameHi': 'किराना',
                'iconKey': 'grocery',
                'sortOrder': 1,
              },
            ],
          });
        case '/data/daily_spotlight.json':
          return jsonUtf8({
            'shopOfTheDay': {
              'shopId': 'shop-1',
              'shopName': 'Verma Kirana',
              'area': 'naurangia',
              'tagline': 'Trusted local store',
              'imageUrl': '',
              'isActive': true,
            },
            'productOfTheDay': {
              'productId': '',
              'shopId': '',
              'shopName': '',
              'productName': '',
              'price': 0,
              'mrp': 0,
              'imageUrl': '',
              'isActive': false,
            },
          });
        case '/data/bazaar_feed.json':
          return jsonUtf8({
            'items': [
              {
                'feedId': 'story-1',
                'type': 'seller_story',
                'title': 'Verma Kirana Journey',
                'summary': 'Serving Naurangia since 2010',
                'area': 'naurangia',
                'isPublished': true,
                'priority': 1,
              },
            ],
          });
        case '/data/areas_list.json':
          return jsonUtf8({
            'areas': [
              {
                'areaId': 'naurangia',
                'nameEn': 'Naurangia',
                'nameHi': 'नौरंगिया',
                'pinCode': '274304',
                'sortOrder': 1,
              },
              {
                'areaId': 'baluar',
                'nameEn': 'Baluar',
                'nameHi': 'बलुआर',
                'pinCode': '274305',
                'sortOrder': 2,
              },
            ],
          });
        case '/data/banners.json':
          return jsonUtf8({
            'banners': [
              {
                'bannerId': 'b-1',
                'title': 'Festive Mega Offer',
                'titleHi': 'त्योहार महा ऑफर',
                'subtitle': 'Save on Naurangia essentials',
                'badgeText': 'OFFER',
                'imageUrl': '',
                'thumbUrl': '',
                'targetType': 'shops',
                'targetId': '',
                'sortOrder': 1,
                'isActive': true,
              },
            ],
          });
        case '/data/areas/naurangia.json':
          return jsonUtf8({
            'areaId': 'naurangia',
            'shops': [
              {
                'shopId': 'shop-1',
                'areaId': 'naurangia',
                'areaName': 'Naurangia',
                'categoryId': 'cat-grocery',
                'categoryName': 'Grocery',
                'name': 'Verma Kirana',
                'nameHi': 'वर्मा किराना',
                'address': 'Main Chauraha',
                'phone': '9876543210',
                'whatsapp': '9876543210',
                'isOpen': true,
                'ratingAvg': 4.8,
                'ratingCount': 24,
                'photoUrl': '',
                'thumbUrl': '',
                'posterUrl': '',
              },
            ],
          });
        case '/data/areas/baluar.json':
          return jsonUtf8({
            'areaId': 'baluar',
            'shops': [
              {
                'shopId': 'shop-2',
                'areaId': 'baluar',
                'areaName': 'Baluar',
                'categoryId': 'cat-grocery',
                'categoryName': 'Grocery',
                'name': 'Gupta General Store',
                'nameHi': 'गुप्ता जनरल स्टोर',
                'address': 'Station Road',
                'phone': '9123456780',
                'whatsapp': '9123456780',
                'isOpen': true,
                'ratingAvg': 4.5,
                'ratingCount': 10,
                'photoUrl': '',
                'thumbUrl': '',
                'posterUrl': '',
              },
            ],
          });
        case '/data/catalogs/shop-1.json':
          return jsonUtf8({
            'shopId': 'shop-1',
            'products': [
              {
                'productId': 'p-1',
                'shopId': 'shop-1',
                'name': 'Mustard Oil',
                'nameHi': 'सरसों तेल',
                'brand': 'Fortune',
                'categoryId': 'cat-grocery',
                'price': 155,
                'mrp': 180,
                'quantity': 1,
                'unit': 'L',
                'stockStatus': 'in_stock',
                'photoUrl': '',
                'thumbUrl': '',
              },
            ],
          });
        case '/data/catalogs/shop-2.json':
          return jsonUtf8({
            'shopId': 'shop-2',
            'products': [
              {
                'productId': 'p-2',
                'shopId': 'shop-2',
                'name': 'Iodized Salt',
                'nameHi': 'टाटा नमक',
                'brand': 'Tata',
                'categoryId': 'cat-grocery',
                'price': 28,
                'mrp': 30,
                'quantity': 1,
                'unit': 'kg',
                'stockStatus': 'in_stock',
                'photoUrl': '',
                'thumbUrl': '',
              },
            ],
          });
        default:
          return http.Response('Not found', 404);
      }
    });

    final cdnRepo = CdnCatalogRepository(
      baseUrl: 'https://naurangia-bazaar.pages.dev',
      httpClient: mockClient,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          useCdnCatalogProvider.overrideWithValue(true),
          enableOrdersProvider.overrideWithValue(false),
          cdnBaseUrlProvider.overrideWithValue('https://naurangia-bazaar.pages.dev'),
          cdnCatalogRepositoryProvider.overrideWithValue(cdnRepo),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          areaRepositoryProvider.overrideWithValue(_CountingAreaRepo(tracker)),
          shopRepositoryProvider.overrideWithValue(_CountingShopRepo(tracker)),
          productRepositoryProvider
              .overrideWithValue(_CountingProductRepo(tracker)),
          categoryRepositoryProvider
              .overrideWithValue(_CountingCategoryRepo(tracker)),
          bannerRepositoryProvider
              .overrideWithValue(_CountingBannerRepo(tracker)),
          settingsRepositoryProvider
              .overrideWithValue(_CountingSettingsRepo(tracker)),
          reviewRepositoryProvider
              .overrideWithValue(_CountingReviewRepo(tracker)),
          spotlightRepositoryProvider
              .overrideWithValue(_CountingSpotlightRepo(tracker)),
          bazaarFeedRepositoryProvider
              .overrideWithValue(_CountingFeedRepo(tracker)),
          basketRepositoryProvider.overrideWithValue(FakeBasketRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
          notificationRepositoryProvider
              .overrideWithValue(_CountingNotificationRepo(tracker)),
          supportTicketRepositoryProvider
              .overrideWithValue(_CountingTicketRepo(tracker)),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(null)),
        ],
        child: const NaurangiaBazaarApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 0. First launch without saved area fetches ONLY manifest, areas_list, categories, banners, spotlight & feed and prompts user to choose area.
    expect(
      requestedPaths.toSet(),
      equals({
        '/data/manifest.json',
        '/data/areas_list.json',
        '/data/categories.json',
        '/data/banners.json',
        '/data/daily_spotlight.json',
        '/data/bazaar_feed.json',
      }),
    );
    expect(find.text('Select Area / Village'), findsOneWidget);
    expect(find.text('All Areas'), findsNothing);
    expect(requestedPaths, isNot(contains('/data/areas/naurangia.json')));
    expect(requestedPaths, isNot(contains('/data/areas/baluar.json')));

    // Verify CDN banner renders in Home PageView carousel with 0 Firestore reads.
    await tester.drag(find.byType(PageView).first, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('Festive Mega Offer'), findsOneWidget);

    // 1. Selecting Naurangia loads ONLY Naurangia shops & products (0 Firestore reads).
    await tester.tap(find.widgetWithText(FilledButton, 'Naurangia'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mustard Oil'), findsWidgets);
    expect(find.byTooltip('Cart'), findsNothing);
    expect(find.text('Add +'), findsNothing);
    expect(requestedPaths, contains('/data/areas/naurangia.json'));
    expect(requestedPaths, contains('/data/catalogs/shop-1.json'));
    expect(requestedPaths, isNot(contains('/data/areas/baluar.json')));
    expect(requestedPaths, isNot(contains('/data/catalogs/shop-2.json')));

    // 2. Switching to Baluar loads ONLY Baluar shops + products from CDN.
    final baluarChip = find.widgetWithText(ChoiceChip, 'Baluar');
    await tester.scrollUntilVisible(
      baluarChip,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(baluarChip);
    await tester.pumpAndSettle();
    expect(find.textContaining('Iodized Salt'), findsWidgets);
    expect(find.textContaining('Mustard Oil'), findsNothing);
    expect(requestedPaths, contains('/data/areas/baluar.json'));
    expect(requestedPaths, contains('/data/catalogs/shop-2.json'));

    // 3. Shops tab + Shop Detail screen read from CDN.
    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    expect(find.text('Gupta General Store'), findsOneWidget);
    await tester.tap(find.text('Gupta General Store'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomerShopDetailScreen), findsOneWidget);

    final shopProductFinder = find.descendant(
      of: find.byType(CustomerShopDetailScreen),
      matching: find.textContaining('Iodized Salt'),
    );
    await tester.scrollUntilVisible(
      shopProductFinder,
      150,
      scrollable: find.descendant(
        of: find.byType(CustomerShopDetailScreen),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.ensureVisible(shopProductFinder.first);
    await tester.pumpAndSettle();

    // 4. Product Detail screen reads from CDN.
    await tester.tap(shopProductFinder.first);
    await tester.pumpAndSettle();
    expect(find.byType(CustomerProductDetailScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CustomerProductDetailScreen),
        matching: find.textContaining('₹28'),
      ),
      findsWidgets,
    );

    // Back to root and open Home.
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    // 5. Pull-to-refresh invalidates CDN freshness & re-fetches from CDN.
    final prevRequestCount = requestedPaths.length;
    await tester.fling(
      find.descendant(
        of: find.byType(CustomerHomeScreen),
        matching: find.byType(ListView),
      ).first,
      const Offset(0, 320),
      1000,
    );
    await tester.pumpAndSettle();
    expect(requestedPaths.length, greaterThan(prevRequestCount));

    // 6. Search screen filters ONLY inside the chosen area (Baluar) with 0 Firestore reads.
    await tester.scrollUntilVisible(
      find.text('Trending Products'),
      -200,
      scrollable: find.descendant(
        of: find.byType(CustomerHomeScreen),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.ensureVisible(find.text('View All').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View All').first);
    await tester.pumpAndSettle();
    expect(find.byType(CustomerSearchScreen), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(CustomerSearchScreen),
        matching: find.byType(TextField),
      ).first,
      'Mustard',
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(CustomerSearchScreen),
        matching: find.textContaining('Mustard Oil'),
      ),
      findsNothing,
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(CustomerSearchScreen),
        matching: find.byType(TextField),
      ).first,
      'Salt',
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(CustomerSearchScreen),
        matching: find.textContaining('Iodized Salt'),
      ),
      findsWidgets,
    );

    expect(tracker.count, 0);
    // Only areas_list + chosen area(s) + chosen area's shop catalogs fetched.
    expect(requestedPaths.length, greaterThanOrEqualTo(5));
    expect(downloadedBytes, greaterThan(0));
  });
}
