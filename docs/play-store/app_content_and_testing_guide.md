# Play Console App Content Declarations & Closed Testing Guide — Naurangia Bazaar

Exact answers verified directly against `pubspec.yaml`, `pubspec.lock`, `Firestore` models, and the merged `base/manifest/AndroidManifest.xml` inside the signed `app-release.aab` (CI run `52487773301`).

### Verified `.aab` Binary & Permission Scan Summary
- **Merged Android Permissions (`app-release.aab`):** `INTERNET`, `ACCESS_NETWORK_STATE`, `WAKE_LOCK`, `DUMP`.
- **Absent from `.aab`:** `AD_ID` (Advertising ID), `CAMERA`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`.
- **Bundled Firebase / Google SDKs:** `firebase_auth`, `cloud_firestore`, `firebase_storage`, `firebase_app_check` (Play Integrity + reCAPTCHA), `firebase_installations`, `cloud_functions`, `google.android.gms.auth.api.signin` (`SignInHubActivity`).
- **Not Present:** `firebase_analytics`, `firebase_crashlytics`, `google_mobile_ads`.

---

## 1. Advertising ID (`Policy and programmes → App content → Advertising ID`)
- **Does your app use advertising ID?** → **`No`**
- **Reason:** Confirmed `com.google.android.gms.permission.AD_ID` is NOT present in `app-release.aab` and no Ad SDK / Firebase Analytics is bundled.

---

## 2. Privacy Policy (`App content → Privacy policy`)
- **Privacy policy URL:** `https://naurangia-bazaar.pages.dev/privacy-policy.html` *(verified `HTTP 200`)*

---

## 3. App Access (`App content → App access`)
- Select: **`All or some functionality in my app is restricted`**
- Add instructions using your Firebase demo customer account (`reviewer@naurangiabazaar.in`) from `docs/play-store/reviewer_test_account.md`.

---

## 4. Data Safety Form (`App content → Data safety`)

### Overview Questions
1. **Does your app collect or share any of the required user data types?** → **`Yes`**
2. **Is all of the user data collected by your app encrypted in transit?** → **`Yes`** *(All Firebase Auth/Firestore/Storage, Cloudflare Pages CDN, and Cloudflare Worker AI requests use HTTPS/TLS.)*
3. **Account Creation & Deletion:**
   - **Which of the following methods of account creation does your app support?** → Check **`Username, password and other authentication`** (Email/Password, Mobile OTP) and **`OAuth`** (Google Sign-In).
   - **Do you provide a way for users to request that their data is deleted?** → **`Yes`** *(In-app `Delete Account` + live web deletion page)*
   - **Delete account URL:** `https://naurangia-bazaar.pages.dev/account-deletion.html` *(verified `HTTP 200`)*

### Data Types to Declare (`Collected = Yes`, `Shared = No`*)
*(Firebase Auth, Cloud Firestore, and Cloudflare Workers act strictly as first-party service providers; we never sell data or transfer it to ad networks/data brokers.)*

| Play Console Category | Data Type | Collected | Shared | Optional or Required | Exact Reason in Naurangia Bazaar | Purpose(s) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Personal info** | **Name** | Yes | No | Users can choose whether collected (browse without login) | Customer profile, orders, seller owner name | App functionality, Account management |
| **Personal info** | **Email address** | Yes | No | Users can choose | Email/Password & Google Sign-In (`users/{uid}`) | App functionality, Account management |
| **Personal info** | **User IDs** | Yes | No | Users can choose | Firebase Authentication `uid` linked to profile/cart/orders | App functionality, Account management |
| **Personal info** | **Address** | Yes | No | Users can choose | Selected local delivery area, checkout address, seller shop address | App functionality |
| **Personal info** | **Phone number** | Yes | No | Users can choose | Customer contact at checkout & Seller shop phone/WhatsApp | App functionality, Account management |
| **Financial info** | **Purchase history** | Yes | No | Users can choose | Customer orders (`orders` collection) when ordering is enabled | App functionality |
| **Photos and videos** | **Photos** | Yes | No | Users can choose (optional) | User-picked shop/product photos, seller docs, optional UPI screenshot, or Seller AI bill scan via `image_picker` / `file_picker` | App functionality |
| **Messages** | **Other in-app messages** | Yes | No | Users can choose (optional) | In-app Support Tickets (`support_tickets`) & order delivery notes | App functionality |
| **Device or other IDs** | **Device or other IDs** | Yes | No | Collected automatically when SDK runs | Firebase Installations ID & Firebase App Check (Play Integrity) anti-abuse/attestation | App functionality, Fraud prevention, security, and compliance |

