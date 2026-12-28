import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:naurangia_bazaar/core/repositories/cdn_catalog_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('caches areas for 24h and falls back to stale cache when offline', () async {
    var shouldFail = false;
    var networkCalls = 0;
    var now = DateTime.utc(2026, 12, 28, 3, 0);

    final client = MockClient((req) async {
      networkCalls += 1;
      if (shouldFail) {
        return http.Response('offline', 503);
      }
      return http.Response(
        jsonEncode({
          'areas': [
            {
              'areaId': 'naurangia',
              'nameEn': 'Naurangia',
              'nameHi': 'नौरंगिया',
              'sortOrder': 1,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final repo = CdnCatalogRepository(
      baseUrl: 'https://naurangia-bazaar.pages.dev',
      httpClient: client,
      clock: () => now,
    );

    // 1. Initial load fetches from network.
    final r1 = await repo.fetchAreas();
    expect(networkCalls, 1);
    expect(r1.isFromCache, isFalse);
    expect(r1.isStaleFallback, isFalse);
    expect(r1.data.first.areaId, 'naurangia');

    // 2. Within 24h returns fresh cache (0 extra network calls).
    now = now.add(const Duration(hours: 20));
    final r2 = await repo.fetchAreas();
    expect(networkCalls, 1);
    expect(r2.isFromCache, isTrue);
    expect(r2.isStaleFallback, isFalse);
    expect(r2.data.length, 1);

    // 3. After 24h when offline/CDN fails -> returns STALE cache, NOT empty screen!
    shouldFail = true;
    now = now.add(const Duration(hours: 10));
    final r3 = await repo.fetchAreas();
    expect(networkCalls, 2);
    expect(r3.isFromCache, isTrue);
    expect(r3.isStaleFallback, isTrue);
    expect(r3.data.first.nameEn, 'Naurangia');
  });

  test('caches shop catalog for 3h and supports offline-safe local search', () async {
    var networkCalls = 0;
    var now = DateTime.utc(2026, 12, 28, 3, 0);

    final client = MockClient((req) async {
      networkCalls += 1;
      return http.Response(
        jsonEncode({
          'shopId': 'shopA',
          'products': [
            {
              'productId': 'p1',
              'shopId': 'shopA',
              'name': 'Mustard Oil',
              'nameHi': 'सरसों तेल',
              'brand': 'Fortune',
              'price': 145,
              'mrp': 165,
              'unit': 'litre',
            },
            {
              'productId': 'p2',
              'shopId': 'shopA',
              'name': 'Desi Sugar',
              'brand': 'Dhampur',
              'price': 45,
              'mrp': 50,
              'unit': 'kg',
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final repo = CdnCatalogRepository(
      baseUrl: 'https://naurangia-bazaar.pages.dev',
      httpClient: client,
      clock: () => now,
    );

    final r1 = await repo.fetchShopCatalog('shopA');
    expect(networkCalls, 1);
    expect(r1.data.length, 2);

    // Local search (0 network calls).
    final found = repo.searchProductsLocally(r1.data, 'fortune');
    expect(found.length, 1);
    expect(found.first.productId, 'p1');
    expect(networkCalls, 1);

    // Still cached at +2 hours.
    now = now.add(const Duration(hours: 2));
    await repo.fetchShopCatalog('shopA');
    expect(networkCalls, 1);

    // Expired at +4 hours -> fetches fresh catalog.
    now = now.add(const Duration(hours: 2));
    await repo.fetchShopCatalog('shopA');
    expect(networkCalls, 2);
  });

  test('toShop and toProduct prefer lightweight thumbUrl over full photoUrl for cards', () {
    final repo = CdnCatalogRepository(
      baseUrl: 'https://naurangia-bazaar.pages.dev',
    );
    const shopSummary = CdnShopSummary(
      shopId: 'shop-1',
      areaId: 'naurangia',
      areaName: 'Naurangia',
      name: 'Verma Kirana',
      photoUrl: '/images/full/shop_1_logo.jpg',
      thumbUrl: '/images/thumb/shop_1_logo.jpg',
      posterUrl: '/images/full/shop_1_poster.jpg',
    );
    final shop = shopSummary.toShop(repo);
    expect(shop.imageUrl, 'https://naurangia-bazaar.pages.dev/images/thumb/shop_1_logo.jpg');
    expect(shop.posterUrl, 'https://naurangia-bazaar.pages.dev/images/full/shop_1_poster.jpg');

    const prodSummary = CdnProductSummary(
      productId: 'p-1',
      shopId: 'shop-1',
      name: 'Mustard Oil',
      photoUrl: '/images/full/prod_1.jpg',
      thumbUrl: '/images/thumb/prod_1.jpg',
    );
    final prod = prodSummary.toProduct(repo);
    expect(prod.imageUrl, 'https://naurangia-bazaar.pages.dev/images/thumb/prod_1.jpg');
  });

  test('syncWithManifest invalidates cached TTLs when CDN manifest version changes', () async {
    var manifestVersion = 'v1';
    var bannerTitle = 'Old Offer';
    var bannerCalls = 0;

    final client = MockClient((req) async {
      if (req.url.path == '/data/manifest.json') {
        return http.Response(
          jsonEncode({'version': manifestVersion}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path == '/data/banners.json') {
        bannerCalls += 1;
        return http.Response(
          jsonEncode({
            'banners': [
              {'bannerId': 'b1', 'title': bannerTitle, 'isActive': true},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path == '/data/categories.json') {
        return http.Response(
          jsonEncode({
            'categories': [
              {'categoryId': 'cat-1', 'nameEn': 'Hardware', 'nameHi': 'हार्डवेयर', 'sortOrder': 1},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('not found', 404);
    });

    final repo = CdnCatalogRepository(
      baseUrl: 'https://naurangia-bazaar.pages.dev',
      httpClient: client,
    );

    await repo.syncWithManifest();
    final b1 = await repo.fetchBanners();
    final c1 = await repo.fetchCategories();
    expect(b1.data.first.title, 'Old Offer');
    expect(c1.data.first.nameEn, 'Hardware');
    expect(bannerCalls, 1);

    // Same version -> still cached.
    await repo.syncWithManifest(force: true);
    final b2 = await repo.fetchBanners();
    expect(b2.isFromCache, isTrue);
    expect(bannerCalls, 1);

    // New CDN publish bumps manifest.version -> cache invalidated automatically!
    manifestVersion = 'v2';
    bannerTitle = 'Updated Offer';
    final invalidated = await repo.syncWithManifest(force: true);
    expect(invalidated, isTrue);
    final b3 = await repo.fetchBanners();
    expect(b3.isFromCache, isFalse);
    expect(b3.data.first.title, 'Updated Offer');
    expect(bannerCalls, 2);
  });

  test('fetchDailySpotlight and fetchBazaarFeed resolve CDN image URLs cleanly', () async {
    final client = MockClient((req) async {
      if (req.url.path == '/data/daily_spotlight.json') {
        return http.Response(
          jsonEncode({
            'shopOfTheDay': {
              'shopId': 'shop-1',
              'shopName': 'Verma Kirana',
              'area': 'naurangia',
              'tagline': 'Fresh daily',
              'imageUrl': '/images/full/spotlight_shop_shop-1.jpg',
              'isActive': true,
            },
            'productOfTheDay': {
              'productId': 'p-1',
              'shopId': 'shop-1',
              'shopName': 'Verma Kirana',
              'productName': 'Mustard Oil',
              'price': 145,
              'mrp': 165,
              'imageUrl': '/images/thumb/prod_p-1_0.jpg',
              'isActive': true,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path == '/data/bazaar_feed.json') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'feedId': 'feed-1',
                'type': 'seller_story',
                'title': 'Meet Rajesh',
                'imageUrl': '/images/full/feed_feed-1_0.jpg',
                'thumbUrl': '/images/thumb/feed_feed-1_0.jpg',
                'area': 'naurangia',
                'isPublished': true,
                'priority': 5,
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('not found', 404);
    });

    final repo = CdnCatalogRepository(
      baseUrl: 'https://naurangia-bazaar.pages.dev',
      httpClient: client,
    );

    final spot = await repo.fetchDailySpotlight();
    expect(spot.data.shopOfTheDay.isDisplayable, isTrue);
    expect(
      spot.data.shopOfTheDay.imageUrl,
      'https://naurangia-bazaar.pages.dev/images/full/spotlight_shop_shop-1.jpg',
    );
    expect(
      spot.data.productOfTheDay.imageUrl,
      'https://naurangia-bazaar.pages.dev/images/thumb/prod_p-1_0.jpg',
    );

    final feed = await repo.fetchBazaarFeed();
    expect(feed.data.length, 1);
    expect(
      feed.data.first.imageUrl,
      'https://naurangia-bazaar.pages.dev/images/thumb/feed_feed-1_0.jpg',
    );
  });

  test('CdnCategorySummary resolves logo URL with cache-buster and concurrent syncWithManifest awaits invalidation', () async {
    var manifestVersion = 'v1';
    var catCalls = 0;

    final client = MockClient((req) async {
      if (req.url.path == '/data/manifest.json') {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response(
          jsonEncode({'version': manifestVersion}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (req.url.path == '/data/categories.json') {
        catCalls += 1;
        return http.Response(
          jsonEncode({
            'categories': [
              {
                'categoryId': 'cat-1',
                'nameEn': 'Hardware',
                'nameHi': 'हार्डवेयर',
                'iconKey': 'hardware',
                'bgColorHex': '#EFEAFE',
                'imageUrl': '/images/full/cat_cat-1_0.jpg',
                'thumbUrl': '/images/thumb/cat_cat-1_0.jpg',
                'sortOrder': 1,
                'updatedAt': '2026-12-28T22:00:00.000Z',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('not found', 404);
    });

    final repo = CdnCatalogRepository(
      baseUrl: 'https://naurangia-bazaar.pages.dev',
      httpClient: client,
    );

    await repo.syncWithManifest();
    final c1 = await repo.fetchCategories();
    final catModel = c1.data.first.toMarketCategory(repo);
    expect(catModel.bgColorHex, '#EFEAFE');
    expect(
      catModel.imageUrl,
      startsWith('https://naurangia-bazaar.pages.dev/images/thumb/cat_cat-1_0.jpg?v='),
    );
    expect(catCalls, 1);

    // Bump version and fire two concurrent syncWithManifest calls: second MUST await first!
    manifestVersion = 'v2';
    final results = await Future.wait([
      repo.syncWithManifest(minCheckInterval: Duration.zero),
      repo.syncWithManifest(minCheckInterval: Duration.zero),
    ]);
    expect(results.first, isTrue);
    final c2 = await repo.fetchCategories();
    expect(c2.isFromCache, isFalse);
    expect(catCalls, 2);
  });
}
