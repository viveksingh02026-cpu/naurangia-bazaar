# Launch Checklist — Naurangia Bazaar (Naurangia Chauraha, UP)

## Pre-Launch Technical Verification
- [x] `flutter analyze` passes with 0 issues.
- [x] All unit & widget tests (`flutter test`) pass across mobile (`390x844`) and desktop (`1280x800`) viewports.
- [x] All Firestore Security Rules tests pass in the Firebase Emulator Suite (`tests/firestore-rules`).
- [ ] Firestore Security Rules independently audited (score >= 4/5) and released to `(default)` (`naurangia-bazaar-new`).
- [x] Zero hardcoded secrets, zero plaintext passwords in Firestore, zero fake shop/product seed data in production UI.
- [x] Production Web bundle (`flutter build web --release`) built and deployed to Cloud Run.
- [x] Production Android APK (`flutter build apk --release` + split-ABI) built in GitHub Actions with registered release SHA-1/SHA-256 fingerprints; install and smoke-test updated APK on physical Android phone.
- [ ] Email/Password sign-in provider enabled in Firebase Console → Authentication → Sign-in method (for Seller credentials).
- [ ] Composite Firestore indexes issued on `(default)` (`naurangia-bazaar-new`).

## Market Onboarding Steps (Go-Live in Naurangia Chauraha)
1. Sign in to `/admin` using the verified Market Admin Google account (`viveksingh02026@gmail.com`).
2. Open **Settings** tab and set **Admin Support Phone** and **WhatsApp** (displayed to sellers in Contact Admin and suspended account screens).
3. Open **Categories** tab and create initial bilingual categories (e.g., *Grocery / किराना*, *Dairy / डेयरी*, *Medical / मेडिकल*, *Hardware / हार्डवेयर*, *Agriculture & Seeds / कृषि व बीज*, *Stationery / स्टेशनरी*).
4. Open **Shops** tab and add each participating Naurangia Chauraha shop with verified phone, WhatsApp, address, landmark, and timings.
5. Open **Sellers** tab and create a seller login bound to each shop's verified `shopId`; share the initial email/password directly with the shopkeeper and ask them to update their password under **Change Password**.
6. Have each shopkeeper verify their **My Shop** profile and add/update their live prices and stock statuses.
7. Share the live Web URL and Android APK with Naurangia customers!
