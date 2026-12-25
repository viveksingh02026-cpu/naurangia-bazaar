---
name: naurangia-ai-product-assistant
description: Architecture, security invariants, state machine, file/Gemini/image pipelines, and operational guide for the Naurangia Bazaar AI Product Listing Assistant.
---

# Naurangia Bazaar — AI Product Listing Assistant Skill

## Overview
The **AI Product Listing Assistant** extends the existing Naurangia Bazaar v2 platform (`/`) without modifying unrelated customer catalog browsing or replacing existing database collections (`users`, `shops`, `products`, `categories`, `orders`, `auditLogs`, `settings`).

---

## 1. Workspaces & Entry Points
- **Seller AI Workspace ("Naurangia AI Product Assistant"):**
  - File: `lib/features/seller/ai/seller_ai_assistant_screen.dart`
  - Route: `/seller/ai-assistant` (plus launch buttons on `SellerDashboardTab` & `SellerProductsTab`)
  - Features: Bulk multi-format upload (`XLSX`, `CSV`, `PDF`, `TXT`, `ZIP`, `JPG`, `JPEG`, `PNG`, `WEBP`), multi-photo/camera capture, Hindi/English AI Chat assistant, quota badge, draft editor, missing-info & duplicate alerts, original vs enhanced WebP image toggle, failed job retry, and seller confirmation submission.
- **Admin AI Control Center ("AI Product Review"):**
  - File: `lib/features/admin/tabs/admin_ai_review_tab.dart`
  - Section: Admin Sidebar index `12` (`AdminShellScreen`)
  - Features: Pending product review queue (`collectionGroup('items')`), bulk & individual **Approve & Publish**, **Request Corrections**, **Reject with Reason**, all seller upload jobs table, seller-wise AI usage & cost statistics, monthly spend cap & quota configuration (`settings/ai_config`), and immutable `product_audit_logs` viewer.

---

## 2. Database Schema (`naurangia-bazaar-db`)
> **Critical:** Cloud Functions MUST initialize Firestore using `getFirestore(app, 'naurangia-bazaar-db')` (see `functions/src/config/firebase.ts`), never the default `(default)` database.

- `product_import_jobs/{jobId}` — Job metadata, sanitized file manifests (`sha256`, `detectedMimeType`), item status counters, `retryCount`/`maxRetries`, AI token & cost estimates.
- `product_import_jobs/{jobId}/items/{itemId}` — Draft items with extracted/edited product fields matching `Product`, `originalImagePaths`/`originalImageUrls` (immutable), `enhancedImagePath`/`enhancedImageUrl`, `selectedImageMode` (`original` | `enhanced`), `missingFields`, `validationErrors`, `duplicateCandidates`, `sellerConfirmed`, `adminApproved`, `publishedProductId`.
- `product_audit_logs/{logId}` — Append-only audit trail (`ai_extracted`, `image_enhanced`, `item_edited`, `submitted_for_review`, `admin_approve_and_publish`, `admin_reject`, `job_retried`, `job_failed`).
- `ai_usage_quotas/{shopId}` — Server-managed IST daily limits (`jobsToday`, `aiItemsToday`, `enhancementsToday`) & cumulative tokens/cost.
- `ai_monthly_usage/{monthKey}` — Server-managed monthly platform token & USD spend tracking.
- `ai_extraction_cache/{cacheKey}` — Server-only 7-day SHA-256 extraction cache avoiding duplicate Gemini API charges.
- `settings/ai_config` — Admin-managed AI runtime toggles, budget ceiling, daily quotas, and model configuration.

---

## 3. Mandatory Approval State Machine
Enforced in **both** `firestore.rules` AND `functions/src/services/stateMachine.ts`:

`UPLOADED` -> `PROCESSING` -> `DRAFT` -> `SELLER_CONFIRMED` -> `PENDING_ADMIN_REVIEW` -> `APPROVED` -> `PUBLISHED`

Additional recovery/moderation states: `NEEDS_CORRECTION`, `REJECTED`, `FAILED`, `ARCHIVED`.

### Strict Security Invariants
1. **AI cannot approve or publish products** (`assertValidStateTransition` forbids `actorRole: 'ai'` on `APPROVED` / `PUBLISHED`).
2. **Sellers cannot approve or publish products** (`firestore.rules` blocks Seller writes to `PENDING_ADMIN_REVIEW`, `APPROVED`, `PUBLISHED`, `REJECTED`, `adminApproved`, `publishedProductId`, or `originalImageUrls`).
3. **Only authorized Admin triggers approval** (`assertAuthorizedAdmin` verifies `users/{uid}` in `naurangia-bazaar-db`).
4. **Only trusted backend writes `PUBLISHED` & public `products/{productId}`** (atomic Firestore transaction inside `adminModerateAndPublishItems`).
5. **Firebase Storage rules (`storage.rules`) use Auth custom claims** (`role`, `shopId`, `sellerApproved`, `active` synced via `syncUserClaimsOnProfileWrite` / `syncMyAuthClaims`) because Storage Rules do not support reading named Firestore databases. Original images and raw uploads are write-once (`allow update, delete: if false`).

---

## 4. Backend Services (`functions/src/`)
- `services/fileProcessor/mimeValidator.ts` — Magic-byte MIME verification (`%PDF-`, `PK\x03\x04` + OpenXML structure check for XLSX vs ZIP, JPEG/PNG/WEBP headers, UTF-8 text validation, binary/script/SVG blocking).
- `services/fileProcessor/zipExtractor.ts` — Safe ZIP extraction with path-traversal rejection, symlink rejection, entry cap (`250`), compression ratio guard (`120:1`), and cumulative byte limit (`64 MB`).
- `services/fileProcessor/documentParser.ts` — `ExcelJS` XLSX parsing, `csv-parse` CSV parsing, `pdf-parse` v2 text + scanned-PDF flagging, unit normalization, batch chunking (`14,000` chars).
- `services/geminiClient.ts` & `services/geminiExtractor.ts` — Server-side `@google/genai` (`>= 3.8.0`) using `gemini-helium` Interactions API (`store: false`, `response_format` JSON schema) validated with `zod`, plus `ai_extraction_cache`, deterministic fallback category matching, and Hindi/English Seller AI Chat.
- `services/catalogMatcher.ts` — Filename/token image matching and `comparisonKey`/Jaccard duplicate product alerts.
- `services/imageEnhancer.ts` — Optional `gemini-nano-banana-3` (`v1beta`, background removal keeping packaging labels untouched) + `sharp` studio `#FFFFFF` canvas, EXIF auto-orient/strip, sharpen, and WebP conversion while keeping original photos immutable.
- `services/authAndQuota.ts` — RBAC enforcement, IST daily quota transactions, and monthly budget ceiling checks.

---

## 5. Verification Commands
```bash
# Flutter static analysis & tests
flutter analyze
flutter test --reporter expanded

# Cloud Functions TypeScript build & Vitest unit/security suite
npm --prefix functions run build
npm --prefix functions test

# Firebase Emulator Suite (Firestore + Storage security rules)
cd tests/firestore-rules
./node_modules/.bin/firebase emulators:exec --config ../../firebase.json --only firestore,storage --project gentle-seat-dlcf1 "npm test"
```
