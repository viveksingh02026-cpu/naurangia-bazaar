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
  String get basket => isHindi ? 'मेरी टोकरी' : 'My Basket';
  String get sellerPortal => isHindi ? 'विक्रेता' : 'Seller';
  String get adminPortal => isHindi ? 'एडमिन' : 'Admin';
  String get staffLogin => isHindi ? 'लॉगिन' : 'Sign In';
  String get accountLogin => isHindi ? 'लॉगिन / खाता' : 'Login / Account';
  String get customerAccount => isHindi ? 'ग्राहक खाता' : 'Customer Account';
  String get signOut => isHindi ? 'लॉगआउट' : 'Sign Out';
  String get changePassword => isHindi ? 'पासवर्ड बदलें' : 'Change Password';

  String get saveToBasket => isHindi ? 'टोकरी में रखें' : 'Save to Basket';
  String get saveShort => isHindi ? 'टोकरी' : 'Save';
  String get savedInBasket => isHindi ? 'टोकरी में सेव' : 'In Basket';
  String get basketAdded =>
      isHindi ? 'सामान आपकी टोकरी में सेव हो गया' : 'Saved to your Basket';
  String get viewBasket => isHindi ? 'टोकरी देखें' : 'Open Basket';
  String get signInToSaveTitle =>
      isHindi ? 'सामान सेव करने के लिए लॉगिन करें' : 'Sign in to use your Basket';
  String get signInToSaveSubtitle => isHindi
      ? 'अपना मुफ्त ग्राहक खाता बनाएँ या साइन इन करें ताकि आपकी टोकरी सुरक्षित रहे।'
      : 'Sign in or create a free customer account to save & mark products across devices.';
  String get loginOrRegister =>
      isHindi ? 'लॉगिन / नया खाता बनाएँ' : 'Sign In / Create Account';
  String get cancel => isHindi ? 'रद्द करें' : 'Cancel';
  String get basketEmptyTitle =>
      isHindi ? 'आपकी टोकरी अभी खाली है' : 'Your Basket is Empty';
  String get basketEmptySubtitle => isHindi
      ? 'किसी भी सामान पर "टोकरी में रखें" दबाकर अपनी बाज़ार सूची तैयार करें।'
      : 'Tap "Save to Basket" on any product to build your local shopping checklist.';
  String get browseProducts => isHindi ? 'सामान देखें' : 'Browse Products';
  String get estimatedTotal =>
      isHindi ? 'अनुमानित कुल मूल्य' : 'Estimated Catalog Total';
  String get markedDone => isHindi ? 'चिह्नित / लिया गया' : 'Marked';
  String get remainingItems => isHindi ? 'बाकी सामान' : 'Remaining';
  String get shopWise => isHindi ? 'दुकान अनुसार' : 'By Shop';
  String get allItemsChecklist =>
      isHindi ? 'पूरी सूची' : 'Full Checklist';
  String get clearMarked => isHindi ? 'चिह्नित हटाएँ' : 'Clear Marked';
  String get clearBasket => isHindi ? 'टोकरी खाली करें' : 'Clear Basket';
  String get whatsappShopList =>
      isHindi ? 'लिस्ट व्हाट्सऐप करें' : 'WhatsApp List';
  String get addNote => isHindi ? 'नोट जोड़ें' : 'Add Note';
  String get editNote => isHindi ? 'नोट बदलें' : 'Edit Note';
  String get noteHint => isHindi
      ? 'जैसे: 1 पैक खुला या विशेष ब्रांड...'
      : 'e.g. Sealed pack or brand note...';
  String get removeFromBasket => isHindi ? 'हटाएँ' : 'Remove';
  String get saveLabel => isHindi ? 'सेव करें' : 'Save';
  String get itemUnavailable =>
      isHindi ? 'फिलहाल उपलब्ध नहीं' : 'Currently unavailable';
  String get priceUpdatedSinceSaved =>
      isHindi ? 'नया दाम अपडेट' : 'Price updated';
  String get basketDisclaimer => isHindi
      ? 'यह केवल बाज़ार सूची और अनुमानित दाम के लिए है। कोई ऑनलाइन पेमेंट या ऑर्डर नहीं—खरीदने से पहले दुकानदार से कॉल या व्हाट्सऐप पर पुष्टि करें।'
      : 'Catalog checklist only — no online checkout or payment. Confirm live stock on Call or WhatsApp and pay directly at the shop.';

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
