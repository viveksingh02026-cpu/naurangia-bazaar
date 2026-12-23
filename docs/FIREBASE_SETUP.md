# Firebase Configuration Guide — Naurangia Bazaar

## 1. Free-Tier Service Architecture
- **Firebase Authentication:** Free Spark / Starter Tier supported.
- **Cloud Firestore (Enterprise named DB `naurangia-bazaar-db`):** Free tier supported.
- **Firestore Security Rules:** Free tier supported.
- **Firebase Hosting / Cloud Run:** Free tier supported.
- **Not Activated (Requires Paid Blaze Plan):** Cloud Storage for Firebase (all new default buckets require Blaze) and Cloud Functions. V1 intentionally avoids paid services.

---

## 2. Active Project Configuration
This workspace is wired to project `gentle-seat-dlcf1` (`asia-southeast1`) with named database `naurangia-bazaar-db` in:
- `firebase-applet-config.json`
- `lib/firebase_options.dart`
- `android/app/google-services.json`
- `.firebaserc`
- `firebase.json`
- `firestore.indexes.json`

To point to a different Firebase project later:
```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=<NEW_PROJECT_ID>
```
Then update `DefaultFirebaseOptions.firestoreDatabaseId` in `lib/firebase_options.dart`.

---

## 3. Enabling Seller Email/Password Sign-In
- **Google Sign-In** is already enabled for Web Auth (`gentle-seat-dlcf1`).
- For **Seller assigned Email/Password credentials** and **Change Password** in production:
  1. Open [Firebase Console Authentication Providers](https://console.firebase.google.com/project/gentle-seat-dlcf1/authentication/providers?utm_source=antigravity).
  2. Click **Add new provider → Email/Password**, toggle **Enable** on, and save.
  3. Keep public self-registration disabled in app UI (Firestore Rules already reject self-registration for `users/{uid}`).

---

## 4. Bootstrapping the First Admin Account
1. In `firestore.rules`, `isAdmin()` verifies `request.auth.token.email == 'viveksingh02026@gmail.com'` with `email_verified == true`.
2. Sign in at `/login` using **Sign in with Google** with `viveksingh02026@gmail.com`.
3. `FirebaseAuthRepository.ensureBootstrapAdminProfile()` automatically creates `users/{uid}` (`role: 'admin'`, `isActive: true`).
4. Never grant admin privileges from public registration forms or client self-writes.

---

## 5. Deploying Security Rules & Composite Indexes
```bash
gcloud alpha firebase security-rules release "cloud.firestore/naurangia-bazaar-db" \
  --source=firestore.rules \
  --project=gentle-seat-dlcf1 \
  --quiet
```
Create any required composite indexes in `firestore.indexes.json` via Firebase Console or `gcloud firestore indexes composite create` when queried in production.

---

## 6. Android Signing & SHA Certificate Fingerprints
- Android package: `com.naurangiabazaar.naurangia_bazaar` (Firebase Android App ID: `1:948627089034:android:d71a53735c7345490cef73`).
- GitHub Actions release builds sign every APK with a persistent PKCS12 release keystore stored in encrypted GitHub Actions Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) with SHA-1 `c2:e9:81:42:b3:90:ca:03:36:a0:ae:77:c1:26:d0:26:ba:31:61:66` and SHA-256 `cf:72:29:d3:d6:91:fd:ab:fd:79:ca:2a:69:3d:b0:60:95:80:29:e1:aa:ee:9c:b0:36:98:0a:ec:54:7a:c3:c5` registered in Firebase.
- If building an APK on a new local workstation with a local debug or upload keystore, register that keystore's SHA-1 and SHA-256 fingerprints in Firebase Project Settings and refresh `android/app/google-services.json`, otherwise Android OAuth / reCAPTCHA flows fail with `INVALID_CERT_HASH`.

