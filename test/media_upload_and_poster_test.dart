import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/services/bazaar_image_service.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image_picker_field.dart';
import 'package:naurangia_bazaar/features/customer/screens/customer_shop_detail_screen.dart';
import 'package:naurangia_bazaar/features/customer/widgets/customer_cards.dart';
import 'package:naurangia_bazaar/features/seller/seller_shell_screen.dart';

import 'helpers/fake_repositories.dart';

Uint8List _createSamplePngBytes({int width = 1600, int height = 1000}) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y += 8) {
    for (var x = 0; x < width; x += 8) {
      image.setPixelRgba(x, y, (x * 7) % 255, (y * 5) % 255, 90, 255);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  test('BazaarImageService compresses camera & gallery photos under free-tier limits',
      () async {
    final sampleBytes = _createSamplePngBytes();
    BazaarImageSource? lastSource;
    final service = BazaarImageService(
      rawPicker: (source, slot) async {
        lastSource = source;
        return sampleBytes;
      },
    );

    final productResult = await service.pickAndPrepareImage(
      source: BazaarImageSource.camera,
      slot: BazaarImageSlot.productPhoto,
    );
    expect(lastSource, BazaarImageSource.camera);
    expect(productResult, isNotNull);
    expect(productResult!.dataUri, startsWith('data:image/jpeg;base64,'));
    expect(
      productResult.dataUri.length,
      lessThanOrEqualTo(BazaarImageSlot.productPhoto.maxEncodedLength),
    );
    expect(productResult.width, lessThanOrEqualTo(720));

    final posterResult = await service.pickAndPrepareImage(
      source: BazaarImageSource.gallery,
      slot: BazaarImageSlot.shopPoster,
    );
    expect(lastSource, BazaarImageSource.gallery);
    expect(posterResult, isNotNull);
    expect(posterResult!.dataUri, startsWith('data:image/jpeg;base64,'));
    expect(
      posterResult.dataUri.length,
      lessThanOrEqualTo(BazaarImageSlot.shopPoster.maxEncodedLength),
    );
    expect(posterResult.width, lessThanOrEqualTo(1280));
  });

  test('ContactLauncher.isValidImageUrl allows raster data URIs and rejects unsafe SVG',
      () {
    final sampleDataUri =
        'data:image/jpeg;base64,${base64Encode(_createSamplePngBytes(width: 16, height: 16))}';
    expect(ContactLauncher.isValidImageUrl(sampleDataUri), isTrue);
    expect(
      ContactLauncher.isValidImageUrl('data:image/svg+xml;base64,PHN2Zz4='),
      isFalse,
    );
    expect(
      ContactLauncher.isValidImageUrl('javascript:alert(1)'),
      isFalse,
    );
  });

  test('Shop includes posterUrl and upiQrUrl in seller permitted updates', () {
    const shop = Shop(
      shopId: 's-1',
      name: 'Gupta Traders',
      ownerName: 'Anil Gupta',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Naurangia Chauraha',
      imageUrl: 'data:image/jpeg;base64,AAAA',
      posterUrl: 'data:image/jpeg;base64,BBBB',
      upiId: 'gupta@ybl',
      upiQrUrl: 'data:image/jpeg;base64,CCCC',
      isOpen: true,
      isApproved: true,
      isActive: true,
    );
    final permitted = shop.toSellerPermittedUpdateMap();
    expect(permitted['imageUrl'], 'data:image/jpeg;base64,AAAA');
    expect(permitted['posterUrl'], 'data:image/jpeg;base64,BBBB');
    expect(permitted['upiQrUrl'], 'data:image/jpeg;base64,CCCC');
    expect(permitted.containsKey('isApproved'), isFalse);
  });

  testWidgets(
      'Seller uploads Shop Photo, Shop Poster (Live Camera & Gallery), and Product Photo cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final smallPng = _createSamplePngBytes(width: 240, height: 135);
    final capturedCalls = <(BazaarImageSource, BazaarImageSlot)>[];
    final mockImageService = BazaarImageService(
      useIsolate: false,
      rawPicker: (source, slot) async {
        capturedCalls.add((source, slot));
        return smallPng;
      },
    );

    const sellerUser = AppUser(
      uid: 'seller-1',
      email: 'seller@shop.in',
      displayName: 'Ramesh',
      phone: '9876543210',
      role: UserRole.seller,
      shopId: 'shop-1',
      isActive: true,
    );
    final fakeShops = FakeShopRepository([
      const Shop(
        shopId: 'shop-1',
        name: 'Sharma Kirana',
        ownerName: 'Ramesh',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Naurangia Chauraha',
        isOpen: true,
        isApproved: true,
        isActive: true,
        sellerUid: 'seller-1',
      ),
    ]);
    final fakeProducts = FakeProductRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bazaarImageServiceProvider.overrideWithValue(mockImageService),
          authRepositoryProvider
              .overrideWithValue(FakeAuthRepository(initialProfile: sellerUser)),
          shopRepositoryProvider.overrideWithValue(fakeShops),
          categoryRepositoryProvider.overrideWithValue(
            FakeCategoryRepository([
              const MarketCategory(
                categoryId: 'cat-1',
                nameEn: 'Grocery',
                nameHi: 'किराना',
                iconKey: 'grocery',
                sortOrder: 1,
                isActive: true,
              ),
            ]),
          ),
          productRepositoryProvider.overrideWithValue(fakeProducts),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
          reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
          notificationRepositoryProvider
              .overrideWithValue(FakeNotificationRepository()),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(sellerUser)),
        ],
        child: const MaterialApp(home: SellerShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Open Add New Product from redesigned Seller Dashboard and capture Live Camera photo.
    await tester.scrollUntilVisible(
      find.text('Add New Product'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add New Product'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Basmati Rice');
    await tester.enterText(find.byType(TextFormField).at(2), 'India Gate');
    await tester.enterText(find.byType(TextFormField).at(4), '120');

    final cameraButton = find.text('Live Camera').first;
    await tester.ensureVisible(cameraButton);
    await tester.tap(cameraButton);
    await tester.pumpAndSettle();

    expect(
      capturedCalls,
      contains((BazaarImageSource.camera, BazaarImageSlot.productPhoto)),
    );

    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    final savedProducts = await fakeProducts.watchAllProducts().first;
    expect(savedProducts, hasLength(1));
    expect(savedProducts.first.imageUrl, startsWith('data:image/jpeg;base64,'));

    // Switch to Profile (Shop & UPI Settings) and upload Shop Photo (Camera) + Shop Poster (Gallery).
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    Future<void> scrollCenter(Finder target) async {
      await Scrollable.ensureVisible(
        tester.element(target),
        alignment: 0.4,
      );
      await tester.pumpAndSettle();
    }

    final shopLogoField = find.ancestor(
      of: find.text('Shop Photo / Logo'),
      matching: find.byType(BazaarImagePickerField),
    );
    final shopLogoCam = find.descendant(
      of: shopLogoField,
      matching: find.text('Live Camera'),
    );
    await scrollCenter(shopLogoCam);
    await tester.tap(shopLogoCam);
    await tester.pumpAndSettle();

    final shopPosterField = find.ancestor(
      of: find.text('Shop Poster / Banner Photo (Poster Size)'),
      matching: find.byType(BazaarImagePickerField),
    );
    final posterGallery = find.descendant(
      of: shopPosterField,
      matching: find.text('Gallery'),
    );
    await scrollCenter(posterGallery);
    await tester.tap(posterGallery);
    await tester.pumpAndSettle();

    final saveShopBtn = find.text('Save Store Settings');
    await scrollCenter(saveShopBtn);
    await tester.tap(saveShopBtn);
    await tester.pumpAndSettle();

    final savedShop = await fakeShops.watchShopById('shop-1').first;
    expect(savedShop?.imageUrl, startsWith('data:image/jpeg;base64,'));
    expect(savedShop?.posterUrl, startsWith('data:image/jpeg;base64,'));
  });

  testWidgets('CustomerShopCard and CustomerShopDetailScreen display poster and zoom viewer',
      (tester) async {
    final sampleUri =
        'data:image/jpeg;base64,${base64Encode(img.encodeJpg(img.Image(width: 64, height: 36)))}';
    final shopWithPoster = Shop(
      shopId: 'shop-poster-1',
      name: 'Naurangia Mega Mart',
      ownerName: 'Vinod Kumar',
      phone: '9876543210',
      whatsapp: '9876543210',
      address: 'Near Chauraha',
      imageUrl: sampleUri,
      posterUrl: sampleUri,
      isOpen: true,
      isApproved: true,
      isActive: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          publicShopsProvider
              .overrideWith((ref) => Stream<List<Shop>>.value([shopWithPoster])),
          publicProductsProvider
              .overrideWith((ref) => Stream<List<Product>>.value(const [])),
          publicReviewsProvider
              .overrideWith((ref) => Stream<List<Review>>.value(const [])),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(null)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                CustomerShopCard(
                  shop: shopWithPoster,
                  productCount: 4,
                  strings: const AppStrings('en'),
                  onTap: () {},
                ),
                SizedBox(
                  height: 600,
                  child: const CustomerShopDetailScreen(shopId: 'shop-poster-1'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BazaarImage), findsWidgets);
    expect(find.text('Tap to zoom'), findsWidgets);

    await tester.tap(find.text('Tap to zoom').first);
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });
}
