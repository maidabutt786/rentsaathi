# RentSaathi Part 2 — status

Last updated: 2026-12-16

## Done

### Phase 0 — audit and Git
- Backup tag `backup-before-part2` created and pushed.
- Baseline recorded in `docs/BASELINE.md` (all suites green).
- `.gitignore` fixed: dataset, `raw/`, model weights, metadata, metrics and confusion-matrix files
  are no longer ignored. Secrets/dependencies/caches/build/emulator data stay ignored.
- `docs/AUDIT.md`, `docs/DATA_MODEL_ACTUAL.md`, `docs/TEAM_GIT_GUIDE.md`,
  `scripts/retrain-image-model.ps1`.

### Phase 1 — admin access and validation
- Branded `/admin/login` guarded by the `admin` custom claim; non-admins are signed out with
  “Not authorized”.
- `functions/scripts/create-admin.mjs` CLI (emulator + production, credentials never committed).
- Admin “Admins” page + `manageAdmins` callable (list/create/revoke, last admin protected).
- Seed script refuses real projects without `--force-production` + typed confirmation; demo admin
  only on the emulator.
- Strict shared validation (`web/src/lib/validation.js`) on sign-up, login, forgot-password and the
  landlord listing form; password strength meter; optional Pakistani phone; email-verification
  banner with resend.
- Firestore rules: admin claim, profile field validation, role/verification/suspension locked for
  normal users, verified-email gate on listings/messages/reviews, review report/moderation fields.

### Phase 2 — image AI end to end
- `/analyze-image` (URL, base64, multipart) and per-photo `images` in `/analyze-listing`.
- `/health` reports weights found/loaded, mode, class names, index size and an honest warning;
  `/metrics` reads the owner's file and never regenerates it.
- Class order is read from the checkpoint/metadata, never guessed.
- `ai.status` (`pending` / `done` / `error`) and `ai.error` are always written; the listing stays
  visible while analysis runs or fails.
- `analyzeImages` callable for the pre-publish “Check my photos”; `aiHealth`, `aiMetrics`,
  `analyzeTestImage` admin callables; owner-or-admin re-run.
- Website: AI trust panel with gauge, mode label, reasons, analyzed time, per-photo chips; landlord
  live check; admin flagged queue with per-photo + duplicate; AI Health page.
- Tests: AI service 49 passing, functions 10 passing, web 36 passing (including `TrustPanel`).
- `scripts/ai-smoke-test.ps1`, `scripts/ai-e2e-test.mjs`, `docs/AI_E2E_VERIFICATION.md`.

### Phase 3 — website verification
- `docs/REQUIREMENTS_MATRIX.md` (website, AI and mobile rows with status and evidence).
- `docs/USABILITY_TEST_PLAN.md`.
- `docs/TEAM_SETUP.md` (shared Firebase project, Blaze cost note, secrets, tunnel, persistence).
- `RUN_LOCALLY.md` and updated root `README.md`.

### Phases 4–7 — Flutter app
- Complete `mobile/` app: auth, search/filters/map, listing detail with AI trust and per-photo
  chips, chat, visits, reviews, favourites, saved searches, landlord dashboard/form/verification,
  notifications, profile.
- Same Firebase project, Firestore model, Cloud Functions and `ai` map as the website.
- Admin accounts are signed out with “use the web panel”.
- Brand theme from `branding/tokens.json`, launcher icons from the house icon.
- `flutter analyze` clean; `flutter test` 19 passing; `mobile/README.md` documents commands and
  sandbox limits.

### Trained weights (after owner pushed `image_cnn.pt`)
- `ai-service/models/image_cnn.pt` is now in the repository (about 16 MB). `/health` reports
  `mode: trained`, `weightsFound: true`, `classifierLoaded: true`, version
  `image-cnn-efficientnet_b0-202612131541`, classes `genuine`, `stock_or_reused`.
- Real inference was run on the owner's test images. A genuine test image returned
  `genuineProb 0.6486`; a stock test image returned `stockOrReusedProb 0.422` (below the 0.5
  threshold, so labelled original — an honest model result, not a code failure).
- The checkpoint contains its own evaluation: 30 validation and 30 test images, test accuracy
  0.7667, precision 1.0, recall 0.5333, F1 0.6957, ROC-AUC 0.9333. `/metrics` now prefers the
  loaded checkpoint so the page matches the weights serving requests. The older
  `reports/metrics.json` (23 images, accuracy 0.913) is still read-only and is flagged as a
  different model version.

### Final integration fixes
- One project id (`rentsaathi-e08ef`) is used by `.firebaserc`, the seed/admin scripts, the web env
  example and the app, so emulator Cloud Function calls and seeded users live in the same namespace.
- Admin access is now claim-only in Firestore rules and in the AI admin callables.
- Admin pages no longer label the owner's metrics file as a “trained model” while the service is in
  bootstrap mode; landlord pre-publish checks show the same warning.
- Mobile search has working pagination; the notifications visit link is fixed.
- `firebase/firestore.indexes.json` includes the mobile favourites index.

## In progress
- Nothing.

## Remaining / not verifiable in this sandbox
- **Trained weights**: now present and verified in trained mode.
- **Firebase Emulator Suite**: no Java and no Firebase CLI in the sandbox. The AI service was run
  and exercised with real dataset images; the Emulator Suite + `ai-e2e-test.mjs` must be run on the
  owner's laptop.
- **Android APK / iOS build**: no Android SDK or macOS here. `flutter analyze` and `flutter test`
  pass.
- **Real Firebase project**: not deployed from the sandbox.

## Quick re-check

```powershell
cd ai-service; python -m pytest -q
cd ..\dataset-tools; python -m pytest -q
cd ..\functions; npm test
cd ..\web; npm test; npm run build
cd ..\mobile; flutter analyze; flutter test
```
