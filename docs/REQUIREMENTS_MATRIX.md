# Requirements matrix — website and app against the proposal

Last updated: 2026-12-16

Status: **DONE** = working and checked; **PARTIAL** = working with a documented gap;
**MISSING** = not built; **OPTIONAL** = proposal allows it later; **OUT OF SCOPE** = Part 3/4.

## Website modules

| # | Requirement | Status | Where | How verified |
|---|---|---|---|---|
| W1 | Public listing portal: responsive browse/search | DONE | `web/src/pages/public/ListingsPage.jsx`, `HomePage.jsx` | `npm run build`; code review of filters, sorting, pagination, list/map. |
| W2 | Same filters as the app (price, room type, gender rule, university, distance) | DONE | `web/src/pages/public/ListingsPage.jsx`, `web/src/lib/constants.js` | Filter code compared with `mobile/lib/features/search/search_screen.dart`. |
| W3 | Listing detail page | DONE | `web/src/pages/public/ListingDetailPage.jsx` | Unit tests for `TrustPanel`; build; code review. |
| W4 | Contact-landlord form / chat | DONE | `LandlordCard`, `VisitRequestForm`, `web/src/pages/shared/ChatsPage.jsx` | Code review; chat uses `chats/{chatId}/messages`. |
| W5 | Usable without the app | DONE | Public routes | Signed-out public queries read `status == "active"` only (`fetchListings`). |
| W6 | Landlord bulk listing management | DONE | `web/src/pages/landlord/LandlordListingsPage.jsx` | Edit/delete/pause/activate actions present. |
| W7 | Upload ownership/CNIC documents | DONE | `web/src/pages/landlord/VerificationPage.jsx` | Uploads to `verification/{uid}/...`, sets `documents`, `verificationStatus: pending`. |
| W8 | Per-listing view and enquiry counts | DONE | `LandlordListingsPage`, `LandlordDashboardPage` | `viewCount`, `enquiryCount` columns/cards. |
| W9 | Admin approve/reject landlord verification | DONE | `web/src/pages/admin/VerificationQueuePage.jsx` | Approve/reject actions and status updates. |
| W10 | Admin queue of AI-flagged listings | DONE | `web/src/pages/admin/FlaggedListingsPage.jsx` | Reads `flaggedQueue`, shows score/reasons/per-photo results and duplicate. |
| W11 | Admin queue of flagged reviews | DONE | `web/src/pages/admin/FlaggedReviewsPage.jsx` | Users report a review; admin removes/restores; `reviews` rule allows report fields only. |
| W12 | Suspend users | DONE | `web/src/pages/admin/UsersPage.jsx` | Suspend/restore updates `suspended`; rules lock self-update. |
| W13 | Final moderation decisions | DONE | `AdminListingsPage.jsx`, `FlaggedListingsPage.jsx` | Remove/approve actions. |
| W14 | Reports: listings per city | DONE | `web/src/pages/admin/AnalyticsPage.jsx` | Bar chart from live listings. |
| W15 | Reports: average verified price per area | PARTIAL | `AnalyticsPage.jsx` | Shows average rent and rent per sqft **per city**. A separate “verified-only, per area” split is not built; no restyle was done. |
| W16 | Reports: fraud-flag rate | DONE | `AnalyticsPage.jsx` | Flag-rate line chart by month. |
| W17 | Reports: model performance over time | PARTIAL | `AnalyticsPage.jsx`, `AiHealthPage.jsx` | Current metrics are read from the owner's file. There is no history table, because the owner's file has one evaluation, not a time series. |
| W18 | Content pages: about, safety, FAQ, contact | DONE | `web/src/pages/public/*` | Routes in `App.jsx`; build. |
| W19 | Auth and role-based access shared by app and website | DONE | `AuthContext.jsx`, `ProtectedRoute.jsx`, `firebase/firestore.rules` | Admin claim gate, student/landlord/admin guards; mobile reads the same `users` doc. |
| W20 | Database/storage for users, listings, chats, reviews, images | DONE | `firebase/firestore.rules`, `firebase/storage.rules`, `docs/DATA_MODEL_ACTUAL.md` | Rules and model doc; emulator-backed flows. |
| W21 | Cloud Functions call the AI service and write scores back | DONE | `functions/src/index.js`, `functions/src/aiClient.js` | `functions npm test`; AI E2E script; per-photo payload tests. |
| W22 | In-app notifications | PARTIAL | `mobile/lib/features/notifications/notifications_screen.dart` | In-app notification centre is built for the app. The website has toasts but no notification centre; FCM push is optional and not enabled. |
| W23 | Email notifications (optional) | OPTIONAL | — | Proposal marks email optional. |
| W24 | AI Module 2 fair-price regression | OUT OF SCOPE | Stub `/predict-price`, “Fair price: coming soon” | Kept unchanged by instruction. |
| W25 | AI Module 3 fake-review NLP | OUT OF SCOPE | Stub `/analyze-review`, “pending” labels | Kept unchanged by instruction. |
| W26 | AI Module 4 recommendation engine | OUT OF SCOPE | Stub `/recommend` | Kept unchanged. |
| W27 | AI chatbot, Roman-Urdu NLP, payments, Urdu translations, accommodation-office portal | OUT OF SCOPE | — | Explicitly excluded in Part 2. |