- **What to leave UNCHECKED (`No`):**
  - Precise / Approximate GPS Location (`ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` not used)
  - Credit card / Bank account info (COD & external UPI app only)
  - Contacts, Calendar, Audio files, Health/Fitness, Web browsing, Crash logs (`firebase_crashlytics` not installed)

---

## 5. Target Audience & Content (`App content → Target audience and content`)
- **Target age groups:** Check **`18 and over`** *(safe recommended option for an e-commerce/local shopping & merchant marketplace app so strict child-directed Families policies do not trigger unnecessarily).*
- **Could your store listing unintentionally appeal to children?** → **`No`**

---

## 6. Content Rating (`App content → Content rating`)
Start the IARC questionnaire (use `Naurangiabazaar@gmail.com`):
- **Category:** **`Utility, Productivity, Communication, or Other`** (or **`Consumer Store / Reference / Shopping`** if listed; Play IARC categorizes marketplace apps under Utility/Store/Other).
- **Violence / Fear / Sexuality / Gambling / Controlled Substances / Profanity:** Answer **`No`** to all.
- **Does the app allow users to interact or exchange content?** → Note: Customers can post public shop reviews (`reviews`), and app does NOT offer open public P2P chat or unrestricted multimedia sharing -> **`No`** for unrestricted social user-to-user messaging.
- **Does the app share user's current physical location with other users?** → **`No`**
- **Does the app allow purchasing digital goods?** → **`No`** *(Physical local store goods only, COD / Seller UPI).*

---

## 7. Other App Content Declarations (Quick Checklist)
- **Ads (`Contains ads`):** **`No, my app does not contain ads`** *(Notice: Admin-managed local market promo banners inside the app showcase marketplace categories/offers, NOT third-party ad network ads — if asked specifically about third-party ads/AdMob, `No`; keep Promo Banners clearly marketplace-native.)*
- **Government apps:** **`No`**
- **News apps:** **`No`**
- **COVID-19 / Health apps:** **`No`**
- **Financial features:** **`My app doesn't provide any financial features`** *(It is a local shopping marketplace, not a bank/loan/crypto/wallet app; UPI payments happen outside the app via Customer's UPI app directly to Seller.)*

---

## 8. Closed Testing Launch Guide (12+ Testers × 14 Days Rule)

Because your Play Console Personal Account was created after November 13, 2023, Google Play requires **at least 12 testers opted-in continuously for 14 days** before unlocking Production.

1. **Collect 16–20 Active Gmail IDs:**
   - Ask 16–20 trusted friends, family members, or local Naurangia shopkeepers for the exact **Gmail ID logged into their Android phone's Play Store**.
   - Keeping **16–20** ensures that even if 2–4 people drop out, at least **12 remain active** for all 14 days.
2. **Upload `.aab` & Configure Closed Testing Track:**
   - Go to **Play Console → Test and release → Testing → Closed testing → Manage track**.
   - **Countries / regions:** Select **India** (or all countries if desired; India is fastest & primary target).
   - **Testers tab:** Create a **Tester email list** (`Naurangia Bazaar Testers`), paste all 16–20 Gmail IDs, save, and **check the list** on the Closed Testing **Testers** tab.
   - **Releases tab:** Upload `app-release.aab` (`version 2.0.0+8`), add Release notes, **Save → Review release → Start rollout to Closed testing** (this goes through Google review first, usually 1–3 days).
3. **Remember Firebase Play App Signing SHA Keys:**
   - As soon as Closed Testing `.aab` is uploaded, go to **Play Console → Test and release → App integrity → App signing** → copy **SHA-1** and **SHA-256** → add them in **Firebase Console (`naurangia-bazaar-new`) → Project settings → Your Android app**.
4. **Once Google Approves Closed Testing Release:**
   - Copy the **Join on Android / Join on Web** opt-in link from **Closed testing → Testers → How testers join your test**.
   - Send that link to all 16–20 testers on WhatsApp and ask them to:
     1. Tap **"Become a tester"** using their Play Store Gmail.
     2. Install **Naurangia Bazaar** directly from Play Store.
     3. Open and browse shops/products/search a few times over **14 continuous days** (and **do not uninstall** before 14 days).
5. **Apply for Production (After 14 Continuous Days):**
   - Play Console Dashboard will unlock **"Apply for production"**.
   - Fill out the short questionnaire honestly about your closed test feedback (e.g., tested with local shoppers and Naurangia shopkeepers, verified product browsing, photos, search, Hindi/English toggle, and login) and submit for final Production review!
