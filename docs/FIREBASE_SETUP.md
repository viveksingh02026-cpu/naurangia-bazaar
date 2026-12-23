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