## Image-AI module (website and app)

| # | Requirement | Status | Where | How verified |
|---|---|---|---|---|
| A1 | Per-photo ORIGINAL vs FAKE/REUSED verdict | DONE | `ai-service/app/service.py`, `ai.images` | `ai-service` pytest; smoke test output in `docs/AI_E2E_VERIFICATION.md`. |
| A2 | Overall verdict and score | DONE | `TrustPanel.jsx`, mobile `AiTrustCard` | Unit/widget tests; API output. |
| A3 | Duplicate match with another listing and similarity | DONE | `ai.duplicateOf`, `ai.duplicateSimilarity`, per-image fields | Duplicate proof in verification doc. |
| A4 | `ai.status` pending/done/error and `ai.error` | DONE | `functions/src/listing.js` | Functions tests; TrustPanel pending/error tests. |
| A5 | Listing stays visible while analysis is pending or failed | DONE | Public query uses `status` only; badge is neutral | `visibility.test.js`; code review. |
| A6 | “Re-run analysis” for owner and admin | DONE | `rerunListingAnalysis`, `TrustPanel` | Callable checks owner/admin; button rendered for both. |
| A7 | Pre-publish “Check my photos” | DONE | `ListingFormPage.jsx`, mobile listing form | Calls `analyzeImages`; per-photo sheet. |
| A8 | Admin flagged queue shows per-photo and duplicate side by side | DONE | `FlaggedListingsPage.jsx` | Code review. |
| A9 | Admin AI Health page with `/health` and owner metrics | DONE | `AiHealthPage.jsx` | Reads `aiHealth`/`aiMetrics`; shows the loaded checkpoint's 30-image test metrics and flags the older 23-image file as a different version. |
| A10 | Admin test-an-image tool, nothing stored | DONE | `AiHealthPage.jsx`, `analyzeTestImage` | Base64 call; no Firestore write. |
| A11 | Trained weights loaded when present, class order from checkpoint | DONE | `ai-service/app/classifier.py` | `image_cnn.pt` pushed; `/health` shows trained mode, `classNames` from the checkpoint, and real inference was run. |
| A12 | Honest bootstrap message when weights are missing | DONE | `/health` warning, `TrustPanel`, mobile card | Bootstrap warning still tested; with weights present `/health` reports trained mode and no warning. |
| A13 | Smoke test and automated E2E test | DONE (scripts) | `scripts/ai-smoke-test.ps1`, `scripts/ai-e2e-test.mjs`, `TrustPanel.test.jsx` | Web tests pass; scripts documented. Emulator Suite not runnable in this sandbox. |

## Mobile app modules

| # | Requirement | Status | Where | How verified |
|---|---|---|---|---|
| M1 | Auth + roles + profile + password recovery + email verification | DONE | `mobile/lib/features/auth`, `services/auth_service.dart` | `flutter analyze`; widget tests for login/sign-up. |
| M2 | Landlord create/edit/delete/pause, photos, map pin, “Check my photos” | DONE | `mobile/lib/features/landlord` | Analyze + code review; device build not possible here (no Android SDK). |
| M3 | Search, filters, sort, list/map | DONE | `mobile/lib/features/search` | Analyze; widget tests for validators. |
| M4 | Detail + AI badge + per-photo chips + states | DONE | `listing_detail_screen.dart`, `widgets/ai_trust.dart` | Widget tests for AI card and label helpers. |
| M5 | Real-time chat | DONE | `mobile/lib/features/chat` | Uses the existing `chats/{id}/messages` model. |
| M6 | Visit request and review | DONE | `mobile/lib/features/visits`, `reviews` | Role-aware status actions; AI review screening stays “pending”. |
| M7 | Favorites and saved searches | DONE | `mobile/lib/features/favorites` | Streams `favorites`, reads `savedSearches` from the user doc. |
| M8 | In-app notifications | DONE (in-app) | `mobile/lib/features/notifications` | Live from chats/visits/listing status; FCM push optional and not enabled. |
| M9 | Landlord verification upload | DONE | `landlord/verification_screen.dart` | Uploads to `verification/{uid}/...`. |
| M10 | Admin accounts on the app | DONE (blocked) | `providers/session.dart` | Detects admin claim, signs out and says to use the web panel. |
| M11 | Tests | DONE (unit/widget) | `mobile/test` | `flutter test` — 19 tests passed. |
| M12 | Android build | PARTIAL | `mobile/android` | `flutter analyze` passes; APK build not run because the sandbox has no Android SDK. Commands are in `mobile/README.md`. |

## How to re-check quickly

```powershell
cd ai-service; python -m pytest -q
cd ..\dataset-tools; python -m pytest -q
cd ..\functions; npm test
cd ..\web; npm test; npm run build
cd ..\mobile; flutter analyze; flutter test
```
