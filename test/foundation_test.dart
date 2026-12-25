import 'package:flutter_test/flutter_test.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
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

    test('AppConfig normalizes 10-digit Indian mobiles and internal auth alias', () {
      expect(AppConfig.normalizeMobile10('+91 98765-43210'), equals('9876543210'));
      expect(AppConfig.normalizeMobile10('09876543210'), equals('9876543210'));
      expect(AppConfig.isValidMobile10('9876543210'), isTrue);
      expect(AppConfig.isValidMobile10('12345'), isFalse);
      expect(
        AppConfig.mobileAuthEmail('9876543210'),
        equals('m9876543210@user.naurangiabazaar.in'),
      );
    });

    test('Product computes MRP discountPercent and enforces approvalStatus visibility', () {
      const discounted = Product(
        productId: 'p-disc',
        shopId: 'sA',
        name: 'Almonds',
        brand: 'Nutraj',
        categoryId: 'cat-1',
        price: 300,
        mrp: 400,
        quantity: 500,
        unit: 'g',
        stockStatus: StockStatus.inStock,
        imageUrl: '',
        isActive: true,
        approvalStatus: ProductApprovalStatus.approved,
      );
      expect(discounted.hasDiscount, isTrue);
      expect(discounted.discountPercent, equals(25));
      expect(discounted.isPubliclyVisible, isTrue);

      final pending = discounted.copyWith(
        approvalStatus: ProductApprovalStatus.pending,
      );
      expect(pending.isPubliclyVisible, isFalse);
    });

    test('BazaarOrder, AdBanner, MarketArea, and SuperAdmin roles parse cleanly', () {
      expect(UserRole.tryParse('super_admin'), equals(UserRole.superAdmin));
      expect(UserRole.superAdmin.isAdminLevel, isTrue);

      final banner = AdBanner(
        bannerId: 'b1',
        title: 'Festive Deal',
        isActive: true,
        startDate: DateTime.now().subtract(const Duration(days: 1)),
        endDate: DateTime.now().add(const Duration(days: 2)),
      );
      expect(banner.isCurrentlyScheduled(), isTrue);

      final order = BazaarOrder.fromMap({
        'orderId': 'ord-1',
        'customerUid': 'c1',
        'customerName': 'Raju',
        'customerPhone': '9876543210',
        'shopId': 's1',
        'shopName': 'Sharma Store',
        'deliveryAreaId': 'baluar',
        'deliveryAreaName': 'Baluar',
        'deliveryAddress': 'Ward 3',
        'subtotalAmount': 250,
        'totalAmount': 250,
        'status': 'out_for_delivery',
        'paymentMethod': 'upi',
        'paymentStatus': 'submitted',
        'items': [
          {
            'productId': 'p1',
            'productName': 'Oil',
            'quantity': 2,
            'unitPrice': 125,
            'mrp': 150,
          },
        ],
      });
      expect(order.status, equals(OrderStatus.outForDelivery));
      expect(order.paymentMethod, equals(PaymentMethod.upi));
      expect(order.totalItemCount, equals(2));
      expect(order.items.first.lineSavings, equals(50));

      final malformedItem = OrderItem.fromMap({
        'productId': 123,
        'productName': {'evil': true},
        'productNameHi': ['bad'],
        'brand': 99,
        'unitLabel': false,
        'quantity': '2',
        'unitPrice': '145',
        'mrp': 165,
        'imageUrl': 404,
      });
      expect(malformedItem.productId, isEmpty);
      expect(malformedItem.productName, isEmpty);
      expect(malformedItem.quantity, equals(2));
      expect(malformedItem.unitPrice, equals(145));
    });
  });
}
