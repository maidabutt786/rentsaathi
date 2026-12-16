# RentSaathi Part 2 — changed and new files

Last updated: 2026-12-16

Every existing file below was edited in place; nothing was moved, renamed or deleted. The
dataset, `raw/`, `models/` weights, metadata, metrics and confusion-matrix files were not touched.

## Phase 0 — audit and Git

| File | Why |
|------|-----|
| `.gitignore` | Removed the rules that silently ignored `dataset/`, `raw/`, model weights and metrics; kept secrets, dependencies, caches and build output ignored. |
| `docs/BASELINE.md` | New: test/build results captured before any Part 2 change. |
| `docs/AUDIT.md` | New: what exists, what was broken and why, what is missing. |
| `docs/DATA_MODEL_ACTUAL.md` | New: the Firestore model actually used by the website; the mobile app follows it. |
| `docs/TEAM_GIT_GUIDE.md` | New: simple Windows + GitHub Desktop guide for model/dataset pushes. |
| `scripts/retrain-image-model.ps1` | New: runs the existing `train.py` into `models/retrained_<date>/` without touching existing files. |

## Phase 1 — admin access and validation

| File | Why |
|------|-----|
| `firebase/firestore.rules` | Admin claim checks, profile field validation, locked role/verification/suspension, verified-email gate, review report fields. |
| `functions/src/admin.js` | New: `manageAdmins` callable (list/create/revoke, last-admin protection). |
| `functions/src/index.js` | Exports `manageAdmins`; later also the AI callables. |
| `functions/scripts/create-admin.mjs` | New: CLI that creates an admin user, sets the claim and writes `users/{uid}`. |
| `web/scripts/seed.mjs` | Sets admin claims on the emulator and refuses real projects without `--force-production` + typed confirmation. |
| `web/src/context/AuthContext.jsx` | Hardened logout, admin claim detection, `refreshProfile`, expanded friendly auth error map. |
| `web/src/components/layout/ProtectedRoute.jsx` | Admin gate (`requiresAdmin`) with “Not authorized”. |
| `web/src/components/layout/Layout.jsx` | Renders the email-verification banner above the page. |
| `web/src/components/layout/VerifyEmailBanner.jsx` | New: “Verify your email” banner with resend cooldown. |
| `web/src/components/layout/AdminLayout.jsx` | Adds the Admins and AI health navigation items. |
| `web/src/pages/auth/AdminLoginPage.jsx` | New: branded `/admin/login`, no public sign-up link, signs out non-admins. |
| `web/src/pages/auth/LoginPage.jsx` | Shared validation, friendly errors, show/hide password, role redirect. |
| `web/src/pages/auth/SignupPage.jsx` | Strict validation, strength meter, phone, terms checkbox, submit gating. |
| `web/src/pages/auth/ForgotPasswordPage.jsx` | Shared email validation and no account enumeration. |
| `web/src/pages/landlord/ListingFormPage.jsx` | Strict listing validation plus the pre-publish photo check. |
| `web/src/pages/admin/AdminsPage.jsx` | New: create/invite/revoke admins. |
| `web/src/lib/adminApi.js` | New: wrappers for the admin callables. |
| `web/src/lib/validation.js` | New: shared validators used by the forms and mirrored by rules/functions. |
| `web/src/lib/validation.test.js` | New: validator tests. |
| `web/src/App.jsx` | Adds `/admin/login`, `/admin/admins` and `/admin/ai-health` routes. |
| `functions/package-lock.json` | New: reproducible install for the functions package. |

## Phase 2 — image AI end to end

