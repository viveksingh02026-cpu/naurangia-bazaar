# Google Play Reviewer Test Account & App Access Guide

> **Security Note:** Never store or commit real demo passwords into GitHub or chat logs. Replace `<YOUR_REVIEWER_PASSWORD>` directly inside Firebase Console and Google Play Console.

---

## 1. Create the Demo Customer Account in Firebase Console (No OTP Required)

1. Open **Firebase Console** → project **`naurangia-bazaar-new`**.
2. Go to **Authentication → Sign-in method** and ensure **Email/Password** is **Enabled**.
3. Go to **Authentication → Users → Add user**:
   - **Email:** `reviewer@naurangiabazaar.in` *(or any dedicated email you choose)*
   - **Password:** Create a strong password (keep it only in your private Play Console note, not in Git).
4. **First-Login Auto-Profile Ready:** When the reviewer signs in via Email/Password, the app does **not** ask for OTP and does **not** block unverified emails (`emailVerified` is not required for Email/Password customer login). If `users/{uid}` does not exist yet, `signInWithEmailAndPassword` automatically creates an approved `customer` profile under `users/{uid}` so the reviewer lands cleanly on the Home screen.
   - *(Recommended before Play Console submission)*: Sign in once with `reviewer@naurangiabazaar.in` on your own phone using the Release build to verify login + browsing + Cart/Account work on the very first tap.

---

## 2. Play Console → App Content → App Access Template

Navigate to **Play Console → Policy and programmes → App content → App access**, select:
- **`All or some functionality in my app is restricted`** → **Add instructions**

Fill the fields cleanly:
- **Name:** `Demo Customer Account (Email / Password)`
- **Username / Phone / Email:** `reviewer@naurangiabazaar.in`
- **Password:** `<YOUR_REVIEWER_PASSWORD>`
- **Any other instructions (Paste below):**

```text
All public catalog browsing (Home, Categories, Shops, Products, Deals, and Search) works without signing in.

To sign in and test authenticated customer features (Saved Cart, Account Profile, Support Chat, and Account Deletion):
1. Open the app and tap the "Account" tab at the bottom navigation bar.
2. Tap "Sign In" (or "Shop Seller? Sign in with Login ID & Password").
3. Under the "Shop Seller / Admin Login" section (which accepts Email/Password login), enter:
   - Email: reviewer@naurangiabazaar.in
   - Password: <YOUR_REVIEWER_PASSWORD>
4. Tap the Sign In button below the Password field (no OTP or phone verification is required).
5. Admin (/admin) and Seller (/seller) portals are strictly restricted to verified store owners and marketplace administrators; this test account provides full Customer-tier access.
```
