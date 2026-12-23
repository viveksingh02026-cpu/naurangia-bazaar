import 'package:flutter_test/flutter_test.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/utils/contact_launcher.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/utils/price_comparison.dart';

void main() {
  group('Domain models', () {
    test('AppUser enforces verified seller shopId requirement', () {
      const validSeller = AppUser(
        uid: 'u1',
        email: 'seller@shop.in',
        displayName: 'Ramesh Kirana',
        phone: '9876543210',
        role: UserRole.seller,
        shopId: 'shop-1',
        isActive: true,
      );
      expect(validSeller.isVerifiedSeller, isTrue);
      expect(validSeller.isAdmin, isFalse);

      final missingShop = validSeller.copyWith(clearShopId: true);
      expect(missingShop.isVerifiedSeller, isFalse);

      final suspended = validSeller.copyWith(isActive: false);
      expect(suspended.isVerifiedSeller, isFalse);
    });

    test('Product parses required fields and canonicalizes comparisonKey', () {
      final p1 = Product.fromMap(
        {
          'productId': 'p1',
          'shopId': 's1',
          'name': 'Mustard Oil',
          'brand': 'Fortune',
          'categoryId': 'cat-oil',
          'price': 145,
          'quantity': 1,
          'unit': 'Litre',
          'stockStatus': 'in_stock',
          'imageUrl': 'https://example.com/oil.jpg',
          'isActive': true,
        },
      );
      final p2 = Product.fromMap(
        {
          'productId': 'p2',
          'shopId': 's2',
          'name': '  Mustard   Oil ',
          'brand': 'fortune',
          'categoryId': 'cat-oil',
          'price': 139,
          'quantity': 1,
          'unit': 'ltr',
          'stockStatus': 'in_stock',
          'imageUrl': '',
          'isActive': true,
        },
      );

      expect(p1.effectiveComparisonKey, equals(p2.effectiveComparisonKey));
      expect(p1.formattedPack, equals('1 Litre'));
    });

    test('Shop seller permitted update map excludes admin-only flags', () {
      const shop = Shop(
        shopId: 's1',
        name: 'Gupta General Store',
        ownerName: 'Anil Gupta',
        phone: '9876543210',
        whatsapp: '9876543210',
        address: 'Main Chauraha',
        isOpen: true,
        isApproved: true,
        isActive: true,
        sellerUid: 'u1',
      );
      final updateMap = shop.toSellerPermittedUpdateMap();
      expect(updateMap.containsKey('isApproved'), isFalse);
      expect(updateMap.containsKey('isActive'), isFalse);
      expect(updateMap.containsKey('sellerUid'), isFalse);
      expect(updateMap.containsKey('phone'), isTrue);
      expect(updateMap.containsKey('isOpen'), isTrue);
    });
  });

  group('PriceComparisonEngine', () {
    const activeApprovedShopA = Shop(
      shopId: 'sA',
      name: 'Shop A',
      ownerName: 'Owner A',
      phone: '9000000001',
      whatsapp: '9000000001',
      address: 'Chauraha North',
      isOpen: true,
      isApproved: true,
      isActive: true,
    );
    const activeApprovedShopB = Shop(
      shopId: 'sB',
      name: 'Shop B',
      ownerName: 'Owner B',
      phone: '9000000002',
      whatsapp: '9000000002',
      address: 'Chauraha South',
      isOpen: true,
      isApproved: true,
      isActive: true,
    );
    const unapprovedShopC = Shop(
      shopId: 'sC',
      name: 'Shop C',
      ownerName: 'Owner C',
      phone: '9000000003',
      whatsapp: '9000000003',
      address: 'Side Lane',
      isOpen: true,
      isApproved: false,
      isActive: true,
    );

    final shopsById = {
      'sA': activeApprovedShopA,
      'sB': activeApprovedShopB,
      'sC': unapprovedShopC,
    };

    test('ranks lowest in-stock offer first and hides unapproved shops', () {
      final products = [
        const Product(
          productId: 'p1',
          shopId: 'sA',
          name: 'Atta',
          brand: 'Aashirvaad',
          categoryId: 'grocery',
          price: 340,
          quantity: 10,
          unit: 'kg',
          stockStatus: StockStatus.inStock,
          imageUrl: '',
          isActive: true,
        ),
        const Product(
          productId: 'p2',
          shopId: 'sB',
          name: 'Atta',
          brand: 'Aashirvaad',
          categoryId: 'grocery',
          price: 325,
          quantity: 10,
          unit: 'kilogram',
          stockStatus: StockStatus.inStock,
          imageUrl: '',
          isActive: true,
        ),
        const Product(
          productId: 'p3',
          shopId: 'sC',
          name: 'Atta',
          brand: 'Aashirvaad',
          categoryId: 'grocery',
          price: 299,
          quantity: 10,
          unit: 'kg',
          stockStatus: StockStatus.inStock,
          imageUrl: '',
          isActive: true,
        ),
      ];

      final groups = PriceComparisonEngine.buildGroups(
        products: products,
        shopsById: shopsById,
      );

      expect(groups.length, equals(1));
      final group = groups.first;
      expect(group.shopCount, equals(2));
      expect(group.minPrice, equals(325));
      expect(group.maxPrice, equals(340));
      expect(group.savings, equals(15));
      expect(group.entries.first.shop.shopId, equals('sB'));
      expect(group.entries.first.isLowestPrice, isTrue);
      expect(group.entries.last.isLowestPrice, isFalse);
    });
  });

  group('ContactLauncher & Formatters & Localization', () {
    test('normalizes 10-digit Indian phone numbers for tel and WhatsApp', () {
      expect(
        ContactLauncher.buildPhoneUri('9876543210').toString(),
        equals('tel:+919876543210'),
      );
      expect(
        ContactLauncher.buildWhatsAppUri('09876543210', message: 'Hi')
            .toString(),
        equals('https://wa.me/919876543210?text=Hi'),
      );
      expect(ContactLauncher.buildPhoneUri('123'), isNull);
      expect(ContactLauncher.isValidImageUrl('https://cdn.site/a.png'), isTrue);
      expect(ContactLauncher.isValidImageUrl('javascript:alert(1)'), isFalse);
    });

    test('formats INR currency and Hindi/English labels', () {
      expect(AppFormatters.formatPrice(145), contains('145'));
      expect(AppFormatters.formatPrice(145.5), contains('145.50'));

      const en = AppStrings('en');
      const hi = AppStrings('hi');
      expect(en.brandName, equals('NAURANGIA BAZAAR'));
      expect(hi.brandName, equals('नौरंगिया बाज़ार'));
      expect(hi.stockLabel(StockStatus.inStock), equals('स्टॉक में'));
    });
  });
}
