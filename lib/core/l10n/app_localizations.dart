import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/order.dart';
import 'package:naurangia_bazaar/core/models/stock_status.dart';
import 'package:naurangia_bazaar/core/models/verification_status.dart';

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
  String get brandTitleFirst => isHindi ? 'नौरंगिया' : 'Naurangia';
  String get brandTitleSecond => isHindi ? 'बाज़ार' : 'Bazaar';
  String get tagline => isHindi
      ? 'अपना बाज़ार, अब अपने मोबाइल पर।'
      : 'Apna Bazaar, Ab Apne Mobile Par.';
  String get locationSubtitle => isHindi
      ? 'नौरंगिया चौराहा, उत्तर प्रदेश'
      : 'Naurangia Chauraha, Uttar Pradesh';

  // Bottom Navigation & Portals
  String get home => isHindi ? 'होम' : 'Home';
  String get search => isHindi ? 'खोजें' : 'Search';
  String get categories => isHindi ? 'श्रेणियाँ' : 'Categories';
  String get shops => isHindi ? 'दुकान' : 'Shop';
  String get deals => isHindi ? 'डील्स' : 'Deals';
  String get compare => isHindi ? 'तुलना' : 'Compare';
  String get basket => isHindi ? 'कार्ट' : 'Cart';
  String get cart => isHindi ? 'कार्ट' : 'Cart';
  String get account => isHindi ? 'खाता' : 'Account';
  String get sellerPortal => isHindi ? 'विक्रेता' : 'Seller';
  String get adminPortal => isHindi ? 'एडमिन' : 'Admin';
  String get staffLogin => isHindi ? 'लॉगिन' : 'Sign In';
  String get accountLogin => isHindi ? 'लॉगिन / खाता' : 'Login / Account';
  String get refresh => isHindi ? 'रिफ्रेश' : 'Refresh';
  String get ordersDisabledNotice => isHindi
      ? 'अभी ऑर्डर और कार्ट बंद हैं। दुकानदार से सीधे कॉल या व्हाट्सऐप पर संपर्क करें।'
      : 'Orders and Cart are currently disabled. Please call or WhatsApp the shop directly.';
  String get customerAccount => isHindi ? 'ग्राहक खाता' : 'Customer Account';
  String get signOut => isHindi ? 'लॉगआउट' : 'Sign Out';
  String get changePassword => isHindi ? 'पासवर्ड बदलें' : 'Change Password';
  String get deleteAccount => isHindi ? 'खाता हटाएँ (Delete Account)' : 'Delete Account';
  String get privacyPolicy => isHindi ? 'गोपनीयता नीति (Privacy Policy)' : 'Privacy Policy';

  // Home Sections
  String get deliveryIn => isHindi ? 'डिलीवरी' : 'Delivery In';
  String get selectArea => isHindi ? 'अपना क्षेत्र चुनें' : 'Select Area / Village';
  String get allAreas => isHindi ? 'सभी क्षेत्र' : 'All Areas';
  String get homeSearchHint => isHindi
      ? 'सामान, दुकान खोजें...'
      : 'Search for products, shops...';
  String get localShoppingApp =>
      isHindi ? 'लोकल शॉपिंग ऐप' : 'Local Shopping App';
  String get heroBannerSubtitle => isHindi
      ? 'अपने क्षेत्र की स्थानीय दुकानें\nऔर उत्पाद खोजें'
      : 'Discover Local Shops\n& Products in Your Area';
  String get shopNow => isHindi ? 'खरीदें' : 'Shop Now';
  String get moreCategoriesLabel =>
      isHindi ? 'और\nश्रेणियाँ' : 'More\nCategories';
  String get specialOfferLabel => isHindi ? 'विशेष ऑफर' : 'Special Offer';
  String get upgradeYourShop =>
      isHindi ? 'अपनी दुकान बढ़ाएँ' : 'UPGRADE YOUR SHOP';
  String get growYourBusiness => isHindi
      ? 'नौरंगिया बाज़ार के साथ अपना व्यवसाय बढ़ाएँ'
      : 'Grow Your Business with Naurangia Bazaar';
  String get joinNow => isHindi ? 'जुड़ें' : 'Join Now';
  String get bestSellerBadge => isHindi ? 'बेस्ट सेलर' : 'Best Seller';
  String get trendingBadge => isHindi ? 'ट्रेंडिंग' : 'Trending';
  String get popularBadge => isHindi ? 'लोकप्रिय' : 'Popular';
  String get featuredProductsSection =>
      isHindi ? 'प्रमुख उत्पाद' : 'Featured Products';
  String get trendingProducts => isHindi ? 'लोकप्रिय उत्पाद' : 'Trending Products';
  String get nearbyShops => isHindi ? 'आस-पास की दुकानें' : 'Nearby Shops';
  String get recommendedForYou =>
      isHindi ? 'आपके लिए सुझाव' : 'Recommended for You';
  String get helpSupport => isHindi ? 'सहायता और चैट' : 'Help & Support';
  String get addButton => isHindi ? 'जोड़ें +' : 'Add +';
  String get mrpLabel => isHindi ? 'अधिकतम मूल्य' : 'MRP';
  String get offLabel => isHindi ? 'छूट' : 'OFF';

  // Cart & Orders
  String get saveToBasket => isHindi ? 'कार्ट में जोड़ें' : 'Add to Cart';
  String get saveShort => isHindi ? 'जोड़ें' : 'Add';
  String get savedInBasket => isHindi ? 'कार्ट में जुड़ा' : 'In Cart';
  String get basketAdded =>
      isHindi ? 'सामान कार्ट में जोड़ दिया गया' : 'Added to your Cart';
  String get viewBasket => isHindi ? 'कार्ट खोलें' : 'View Cart';
  String get signInToSaveTitle =>
      isHindi ? 'कार्ट और ऑर्डर के लिए लॉगिन करें' : 'Sign in to use Cart & Orders';
  String get signInToSaveSubtitle => isHindi
      ? 'अपना मुफ्त ग्राहक खाता बनाएँ या साइन इन करें ताकि आप सामान सेव और ऑर्डर कर सकें।'
      : 'Sign in or create a free customer account to add items, place orders, and track delivery.';
  String get loginOrRegister =>
      isHindi ? 'लॉगिन / नया खाता बनाएँ' : 'Sign In / Create Account';
  String get cancel => isHindi ? 'रद्द करें' : 'Cancel';
  String get basketEmptyTitle =>
      isHindi ? 'आपका कार्ट अभी खाली है' : 'Your Cart is Empty';
  String get basketEmptySubtitle => isHindi
      ? 'किसी भी सामान पर "जोड़ें +" दबाकर कार्ट में जोड़ें।'
      : 'Tap "Add +" on any local product to start your order or shopping list.';
  String get browseProducts => isHindi ? 'सामान देखें' : 'Browse Products';
  String get estimatedTotal =>
      isHindi ? 'अनुमानित कुल मूल्य' : 'Order Subtotal';
  String get markedDone => isHindi ? 'चिह्नित' : 'Marked';
  String get remainingItems => isHindi ? 'बाकी सामान' : 'Remaining';
  String get shopWise => isHindi ? 'दुकान अनुसार' : 'By Shop';
  String get allItemsChecklist =>
      isHindi ? 'पूरी सूची' : 'All Items';
  String get clearMarked => isHindi ? 'चिह्नित हटाएँ' : 'Clear Marked';
  String get clearBasket => isHindi ? 'कार्ट खाली करें' : 'Clear Cart';
  String get whatsappShopList =>
      isHindi ? 'लिस्ट व्हाट्सऐप करें' : 'WhatsApp List';
  String get addNote => isHindi ? 'नोट जोड़ें' : 'Add Note';
  String get editNote => isHindi ? 'नोट बदलें' : 'Edit Note';
  String get noteHint => isHindi
      ? 'जैसे: ताज़ा पैक या विशेष निर्देश...'
      : 'e.g. Fresh pack or delivery instruction...';
  String get removeFromBasket => isHindi ? 'हटाएँ' : 'Remove';
  String get saveLabel => isHindi ? 'सेव करें' : 'Save';
  String get itemUnavailable =>
      isHindi ? 'फिलहाल उपलब्ध नहीं' : 'Currently unavailable';
  String get priceUpdatedSinceSaved =>
      isHindi ? 'नया दाम अपडेट' : 'Price updated';
  String get checkoutTitle => isHindi ? 'ऑर्डर कन्फर्म करें' : 'Checkout & Place Order';
  String get placeOrder => isHindi ? 'ऑर्डर करें' : 'Place Order';
  String get myOrders => isHindi ? 'मेरे ऑर्डर' : 'My Orders';
  String get trackOrder => isHindi ? 'ऑर्डर ट्रैक करें' : 'Track Order';
  String get basketDisclaimer => isHindi
      ? 'स्थानीय दुकानदारों द्वारा सीधे कैश ऑन डिलीवरी (COD) या UPI से पेमेंट स्वीकार किया जाता है।'
      : 'Pay directly via Cash on Delivery (COD) or Shop UPI QR without hidden gateway fees.';

  String get searchHint => isHindi
      ? 'सामान, ब्रांड, श्रेणी या दुकान खोजें...'
      : 'Search products, brands, categories or shops...';
  String get browseAllShops => isHindi ? 'सभी दुकानें देखें' : 'All Shops';
  String get browseCategories => isHindi ? 'श्रेणियाँ चुनें' : 'Browse Categories';
  String get latestUpdates => isHindi ? 'ताज़ा उत्पाद व दाम' : 'Latest Price Updates';
  String get comparePrices => isHindi ? 'दाम की तुलना करें' : 'Compare Prices';
  String get compareAcrossShops => isHindi
      ? 'सभी दुकानों में दाम की तुलना'
      : 'Compare across Naurangia shops';
  String get featuredProducts => isHindi ? 'उपलब्ध उत्पाद' : 'Products in Market';
  String get approvedShops => isHindi ? 'प्रमाणित स्थानीय दुकानें' : 'Verified Local Shops';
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
      ? 'स्थानीय बाज़ार की ताज़ा कीमतें और उपलब्धता सीधे दुकानदारों द्वारा अपडेट की जाती हैं।'
      : 'Live prices and stock availability updated directly by participating local shopkeepers.';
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
      ? 'इस क्षेत्र में अभी कोई स्वीकृत दुकान उपलब्ध नहीं है।'
      : 'No verified shops found in this area yet.';
  String get noProductsFound => isHindi
      ? 'खोज से मेल खाने वाला कोई उत्पाद नहीं मिला।'
      : 'No matching products found.';
  String get errorGeneric => isHindi
      ? 'डेटा लोड करने में समस्या आई। कृपया पुनः प्रयास करें।'
      : 'Could not load data right now. Please try again.';
  String get maintenanceNotice => isHindi
      ? 'बाज़ार प्लेटफॉर्म अभी रखरखाव में है। जल्द ही वापस आएगा।'
      : 'Marketplace is temporarily in maintenance mode. Please check back shortly.';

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

  String orderStatusLabel(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return isHindi ? 'पेंडिंग' : 'Pending';
      case OrderStatus.placed:
        return isHindi ? 'ऑर्डर प्राप्त' : 'Order Placed';
      case OrderStatus.confirmed:
        return isHindi ? 'स्वीकृत' : 'Confirmed';
      case OrderStatus.assigned:
        return isHindi ? 'डिलीवरी बॉय को सौंपा गया' : 'Assigned';
      case OrderStatus.packing:
        return isHindi ? 'पैकिंग हो रही है' : 'Packing';
      case OrderStatus.outForDelivery:
        return isHindi ? 'डिलीवरी के लिए निकला' : 'Out for Delivery';
      case OrderStatus.delivered:
        return isHindi ? 'डिलीवर हो गया' : 'Delivered';
      case OrderStatus.cancelled:
        return isHindi ? 'रद्द' : 'Cancelled';
    }
  }

  String approvalLabel(ProductApprovalStatus status) {
    switch (status) {
      case ProductApprovalStatus.approved:
        return isHindi ? 'स्वीकृत' : 'Approved';
      case ProductApprovalStatus.pending:
        return isHindi ? 'समीक्षा में' : 'Pending Approval';
      case ProductApprovalStatus.rejected:
        return isHindi ? 'अस्वीकृत' : 'Rejected';
      case ProductApprovalStatus.changesRequested:
        return isHindi ? 'सुधार आवश्यक' : 'Needs Changes';
    }
  }

  // Auth & Community Discovery Strings
  String get continueWithGoogle =>
      isHindi ? 'Google (Gmail) से जारी रखें' : 'Continue with Google';
  String get googleLoginSubtitle => isHindi
      ? 'ऑर्डर करने, कार्ट सेव करने और बाज़ार अपडेट पाने के लिए अपने Google (Gmail) खाते से तुरंत जुड़ें।'
      : 'Sign in in one tap with your Google (Gmail) account to save your cart, place orders, and stay updated.';

  String get todaysHighlights =>
      isHindi ? 'आज का ख़ास' : "Today's Highlights";
  String get shopOfTheDay =>
      isHindi ? 'आज की ख़ास दुकान' : 'Shop of the Day';
  String get productOfTheDay =>
      isHindi ? 'आज का ख़ास सामान' : 'Product of the Day';
  String get shopOfDayIntro => isHindi
      ? 'प्रतिदिन एक स्थानीय दुकान का परिचय'
      : 'Daily showcase of a local Naurangia shop';
  String get visitShop => isHindi ? 'दुकान देखें' : 'Visit Shop';

  String get sellerStories =>
      isHindi ? 'दुकानदारों की कहानी' : 'Seller Stories';
  String get howToUseApp =>
      isHindi ? 'ऐप कैसे चलाएं' : 'How to Use App';
  String get howToUseSubtitle => isHindi
      ? 'दुकान, सामान और ऑर्डर के छोटे वीडियो गाइड देखें'
      : 'Quick video guides for shops, price comparison & orders';
  String get watchVideo => isHindi ? 'वीडियो देखें' : 'Watch Video';

  String get localUpdatesTitle =>
      isHindi ? 'बाज़ार अपडेट्स' : 'Local Updates';
  String get localUpdatesSubtitle => isHindi
      ? 'बाज़ार की नई दुकानें और व्यावसायिक अपडेट'
      : 'New local shops & Naurangia market announcements';
  String get seeAll => isHindi ? 'सभी देखें' : 'See All';
}

final appStringsProvider = Provider<AppStrings>((ref) {
  final locale = ref.watch(localeProvider);
  return AppStrings(locale.languageCode);
});

