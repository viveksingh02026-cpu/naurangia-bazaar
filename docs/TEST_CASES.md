# Test Cases & Verification Matrix — Naurangia Bazaar

## 1. Automated Flutter Unit & Widget Tests (`flutter test`)

| Suite | File | What It Verifies |
| :--- | :--- | :--- |
| **Domain Models** | `test/foundation_test.dart` | `AppUser` verified seller `shopId` requirement; `Product` required fields & canonical `comparisonKey` across `kg`/`kilogram`, `Litre`/`ltr`; `Shop.toSellerPermittedUpdateMap()` excludes `isApproved`, `isActive`, `sellerUid`. |
| **Price Comparison** | `test/foundation_test.dart` | `PriceComparisonEngine` ranks lowest in-stock offer first, computes savings, and excludes unapproved/inactive shops. |
| **Utilities & L10n** | `test/foundation_test.dart` | `ContactLauncher` normalizes 10-digit Indian phone numbers (`tel:+91...`, `https://wa.me/91...`), rejects `javascript:` image URLs; `AppFormatters` formats `₹` INR; `AppStrings` toggles EN/HI. |
| **Auth & Routing** | `test/auth_and_routing_test.dart` | `LoginScreen` validates empty fields, displays friendly auth errors, and navigates between public Customer view and `/login`. |
| **Admin Panel** | `test/admin_panel_test.dart` | `AdminShellScreen` renders market stats, creates a new shop via dialog, moderates/blocks a product (`Blocked by Admin`), and adapts between desktop (`1280x800`) and mobile (`390x844`). |
| **Seller Dashboard** | `test/seller_dashboard_test.dart` | `SellerShellScreen` performs quick price update, adds a new product without narrow-screen overflow (`390x844`), opens My Shop & Contact Admin, and views Product History. |
| **Customer App** | `test/customer_app_test.dart` | Empty marketplace renders cleanly with zero fake data (`test/widget_test.dart`); Customer flow traverses Home, Hindi/English toggle, Compare (`Save ₹8`, `Best Price`), Search + `In Stock Only`, Product Detail + cross-shop comparison, Shop Detail, and desktop `NavigationRail`. |

## 2. Firebase Emulator Suite Security Rules Tests (`tests/firestore-rules/firestore.rules.test.js`)

| Test Case | Expected Result |
| :--- | :--- |
| Unauthenticated reads on approved/active `shops`, active non-moderated `products` (`shopPublic: true`), active `categories`, `settings/public` | **ALLOW** |
| Unauthenticated reads on `users`, `auditLogs`, pending/suspended `shops`, inactive products, or unapproved shop products | **DENY** |
| Unauthenticated writes to any collection or unknown path (default-deny) | **DENY** |
| Public self-registration as `admin` or `seller`, or unverified admin email token | **DENY** |
| Seller trying to modify own `role`, `shopId`, or `isActive` | **DENY** |
| Displaced seller (previous `sellerUid` replaced on shop) trying to read `auditLogs` or edit shop | **DENY** |
| Admin creating shops, verified sellers (with non-null `shopId`), moderating products (`isModeratedBlocked: true`), updating `settings/public` | **ALLOW** |
| Admin creating seller without `shopId` | **DENY** |
| Seller re-activating or clearing `isModeratedBlocked` on Admin-blocked product | **DENY** |
| Seller updating permitted shop fields (`phone`, `openingHours`, `isOpen`) on own approved shop | **ALLOW** |
| Seller updating `isApproved` or another shop (`shopB`), or creating negative-price / invalid-unit (`quintal`) / cross-shop products, or deleting products | **DENY** |
| Suspended seller (`isActive: false`) trying to update own shop's product | **DENY** |
| Seller querying/appending `auditLogs` for own `shopId` and own product in batch/existing | **ALLOW** |
| Seller spoofing arbitrary `action`, referencing foreign `productId`, updating, or deleting `auditLogs` | **DENY** |

## 3. Manual QA Acceptance Checks
1. Verify Android APK installs and launches cleanly on a physical or emulated Android device (Android 8.0+ / API 26+).
2. Verify tapping **Call** opens the phone dialer with `+91...` and **WhatsApp** opens `wa.me/91...` with prefilled product text.
3. Verify slow-3G throttling in Chrome DevTools keeps layout responsive and displays fallback icons cleanly when images fail.
4. Verify no cart, checkout, payment, or order UI exists anywhere in Customer, Seller, or Admin flows.
