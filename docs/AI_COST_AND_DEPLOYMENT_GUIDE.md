# Naurangia Bazaar AI Product Assistant — Cost, Security & Deployment Guide

## 1. Cost & Usage Control Architecture
All AI inference, quota enforcement, and image processing run strictly server-side inside Cloud Functions v2 (`asia-southeast1`) to prevent abuse and protect budgets:

1. **Monthly Spending Cap (`settings/ai_config` + `ai_monthly_usage/{monthKey}`):**
   - `enforceAndReserveQuota()` runs an atomic Firestore transaction before every Gemini call.
   - If `totalCostUsd + estimatedCostUsd > monthlyBudgetUsd` (default `\$10.00/month`), requests are rejected cleanly with `resource-exhausted` — spending never silently exceeds Admin limits.
2. **Per-Shop Daily Quotas (`ai_usage_quotas/{shopId}`):**
   - Automatically resets daily at **00:00 IST (UTC+5:30)**.
   - Defaults: `10` import jobs/day, `150` AI-extracted items/day, `40` image enhancements/day per shop.
   - Configurable anytime by Market Admin in **Admin Panel -> AI Product Review -> Quotas & Budget**.
3. **Avoid Unnecessary Gemini Calls & Tokens:**
   - **Extraction Cache (`ai_extraction_cache/{sha256}`):** Identical catalog files/chunks reuse validated cached JSON for **7 days** at **\$0 cost**.
   - **Image Deduplication & Pre-Resize:** Source images are EXIF-oriented and resized to `<= 1024px` before multimodal or Nano Banana inference (`1K` output), and identical photos shared across batch items reuse a single enhanced `.webp` asset.
   - **Batch Chunking:** Large XLSX/CSV/TXT payloads are grouped into `<= 14,000`-character batches instead of 1-API-call-per-row.
   - **Emergency Kill Switch:** Admin can flip **Enable Seller AI Assistant** off (`settings/ai_config.enabled = false`) to halt all AI inference immediately.

---

## 2. Billing & Infrastructure Status (`gentle-seat-dlcf1`)
Currently, project `gentle-seat-dlcf1` runs on the **free Starter Tier** (`google/system:managedBy/GCP-SaaS` — no billing account linked).
- **Works Free Today:** Firestore (`naurangia-bazaar-db`), Firebase Auth, Cloud Run web server (`naurangia-bazaar`), Firebase Hosting, Firestore Security Rules, and local Firebase Emulator Suite (Auth, Firestore, Storage, Functions).
- **Requires Blaze Billing Upgrade Before Live Production Deploy:**
  - `cloudfunctions.googleapis.com` (Cloud Functions v2)
  - `firebasestorage.googleapis.com` (Firebase Storage + `storage.rules`)
  - `secretmanager.googleapis.com` (`GEMINI_API_KEY` server secret)
  - `cloudbuild.googleapis.com` & `artifactregistry.googleapis.com`

> Never commit API keys to Git or bundle `GEMINI_API_KEY` inside the Flutter Android APK or Web build.

---

## 3. Running Locally (Free Firebase Emulator Suite)
1. Copy `functions/.env.example` to `functions/.env.local` (gitignored) and add your development `GEMINI_API_KEY`:
   ```bash
   cp functions/.env.example functions/.env.local
   ```
2. Build Cloud Functions and start all Emulators:
   ```bash
   npm --prefix functions install
   npm --prefix functions run build
   ./tests/firestore-rules/node_modules/.bin/firebase emulators:start --only auth,functions,firestore,storage --project gentle-seat-dlcf1
   ```
3. Launch Flutter Web/Android pointed at Emulators:
   ```bash
   flutter run -d chrome --dart-define=USE_FIREBASE_EMULATORS=true
   ```

---

## 4. Production Deployment Steps (Once Blaze Billing is Approved)
1. **Upgrade Billing:** Link a billing account to `gentle-seat-dlcf1` (Blaze plan) and enable `cloudfunctions.googleapis.com`, `cloudbuild.googleapis.com`, `artifactregistry.googleapis.com`, `firebasestorage.googleapis.com`, `secretmanager.googleapis.com`, and `firebaseappcheck.googleapis.com`.
2. **Configure Server Secret (Never Plaintext Env):**
   ```bash
   firebase functions:secrets:set GEMINI_API_KEY --project gentle-seat-dlcf1
   ```
3. **Sync Admin/Seller Custom Claims:** After deploying functions, call `syncMyAuthClaims` (or re-save user profile doc so `syncUserClaimsOnProfileWrite` sets `role`, `shopId`, `sellerApproved`, `active` JWT claims required by `storage.rules`).
4. **Deploy Security Rules, Indexes & Cloud Functions:**
   ```bash
   firebase deploy --only firestore:rules,firestore:indexes,storage,functions --project gentle-seat-dlcf1
   ```
5. **Enable App Check Enforcement:**
   - Register Android **Play Integrity** and Web **reCAPTCHA v3** in Firebase Console -> App Check.
   - Set `ENFORCE_APP_CHECK=true` in Cloud Functions runtime environment and redeploy functions.
   - Build release web/APK with `--dart-define=ENABLE_APP_CHECK=true --dart-define=RECAPTCHA_SITE_KEY=<SITE_KEY>`.
6. **Build & Deploy Web + Android Release:**
   ```bash
   flutter build web --release
   flutter build apk --release --split-per-abi
   # Deploy web SPA via Cloud Run or Firebase Hosting
   ```
