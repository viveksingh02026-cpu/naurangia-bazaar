import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/stock_status.dart';

class LocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() => const Locale('en');

  void toggle() {
    state = state.languageCode == 'en'
        ? const Locale('hi')
        : const Locale('en');
  }

  void setLanguage(String code) {
    state = code == 'hi' ? const Locale('hi') : const Locale('en');
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

class AppStrings {
  const AppStrings(this.languageCode);

  final String languageCode;
  bool get isHindi => languageCode == 'hi';

  String get brandName => isHindi ? 'नौरंगिया बाज़ार' : 'NAURANGIA BAZAAR';
  String get tagline => isHindi
      ? 'आपका स्थानीय बाज़ार, अब डिजिटल।'
      : 'Your Local Market, Now Digital.';
  String get locationSubtitle => isHindi
      ? 'नौरंगिया चौराहा, उत्तर प्रदेश'
      : 'Naurangia Chauraha, Uttar Pradesh';

  String get home => isHindi ? 'होम' : 'Home';
  String get search => isHindi ? 'खोजें' : 'Search';
  String get categories => isHindi ? 'श्रेणियाँ' : 'Categories';
  String get shops => isHindi ? 'दुकानें' : 'Shops';
  String get compare => isHindi ? 'तुलना' : 'Compare';
  String get sellerPortal => isHindi ? 'विक्रेता' : 'Seller';
  String get adminPortal => isHindi ? 'एडमिन' : 'Admin';
  String get staffLogin => isHindi ? 'दुकानदार / एडमिन लॉगिन' : 'Shop / Admin Login';

  String get searchHint => isHindi
      ? 'उत्पाद, ब्रांड, श्रेणी या दुकान खोजें...'
      : 'Search product, brand, category or shop...';
  String get browseAllShops => isHindi ? 'सभी दुकानें देखें' : 'All Shops';
  String get browseCategories => isHindi ? 'श्रेणियाँ चुनें' : 'Browse Categories';
  String get latestUpdates => isHindi ? 'ताज़ा उत्पाद व दाम' : 'Latest Price Updates';
  String get comparePrices => isHindi ? 'दाम की तुलना करें' : 'Compare Prices';
  String get compareAcrossShops => isHindi
      ? 'सभी दुकानों में दाम की तुलना'
      : 'Compare across Naurangia shops';
  String get featuredProducts => isHindi ? 'उपलब्ध उत्पाद' : 'Products in Market';
  String get approvedShops => isHindi ? 'प्रमाणित स्थानीय दुकानें' : 'Approved Local Shops';
  String get viewAll => isHindi ? 'सभी देखें' : 'View All';

  String get callShop => isHindi ? 'कॉल करें' : 'Call';
  String get whatsappShop => isHindi ? 'व्हाट्सऐप' : 'WhatsApp';
  String get openNow => isHindi ? 'खुली है' : 'Open';
  String get closedNow => isHindi ? 'बंद है' : 'Closed';
  String get shopDetails => isHindi ? 'दुकान का विवरण' : 'Shop Details';
  String get shopPoster => isHindi ? 'दुकान का पोस्टर' : 'Shop Poster';
  String get tapToZoom => isHindi ? 'बड़ा देखें' : 'Tap to zoom';
  String get productDetails => isHindi ? 'उत्पाद विवरण' : 'Product Details';
  String get productsInShop => isHindi ? 'दुकान के उत्पाद' : 'Products in this Shop';
  String get openingHours => isHindi ? 'दुकान का समय' : 'Opening Hours';
  String get address => isHindi ? 'पता' : 'Address';
  String get landmark => isHindi ? 'पास का स्थान' : 'Landmark';
  String get owner => isHindi ? 'संचालक' : 'Shopkeeper';
  String get lastUpdated => isHindi ? 'अंतिम अपडेट' : 'Last updated';
  String get priceNote => isHindi
      ? 'दुकान पर जाने से पहले कॉल या व्हाट्सऐप पर ताज़ा उपलब्धता की पुष्टि करें।'
      : 'Catalog only: confirm availability with the shopkeeper via Call or WhatsApp before visiting.';
  String get lowestPrice => isHindi ? 'सबसे कम दाम' : 'Best Price';
  String get storesOffering => isHindi ? 'दुकानों पर उपलब्ध' : 'shops offering';
  String get filterAll => isHindi ? 'सभी' : 'All';
  String get inStockOnly => isHindi ? 'केवल स्टॉक में' : 'In Stock Only';
  String get sortPriceLow => isHindi ? 'कम से ज़्यादा दाम' : 'Price: Low to High';
  String get sortPriceHigh => isHindi ? 'ज़्यादा से कम दाम' : 'Price: High to Low';
  String get sortRecent => isHindi ? 'ताज़ा अपडेट' : 'Recently Updated';

  String get loading => isHindi ? 'डेटा लोड हो रहा है...' : 'Loading...';
  String get retry => isHindi ? 'पुनः प्रयास करें' : 'Retry';
  String get noDataYet => isHindi
      ? 'अभी कोई जानकारी उपलब्ध नहीं है।'
      : 'No records available yet.';
  String get noShopsFound => isHindi
      ? 'अभी कोई स्वीकृत दुकान उपलब्ध नहीं है।'
      : 'No approved shops are listed yet.';
  String get noProductsFound => isHindi
      ? 'खोज से मेल खाने वाला कोई उत्पाद नहीं मिला।'
      : 'No matching products found.';
  String get errorGeneric => isHindi
      ? 'डेटा लोड करने में समस्या आई। कृपया पुनः प्रयास करें।'
      : 'Could not load data right now. Please try again.';
  String get maintenanceNotice => isHindi
      ? 'बाज़ार कैटलॉग अभी रखरखाव में है। जल्द ही वापस आएगा।'
      : 'Marketplace catalog is temporarily in maintenance mode. Please check back shortly.';

  String stockLabel(StockStatus status) {
    switch (status) {
      case StockStatus.inStock:
        return isHindi ? 'स्टॉक में' : 'In Stock';
      case StockStatus.lowStock:
        return isHindi ? 'कम स्टॉक' : 'Low Stock';
      case StockStatus.outOfStock:
        return isHindi ? 'स्टॉक समाप्त' : 'Out of Stock';
    }
  }
}

final appStringsProvider = Provider<AppStrings>((ref) {
  final locale = ref.watch(localeProvider);
  return AppStrings(locale.languageCode);
});