| File | Why |
|------|-----|
| `ai-service/app/schemas.py` | Adds `ImageAnalysis`, `AnalyzeImageRequest`, `images` on the listing response and richer health fields. |
| `ai-service/app/classifier.py` | Reads class order from the checkpoint/metadata (never guessed), exposes class names and load errors, per-image prediction. |
| `ai-service/app/service.py` | Per-image verdicts, `/analyze-image` helpers, honest health warning, metrics fallback to the owner's file, Firestore index restore/persist. |
| `ai-service/app/main.py` | Adds `POST /analyze-image` (URL, base64 or multipart). |
| `ai-service/.env.example` | Documents the emulator Firestore variables and the shared API key. |
| `ai-service/tests/test_image_analysis.py` | New: per-image, `/analyze-image`, health warning and metrics tests. |
| `functions/src/listing.js` | Adds `status`, `error`, `images` to the AI payload plus pending/error builders. |
| `functions/src/aiClient.js` | Adds health, metrics and single-image calls. |
| `functions/src/index.js` | Writes pending/done/error, per-image results, owner-or-admin re-run, `analyzeImages`, `aiHealth`, `aiMetrics`, `analyzeTestImage` with rate limiting. |
| `functions/src/config.js` | Raises the AI timeout to 30 s so a cold model load does not fail. |
| `functions/.env.example` | Documents `functions/.env.local` for the emulator and a 30 s timeout for the first model load. |
| `functions/tests/listing.test.js` | Covers the new AI payload fields and error/pending builders. |
| `web/src/lib/listingsApi.js` | Real-time listing subscription, `analyzeImages`, health/metrics/test-image wrappers. |
| `web/src/components/listings/AiPhotoStrip.jsx` | New: per-photo verdict chips in plain words. |
| `web/src/components/listings/TrustBadge.jsx` | Pending / error / missing states; correct high-risk icon. |
| `web/src/components/listings/TrustBadge.test.jsx` | Updated for the new pending/error labels. |
| `web/src/components/listings/TrustPanel.jsx` | Status branches, gauge, mode label, honest bootstrap warning, per-photo strip, re-run button. |
| `web/src/components/listings/TrustPanel.test.jsx` | New: proves the UI renders pending, per-photo chips and the error/re-run state. |
| `web/src/pages/public/ListingDetailPage.jsx` | Real-time AI updates, duplicate comparison refresh, owner/admin re-run. |
| `web/src/pages/admin/FlaggedListingsPage.jsx` | Shows the per-photo result next to the matched duplicate. |
| `web/src/pages/admin/AiHealthPage.jsx` | New: `/health`, the owner's read-only metrics, and a test-image tool. |
| `web/src/App.jsx` | Adds the AI health route. |
| `web/.env.example` | Documents the full local stack variables (`VITE_USE_EMULATORS`, `VITE_DEMO_MODE=false`, storage provider, AI URL). |
| `scripts/ai-smoke-test.ps1` | New: Windows-friendly read-only smoke test. |
| `scripts/ai-e2e-test.mjs` | New: Emulator Suite + AI service end-to-end assertion. |
| `docs/AI_E2E_VERIFICATION.md` | New: root causes, start commands, captured outputs, troubleshooting. |

## Phase 3 — website verification

| File | Why |
|------|-----|
| `docs/REQUIREMENTS_MATRIX.md` | New: one row per proposal item, with status, location and how it was checked. |
| `docs/USABILITY_TEST_PLAN.md` | New: 20-minute student/landlord script and feedback form. |
| `docs/TEAM_SETUP.md` | New: shared Firebase project, Blaze cost note, secrets, tunnel and emulator persistence. |
| `RUN_LOCALLY.md` | New: PowerShell commands for emulators, AI service, website, admin and app. |
| `README.md` | Updated Part 2 status, dataset/model tracking, new AI endpoints and app section, current test counts. |
| `STATUS.md` | Updated phase status. |

## Phases 4–7 — Flutter app (`mobile/`)

The whole `mobile/` folder is new. It contains the Flutter project, feature screens, services,
models, router, theme, Android/iOS hosts, launcher icons and tests. The app uses the same Firebase
project, Firestore model, Cloud Functions and `ai` map as the website. Admin accounts are blocked
with a message to use the web panel.

Key mobile files:

| File | Why |
|------|-----|
| `mobile/lib/main.dart` | App entry: Firebase init, session start, provider scope, router. |
| `mobile/lib/core/*` | Environment flags, theme from `branding/tokens.json`, validators, constants. |
| `mobile/lib/models/*` | `Listing` with the `ai` map, `User`, `Chat`, `Visit`. |
| `mobile/lib/services/*` | Auth, listings, chats, visits, reviews, favourites, saved searches. |
| `mobile/lib/providers/session.dart` | Session, role, email verification and admin-account block. |
| `mobile/lib/router/*` | Role-based routes and the bottom navigation shell. |
| `mobile/lib/features/auth/*` | Login, sign-up, forgot password, verify email. |
| `mobile/lib/features/search/*` | Keyword, price, room type, gender, university, distance, sort, list/map. |
| `mobile/lib/features/listings/listing_detail_screen.dart` | Gallery, AI trust card, per-photo chips, chat/visit/review actions. |
| `mobile/lib/widgets/ai_trust.dart` | AI badge, reasons, score and per-photo verdict chips. |
| `mobile/lib/features/landlord/*` | Dashboard, create/edit/pause/delete, “Check my photos”, verification upload. |
| `mobile/lib/features/chat/*` | Real-time inbox and messages. |
| `mobile/lib/features/visits/*`, `reviews/*` | Visit lifecycle and review submission. |
| `mobile/lib/features/favorites/*` | Favourites and saved searches. |
| `mobile/lib/features/notifications/*` | In-app notification centre. |
| `mobile/lib/features/profile/*` | Profile edit, verification status, sign out. |
| `mobile/test/*` | Validators, models, login, sign-up, AI badge/per-photo widget tests. |
| `mobile/android/*` | Launcher icons generated from `branding/rentsaathi-icon.png`, label, permissions, optional Maps key. |
| `mobile/README.md` | Exact PowerShell commands, emulator/shared modes, troubleshooting, sandbox limits. |


