# NAURANGIA BAZAAR

**Tagline:** *Your Local Market, Now Digital.*  
**Region:** Naurangia Chauraha, Uttar Pradesh, India

Naurangia Bazaar is a hyperlocal product discovery and price-comparison catalog for participating shops in Naurangia Chauraha. Customers can browse approved local shops, search products by name, brand, category, or shop, compare identical items across shops, check stock availability and last-updated timestamps, and contact shopkeepers directly via phone or WhatsApp.

> **Scope (Version 1):** Product catalog & price comparison only. Shopping cart, online payments, orders, and delivery are intentionally excluded.

---

## Features by Role

### Customer App (Public Read-Only, No Login Required)
- **Bilingual UI:** Instant English (`en`) and Hindi (`hi`) switching across navigation, stock badges, categories, and shop notices.
- **Home Screen:** Market banner, global search bar, category strip, cross-shop price highlights, approved shops, and recent price updates.
- **Search & Filter:** Search by product, brand, category, or shop; filter by category and *In Stock Only*; sort by recent updates or price.
- **All Shops & Shop Details:** Browse approved shops, opening hours, open/closed status, shop inventory, and direct **Call** / **WhatsApp** buttons.
- **Product Details & Price Comparison:** View availability, last-updated time, prefilled WhatsApp inquiry, and side-by-side price offers ranked lowest first with savings calculation.
- **Low-End Device & Slow-Network Friendly:** Disk persistence enabled on Android (`25 MB` cache), lightweight vector icon fallbacks when photos are absent or slow to load.

### Seller Dashboard (`/seller`)
- **My Shop:** Toggle shop Open/Closed status and update permitted contact/location/timings fields (`phone`, `whatsapp`, `address`, `landmark`, `description`, `openingHours`, `imageUrl`, `isOpen`).
- **Product Management:** Add Product, Edit Product, one-tap Quick Price Update, and Stock Status controls (`In Stock`, `Low Stock`, `Out of Stock`).
- **Product History:** View shop-scoped `auditLogs` showing historical price and stock updates.
- **Account & Support:** Change Password (`EmailAuthProvider` re-authentication) and Contact Market Admin via Call/WhatsApp.

### Admin Panel (`/admin`)
- **Dashboard Statistics:** Live counts of approved shops, pending/suspended shops, active sellers, live products, out-of-stock items, and recent price updates.
- **Shop Management:** Create, edit, approve/unapprove, and suspend/activate shops (syncing `shopPublic` onto products).
- **Seller Account Management:** Create verified shop-bound seller credentials via a secondary `FirebaseApp` (without storing plaintext passwords in Firestore and without signing out the Admin), and approve/suspend seller accounts.
- **Product Moderation:** Approve or block individual products using an admin-only `isModeratedBlocked` flag that sellers cannot override.
- **Category Management:** Create and edit bilingual English/Hindi categories (`categories`).
- **Price Update Reports & Audit Logs:** Filter historical price/stock updates by shop and inspect immutable `auditLogs`.
- **App Settings:** Configure `settings/public` (market branding, support phone/WhatsApp, bilingual notice banner, and maintenance mode).

---

## Architecture & Database Schema

- **Stack:** Flutter (`3.50.0` stable, Android & Web), Dart (`3.14.0`), Riverpod (`flutter_riverpod`), GoRouter (`go_router`), Firebase Auth, Cloud Firestore (`naurangia-bazaar-db`), and `url_launcher`.
- **Free-Tier Billing Design:** Designed strictly for no-cost Firebase/Google Cloud tiers. Cloud Storage for Firebase and Cloud Functions require the paid Blaze plan, so V1 uses validated HTTPS `imageUrl` links with vector fallbacks and secondary-app seller provisioning.
- **Firestore Collections** (documented in `firebase-blueprint.json`):
  - `users/{uid}` — Role (`admin` | `seller`), verified `shopId`, `isActive` (never stores passwords).
  - `shops/{shopId}` — Shop profile, approval & active flags, `sellerUid`.
  - `products/{productId}` — Required fields: `productId`, `shopId`, `name`, `brand`, `categoryId`, `price`, `quantity`, `unit`, `stockStatus`, `imageUrl`, `isActive`, `createdAt`, `updatedAt` (plus `comparisonKey`, `isModeratedBlocked`, `shopPublic`).
  - `categories/{categoryId}` — Bilingual `nameEn`/`nameHi`, `iconKey`, `sortOrder`, `isActive`.
  - `settings/public` — Global branding, support phone/WhatsApp, notices, maintenance flag.
  - `auditLogs/{logId}` — Append-only immutable audit trail using server timestamps.

---

## Running Locally & Testing

### 1. Run Flutter Static Analysis & Unit/Widget Tests
```bash
flutter pub get
flutter analyze
flutter test
```

### 2. Run Firebase Emulator Suite Security Rules Tests
```bash
cd tests/firestore-rules
npm install
./node_modules/.bin/firebase emulators:exec --config ../../firebase.json --only firestore --project gentle-seat-dlcf1 "npm test"
```

### 3. Run Flutter App Against Local Firebase Emulators
```bash
npx firebase emulators:start --only auth,firestore
flutter run -d chrome --dart-define=USE_FIREBASE_EMULATORS=true
```

---

## Building & Deploying

### Android APK Build
```bash
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk
```
For low-end device size optimization, you can also build split per-ABI APKs:
```bash
flutter build apk --release --split-per-abi
```

### Responsive Web Build
```bash
flutter build web --release
# Output: build/web/
```

### Deploy Security Rules (`gcloud`)
```bash
gcloud alpha firebase security-rules release "cloud.firestore/naurangia-bazaar-db" \
  --source=firestore.rules \
  --project=<PROJECT_ID> \
  --quiet
```

### Deploy Web App (Cloud Run or Firebase Hosting)
- **Cloud Run (Static Node.js SPA Server):**
  ```bash
  flutter build web --release
  CLOUDSDK_CORE_INTERACTIVE_UX_STYLE=OFF gcloud alpha run deploy naurangia-bazaar \
    --project=<PROJECT_ID> --source . --no-build --base-image=nodejs22 \
    --run-upload --region=<REGION> --allow-unauthenticated --max=1 --no-cpu-boost \
    --labels=managed-by=antigravity --quiet
  ```
- **Firebase Hosting (Spark Plan):**
  ```bash
  flutter build web --release
  firebase deploy --only hosting,firestore:indexes
  ```

---

## Documentation Index
- [Project Analysis Report (Phase 1)](SKILL.md)
- [AI Assistant Architecture & Runbook (`SKILL.md`)](SKILL.md)
- [AI Cost Control & Deployment Guide](docs/AI_COST_AND_DEPLOYMENT_GUIDE.md)
- [Cloud Functions Environment Template](functions/.env.example)
- [Firebase Setup & Configuration Guide](docs/FIREBASE_SETUP.md)
- [Test Cases & Verification Matrix](docs/TEST_CASES.md)
- [Production Launch Checklist](docs/LAUNCH_CHECKLIST.md)
