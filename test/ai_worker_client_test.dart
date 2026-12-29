import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/ai_listing_repository.dart';
import 'package:naurangia_bazaar/features/seller/ai/seller_ai_assistant_screen.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_dashboard_tab.dart';
import 'package:naurangia_bazaar/features/seller/tabs/seller_products_tab.dart';

import 'helpers/fake_repositories.dart';

http.Response _utf8JsonResponse(Map<String, dynamic> body, [int status = 200]) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: const <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

void main() {
  test('AiWorkerClient sends Firebase Bearer token and parses /chat & /extract responses', () async {
    String? seenAuthHeader;
    String? seenPath;

    final mockClient = MockClient((req) async {
      seenAuthHeader = req.headers['Authorization'];
      seenPath = req.url.path;

      if (req.url.path.endsWith('/chat')) {
        return _utf8JsonResponse(<String, dynamic>{
          'ok': true,
          'replyEn': 'Extracted 1 Hinglish item.',
          'replyHi': '1 उत्पाद तैयार किया गया।',
          'model': 'gemini-3.5-flash-lite',
          'tokensUsed': 185,
          'extractedProducts': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'Sharbati Atta',
              'nameHi': 'शरबती आटा',
              'brand': 'Aashirvaad',
              'suggestedCategoryId': 'cat-grocery',
              'suggestedCategoryName': 'Grocery',
              'categoryConfidence': 0.94,
              'price': 245,
              'mrp': 280,
              'quantity': 5,
              'unit': 'kg',
              'availableStockCount': 15,
              'stockStatus': 'in_stock',
              'description': '5kg chakki atta pack',
              'matchedImageFileName': '',
              'confidence': 0.92,
              'missingFields': <String>['image'],
            },
          ],
          'warnings': <String>[],
        });
      }

      if (req.url.path.endsWith('/extract')) {
        return _utf8JsonResponse(<String, dynamic>{
          'ok': true,
          'sourceType': 'csv',
          'model': 'gemini-3.5-flash-lite',
          'tokensUsed': 220,
          'extractedProducts': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'Tata Salt',
              'nameHi': 'टाटा नमक',
              'brand': 'Tata',
              'suggestedCategoryId': 'cat-grocery',
              'suggestedCategoryName': 'Grocery',
              'price': 28,
              'mrp': 30,
              'quantity': 1,
              'unit': 'kg',
              'description': 'Iodized salt 1kg',
              'matchedImageFileName': '',
              'confidence': 0.96,
            },
          ],
          'warnings': <String>['Row 2 had empty MRP'],
        });
      }

      return _utf8JsonResponse(
        <String, dynamic>{
          'ok': false,
          'code': 'not-found',
          'error': 'Unknown route',
        },
        404,
      );
    });

    final client = AiWorkerClient(
      baseUrl: 'https://naurangia-ai.workers.dev/',
      httpClient: mockClient,
      idTokenProvider: () async => 'firebase-id-token-123',
    );

    final chatRes = await client.sendChat(
      message: 'Aashirvaad aata 5kg 245 rupay',
      shopId: 'shop-1',
      shopName: 'Gupta Kirana',
    );
    expect(seenPath, '/chat');
    expect(seenAuthHeader, 'Bearer firebase-id-token-123');
    expect(chatRes.replyEn, 'Extracted 1 Hinglish item.');
    expect(chatRes.extractedProducts.length, 1);
    expect(chatRes.extractedProducts.first.brand, 'Aashirvaad');
    expect(chatRes.extractedProducts.first.nameHi, 'शरबती आटा');
    expect(chatRes.extractedProducts.first.price, 245);
    expect(chatRes.extractedProducts.first.unit, 'kg');

    final extractRes = await client.extractFiles(
      shopId: 'shop-1',
      shopName: 'Gupta Kirana',
      files: const [
        {'fileName': 'items.csv', 'claimedMimeType': 'text/csv', 'base64Content': 'bmFtZSxwcmljZQo='},
      ],
    );
    expect(seenPath, '/extract');
    expect(extractRes.sourceType, 'csv');
    expect(extractRes.extractedProducts.length, 1);
    expect(extractRes.extractedProducts.first.name, 'Tata Salt');
    expect(extractRes.warnings, ['Row 2 had empty MRP']);
  });

  test('AiWorkerClient rejects unauthenticated callers and maps 401/403 errors', () async {
    final noAuthClient = AiWorkerClient(
      baseUrl: 'https://naurangia-ai.workers.dev',
      httpClient: MockClient((_) async => _utf8JsonResponse(<String, dynamic>{})),
      idTokenProvider: () async => null,
    );

    await expectLater(
      () => noAuthClient.sendChat(
        message: 'hello',
        shopId: 'shop-1',
        shopName: 'Shop',
      ),
      throwsA(
        isA<AiAssistantException>().having((e) => e.code, 'code', 'unauthenticated'),
      ),
    );

    final forbiddenClient = AiWorkerClient(
      baseUrl: 'https://naurangia-ai.workers.dev',
      httpClient: MockClient(
        (_) async => _utf8JsonResponse(
          <String, dynamic>{
            'ok': false,
            'code': 'ai-disabled',
            'error': 'AI Product Assistant is currently disabled by Admin.',
          },
          403,
        ),
      ),
      idTokenProvider: () async => 'token',
    );

    await expectLater(
      () => forbiddenClient.sendChat(
        message: 'hello',
        shopId: 'shop-1',
        shopName: 'Shop',
      ),
      throwsA(
        isA<AiAssistantException>()
            .having((e) => e.code, 'code', 'ai-disabled')
            .having(
              (e) => e.message,
              'message',
              'AI Product Assistant is currently disabled by Admin.',
            ),
      ),
    );
  });

  testWidgets('SellerAiAssistantScreen AppBar renders crisp white title & back arrow on Deep Purple', (tester) async {
    const sellerUser = AppUser(
      uid: 'seller-1',
      email: 'seller1@naurangiabazaar.in',
      displayName: 'Ramesh',
      phone: '9876543210',
      role: UserRole.seller,
      shopId: 'shop-1',
      isActive: true,
      verificationStatus: VerificationStatus.approved,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          aiListingRepositoryProvider.overrideWithValue(FakeAiListingRepository()),
          uiControlsRepositoryProvider.overrideWithValue(
            FakeUiControlsRepository(UiControlsConfig.defaults()),
          ),
          firebaseAuthStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider.overrideWith((ref) => Stream<AppUser?>.value(sellerUser)),
        ],
        child: const MaterialApp(home: SellerAiAssistantScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.foregroundColor, Colors.white);
    expect(appBar.iconTheme?.color, Colors.white);
    expect(appBar.titleTextStyle?.color, Colors.white);
  });

  testWidgets('SellerUiControls.showAiAssist hides AI Assist entry points when disabled by Super Admin', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const sellerUser = AppUser(
      uid: 'seller-1',
      email: 'seller1@naurangiabazaar.in',
      displayName: 'Ramesh',
      phone: '9876543210',
      role: UserRole.seller,
      shopId: 'shop-1',
      isActive: true,
      verificationStatus: VerificationStatus.approved,
    );

    const sellerShop = Shop(
      shopId: 'shop-1',
      name: 'Gupta Kirana',
      ownerName: 'Ramesh',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Naurangia',
      isOpen: true,
      isApproved: true,
      isActive: true,
      sellerUid: 'seller-1',
      verificationStatus: VerificationStatus.approved,
    );

    final controlsDisabled = UiControlsConfig.defaults().copyWith(
      seller: const SellerUiControls(showAiAssist: false),
    );
    expect(controlsDisabled.isFeatureEnabled('seller.ai_assist'), isFalse);
    final roundTrip = UiControlsConfig.fromMap(controlsDisabled.toJsonMap());
    expect(roundTrip.seller.showAiAssist, isFalse);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shopRepositoryProvider.overrideWithValue(FakeShopRepository(const [sellerShop])),
          productRepositoryProvider.overrideWithValue(FakeProductRepository(const [])),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
          reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
          categoryRepositoryProvider.overrideWithValue(FakeCategoryRepository(const [])),
          uiControlsRepositoryProvider.overrideWithValue(
            FakeUiControlsRepository(controlsDisabled),
          ),
          firebaseAuthStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider.overrideWith((ref) => Stream<AppUser?>.value(sellerUser)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                Expanded(
                  child: SellerDashboardTab(
                    sellerUid: 'seller-1',
                    shopId: 'shop-1',
                    onSwitchTab: (_) {},
                  ),
                ),
                const Divider(height: 1),
                const Expanded(
                  child: SellerProductsTab(
                    sellerUid: 'seller-1',
                    shopId: 'shop-1',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Naurangia AI Product Assistant'), findsNothing);
    expect(find.text('AI Assist'), findsNothing);
  });
}