## Final integration fixes

| File | Why |
|------|-----|
| `.firebaserc` | Default project now `rentsaathi-e08ef`, the same id used by `web/.env.example`, the seed script, the admin CLI and the app, so emulator Functions calls are not sent to a different project namespace. |
| `web/scripts/seed.mjs` | Reads the project id from `.firebaserc` instead of a separate hard-coded demo id. |
| `firebase/firestore.rules` | Admin access now comes only from the `admin: true` custom claim; the users-doc role is no longer a fallback. |
| `functions/src/index.js` | AI admin callables also require the `admin` claim only. |
| `firebase/firestore.indexes.json` | Added the `favorites` (`studentId` + `listingId`) index used by the mobile favourite toggle. |
| `ai-service/app/service.py` | `/metrics` reports the mode actually loaded (`bootstrap` now), with a note that the numbers are the owner's small-set evaluation. |
| `web/src/pages/admin/AdminOverviewPage.jsx`, `AnalyticsPage.jsx` | No longer call a metrics file “trained model” when the weights are not loaded. |
| `web/src/pages/landlord/ListingFormPage.jsx` | The pre-publish photo check now shows the “basic checks only” warning when weights are missing. |
| `web/src/pages/public/AboutPage.jsx` | Honest wording about trained weights versus basic checks. |
| `mobile/lib/features/search/search_screen.dart` | Added “Load more rooms” pagination and resets the page on a new search. |
| `mobile/lib/features/notifications/notifications_screen.dart` | Fixed a landlord visit link that pointed at a non-existent route. |
| `mobile/lib/firebase_options.dart`, `mobile/README.md` | Placeholder project id now matches `.firebaserc`. |
| `scripts/ai-e2e-test.mjs`, `functions/scripts/create-admin.mjs` | Default project id matches `.firebaserc`; CLI still accepts `--project`. |
| `docs/DATA_MODEL_ACTUAL.md` | Corrected `ai.images[].phashMatch` to a boolean, matching the service schema. |
| `web/src/lib/firebase.js` | Placeholder Firebase config now uses the same `rentsaathi-e08ef` project id as `.firebaserc`. |
| `mobile/lib/models/listing.dart`, `mobile/lib/features/landlord/listing_form_screen.dart` | Mobile-created listings store the landlord's verification status so the trust card is accurate. |
| `README.md`, `RUN_LOCALLY.md`, `docs/TEAM_SETUP.md`, `mobile/README.md` | Project-id examples now match `.firebaserc`; shared-project command uses the real project id. |
| `functions/.env.example`, `functions/README.md`, `README.md`, `docs/TEAM_SETUP.md` | Corrected production AI settings: the functions use `defineString`, so values go in `functions/.env.<project-id>` or Cloud Run variables, not `functions:secrets:set`. |

## Post-delivery: owner pushed `ai-service/models/image_cnn.pt`

| File | Why |
|---|---|
| `ai-service/app/classifier.py` | Reads and keeps the metrics and training time stored inside the checkpoint, without changing the checkpoint or metadata files. |
| `ai-service/app/service.py` | `/metrics` now prefers the loaded checkpoint's own metrics, so the numbers match the serving weights; the older metrics file is reported as a different model version instead of being shown as current. |
| `ai-service/tests/test_image_analysis.py` | Added a test proving checkpoint metrics take precedence and the note uses the real sample count. |
| `web/src/pages/admin/AiHealthPage.jsx` | Shows the real sample count, checkpoint model version and an honest warning when the separate metrics file is older. |
| `docs/AI_E2E_VERIFICATION.md` | Added captured trained-mode health, inference and metrics output. |
| `docs/AUDIT.md`, `docs/REQUIREMENTS_MATRIX.md`, `STATUS.md`, `README.md` | Updated the status from “weights missing” to “weights present and verified”. |
