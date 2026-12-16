# Image-AI end-to-end verification

Last updated: 2026-12-16

This page explains why the AI verdict was not showing on the website, what was changed, how to
start the full stack on Windows, and the exact outputs captured while fixing it.

## Why the verdict was not showing (root causes)

| # | Break | Evidence | Fix |
|---|-------|----------|-----|
| 1 | The Cloud Function wrote an `ai` map without `ai.status`, `ai.error` or `ai.images`. | `functions/src/listing.js` `buildAiPayload()` only returned the overall fields. | `buildAiPayload()` now adds `status:"done"`, `error:null`, `images:[...]`. |
| 2 | When the AI service was down, the trigger threw and wrote nothing. | `analyzeAndStore()` had no `try/catch`; the listing stayed with `ai:null`. | It writes `ai.status:"pending"` before the call, then `ai.status:"error"` + `ai.error` on failure. The listing stays visible. |
| 3 | The website only rendered a result when `listing.ai` existed; otherwise it showed “Analyzing…” forever. | `TrustPanel.jsx` used `!ai` and had no `status` branch. | Added `pending` / `error` / missing branches and a neutral “Verification pending” badge. |
| 4 | No per-photo verdict was produced. | `AnalyzeListingResponse` had no `images` field and the service only returned one overall duplicate. | Added `ImageAnalysis` and per-image classification/duplicate results to the service and `ai.images` to Firestore. |
| 5 | The service could not be checked from the admin UI, and the API key must not reach the browser. | No health/metrics callable and no test-image endpoint. | Added admin-only callables `aiHealth`, `aiMetrics`, `analyzeTestImage`, plus the `/analyze-image` endpoint. |
| 6 | The admin re-run button was admin-only, so owners could not retry. | `rerunListingAnalysis` called `assertAdmin()`. | Owners and admins can re-run; the callable checks `ownerId` or the admin claim. |
| 7 | The embedding index was lost on restart. | `EmbeddingIndex` was in memory only. | The service restores it at startup from `imageEmbeddings` and persists vectors when `/index-listing` runs. |
| 8 | The website and the Emulator Suite could use different project ids. | `.firebaserc` defaulted to `rentsaathi-demo`, while `web/.env.example` used `rentsaathi-e08ef`. A callable URL is built as `http://127.0.0.1:5001/<projectId>/<region>/<name>`, so the Functions emulator answered for a different namespace and the trigger never ran for website listings. | One project id (`rentsaathi-e08ef`) is now used by `.firebaserc`, the seed/admin scripts, the web env example and the app. |

## Start the full stack (Windows PowerShell)

Open four terminals in the repository root.

```powershell
# Terminal 1 - AI service
cd ai-service
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

```powershell
# Terminal 2 - read-only static server for the owner's test images
python -m http.server 8765 --directory .
```

```powershell
# Terminal 3 - Firebase Emulator Suite
Copy-Item functions\.env.example functions\.env.local
firebase emulators:start --only auth,firestore,storage,functions --import=./emulator-data --export-on-exit
```

```powershell
# Terminal 4 - website
cd web
Copy-Item .env.example .env
# Edit .env and set:
#   VITE_USE_EMULATORS=true
#   VITE_DEMO_MODE=false
#   VITE_IMAGE_STORAGE_PROVIDER=firebase
#   VITE_AI_SERVICE_URL=http://127.0.0.1:8000
npm install
npm run seed
npm run dev
```

`functions/.env.local` and `ai-service/.env` must contain the same `AI_API_KEY`
(`dev-local-key` is fine locally). The Functions emulator reads `functions/.env.local`
automatically.

### One-command AI check

```powershell
.\scripts\ai-smoke-test.ps1
```

It sends a few images from `dataset/test` to `/analyze-image` (base64, nothing stored) and
`/analyze-listing` (URLs served by Terminal 2). It only reads the dataset.

### Automated end-to-end check

```powershell
node scripts\ai-e2e-test.mjs
```

It creates a temporary verified landlord and a listing with three real test images, waits for
`ai.status = "done"`, asserts the overall verdict and every per-image label, then deletes both.
It needs the three services above. It never writes to `dataset/`, `models/` or `reports/`.

## Captured outputs (this sandbox)

The sandbox has no Java and no Firebase CLI, so the Emulator Suite could not run here. The AI
service itself was started with `uvicorn` and exercised with real dataset images.

`GET /health`:

```json
{"status":"ok","mode":"bootstrap","modelVersion":"bootstrap-embed-efficientnet_b0-pretrained-v1","classifierLoaded":false,"indexedListings":0,"indexBackend":"numpy","backbone":"efficientnet_b0","pretrainedWeights":true,"weightsFound":false,"weightsPath":"/workspace/project/rentsaathi/ai-service/models/image_cnn.pt","classNames":["genuine","stock_or_reused"],"embeddingIndexSize":0,"metricsAvailable":true,"warning":"Trained model weights not found: using basic checks only"}
```

`POST /analyze-listing` with two genuine test images and one stock/reused test image:

```json
{
  "fraudScore": 6.6,
  "fraudLabel": "verified",
  "duplicateOf": null,
  "duplicateSimilarity": 0.0,
  "reasons": ["No reused photos or unusual listing details were found. Bootstrap checks only — a trained model is not active yet."],
  "mode": "bootstrap",
  "modelVersion": "bootstrap-embed-efficientnet_b0-pretrained-v1",
  "images": [
    {"url": "http://127.0.0.1:8765/dataset/test/genuine/10-g_99f90f23.jpg", "label": "original", "phashMatch": false, "duplicateOf": null, "similarity": 0.0, "reasons": ["Basic checks only: no duplicate or near-exact match was found for this photo."]},
    {"url": "http://127.0.0.1:8765/dataset/test/genuine/17-g_5a02f51e.jpg", "label": "original", "phashMatch": false, "duplicateOf": null, "similarity": 0.0, "reasons": ["Basic checks only: no duplicate or near-exact match was found for this photo."]},
    {"url": "http://127.0.0.1:8765/dataset/test/stock_or_reused/12-f_e3aec5e3.jpg", "label": "original", "phashMatch": false, "duplicateOf": null, "similarity": 0.0, "reasons": ["Basic checks only: no duplicate or near-exact match was found for this photo."]}
  ]
}
```

Bootstrap mode can only catch duplicates. A stock photo with no duplicate is labelled
“original” and the UI clearly says “Basic checks” / “Trained model weights not found”. With the
owner's weights at `ai-service/models/image_cnn.pt`, the same call uses the trained classes.

Duplicate proof: index the same image under `existing-listing`, then analyze it as `new-listing`:

```json
{
  "fraudScore": 88.41,
  "fraudLabel": "high_risk",
  "duplicateOf": "existing-listing",
  "duplicateSimilarity": 1.0,
  "images": [
    {"url": "http://127.0.0.1:8765/dataset/test/genuine/10-g_99f90f23.jpg", "label": "fake_or_reused", "duplicateOf": "existing-listing", "similarity": 1.0, "phashMatch": true, "reasons": ["Near-exact visual match (100%) with a photo in listing existing-listing."]}
  ]
}
```

`GET /metrics` reads the owner's existing file and never regenerates it:

```json
{"available":true,"generatedAt":"2026-11-23T05:36:03.393806+00:00","modelVersion":"image-cnn-efficientnet_b0-202611222045","classifier":{"split":"test","samples":23,"accuracy":0.913,"precision":1.0,"recall":0.75,"f1":0.8571,"confusionMatrix":[[15,0],[2,6]],"rocAuc":1.0},"source":".../ai-service/reports/metrics.json"}
```

## Manual UI check (5 minutes)

1. Sign in as the demo landlord (`landlord@rentsaathi.demo` / `RentSaathi123!` after `npm run seed`).
2. Open **Add a listing**, add 3 photos, click **Check my photos**. Each thumbnail gets
   “Original photo”, “Fake / reused photo” or “Duplicate of another listing (xx% match)”.
3. Publish. On the public listing page the badge goes **Verification pending → Analyzing… →
   Verified / Suspicious / High risk**. The “AI trust check” panel shows the score, mode, reasons,
   analyzed time and the per-photo strip.
4. Sign in as admin (`admin@rentsaathi.demo`), open **Flagged listings**: the per-photo result and
   the matched duplicate appear side by side, with **Re-run AI**.
5. Open **Admin → AI health**: `/health`, the owner's metrics, and the **Test an image** tool.

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| Badge stays “Verification pending” | `onListingWrite` did not run | Start the Functions emulator; check `firebase emulators:start --only functions` logs. |
| `ai.status = "error"` with “fetch failed” | Functions cannot reach the AI service | Set `AI_SERVICE_URL=http://127.0.0.1:8000` in `functions/.env.local` and restart the emulator. |
| `401 Invalid or missing X-API-KEY` | Keys differ | Use the same `AI_API_KEY` in `ai-service/.env` and `functions/.env.local`. |
| “0 photo(s) could not be downloaded” / fetch errors | AI service cannot reach Storage emulator URLs | Use `127.0.0.1`, not `localhost`; make sure storage emulator runs on 9199. |
| `analyze-listing` fails in the smoke test | Static server not running | Run `python -m http.server 8765 --directory .` in the repo root. |
| `ai.images` empty but overall result exists | Old listing analyzed before this fix | Click **Re-run analysis** (owner or admin). |
| AI health page says “AI service unavailable” | Service down or callable not deployed | Start `uvicorn`; deploy functions or use the emulator. |
| Metrics table empty | No metadata file | Keep `ai-service/models/image_cnn_meta.json` or `ai-service/reports/metrics.json`. |
| Trained mode never activates | Weights missing | Put `image_cnn.pt` at `ai-service/models/image_cnn.pt` (see `scripts/retrain-image-model.ps1`). |
| Photos upload to Cloudinary but AI cannot fetch | Provider mismatch | Set `VITE_IMAGE_STORAGE_PROVIDER=firebase` for the emulator flow. |

## What could not be verified in this sandbox

- The Emulator Suite (no Java, no `firebase` CLI). The E2E script and the manual steps above are
  provided for the owner's laptop.
- The website rendering inside a browser. The web build, unit tests and the API outputs above are
  the available evidence; the manual 5-minute check covers the visual path.

One-command check for the owner's laptop:

```powershell
.\scripts\ai-smoke-test.ps1
```

## Re-run after the final changes, before the weights were pushed (2026-12-16)

The AI service was restarted and exercised again with the real dataset split:

```text
GET /health
{"status":"ok","mode":"bootstrap","modelVersion":"bootstrap-embed-efficientnet_b0-pretrained-v1",
 "classifierLoaded":false,"weightsFound":false,
 "warning":"Trained model weights not found: using basic checks only"}
```

`POST /analyze-image` (base64, nothing stored), one genuine test image that was already indexed as
`existing-listing`:

```json
{
  "label": "fake_or_reused",
  "duplicateOf": "existing-listing",
  "similarity": 1.0,
  "phashMatch": true,
  "reasons": ["Near-exact visual match (100%) with a photo in listing existing-listing."]
}
```

`POST /analyze-listing` with two genuine images and one stock/reused image:

```json
{"fraudScore":75.9,"fraudLabel":"high_risk","mode":"bootstrap"}
10-g_99f90f23.jpg        fake_or_reused  existing-listing  1.0
17-g_5a02f51e.jpg        original        null              0.5938
12-f_e3aec5e3.jpg        original        null              0.5312
```

The third photo is labelled “original” because bootstrap mode has no trained classifier; it can
only catch duplicates. The UI says “Basic checks” for this reason. This is honest behaviour, not a
hidden trained result.

### UI proof in the automated test suite

`web/src/components/listings/TrustPanel.test.jsx` renders the real component and asserts:

- “Verification pending” while `ai` is missing,
- “Suspicious”, the 62/100 score, “Original photo”, and
  “Duplicate of another listing (91% match)” for a completed result,
- “Analysis unavailable”, the stored error text, and a working “Re-run analysis” button.

Run it with:

```powershell
cd web
npm test -- --run src/components/listings/TrustPanel.test.jsx
```

## Trained mode verification (after the owner pushed `image_cnn.pt`)

The weights file is now in the repository at `ai-service/models/image_cnn.pt` (about 16 MB,
commit `f33cb3c`). The service was restarted and loads it:

```text
GET /health
{"status":"ok","mode":"trained","modelVersion":"image-cnn-efficientnet_b0-202612131541",
 "classifierLoaded":true,"weightsFound":true,"classNames":["genuine","stock_or_reused"],
 "metricsAvailable":true,"warning":null}
```

Real inference on the owner's test split (nothing stored):

```text
dataset/test/genuine/8-g_fd180d91.jpg
  label=original          genuineProb=0.6486  stockOrReusedProb=0.3514

dataset/test/stock_or_reused/73-f_18cf26ff.jpg
  label=original          genuineProb=0.5780  stockOrReusedProb=0.4220
```

The second image is a stock/reused test image, but the model put it below the 0.5 threshold. That
is the model's real result, not a code bug. The checkpoint's own test evaluation is accuracy 0.7667,
so some stock images are expected to be missed.

### Metrics honesty check

`GET /metrics` now prefers the metrics stored inside the loaded checkpoint, so the numbers match the
weights actually serving requests. The older `reports/metrics.json` is still read-only and is
flagged because it describes a different model version.

```json
{
  "available": true,
  "mode": "trained",
  "source": "ai-service/models/image_cnn.pt",
  "modelVersion": "image-cnn-efficientnet_b0-202612131541",
  "validation": {"samples": 30, "accuracy": 1.0, "precision": 1.0, "recall": 1.0, "f1": 1.0},
  "test": {
    "samples": 30,
    "accuracy": 0.7667,
    "precision": 1.0,
    "recall": 0.5333,
    "f1": 0.6957,
    "rocAuc": 0.9333,
    "confusionMatrix": [[15, 0], [7, 8]]
  },
  "note": "Metrics are stored inside the loaded checkpoint and were evaluated on 30 test images. They are read-only and are never regenerated here.",
  "warning": "The separate metrics file describes a different model version. The numbers above come from the loaded checkpoint, so they match the weights actually serving requests.",
  "fileModelVersion": "image-cnn-efficientnet_b0-202611222045"
}
```

The old 23-image file (`reports/metrics.json`, accuracy 0.913) is not overwritten. The admin page
shows the checkpoint numbers and the warning, so nobody is told that an older run describes the
current weights.

## What could not run in this sandbox

The sandbox has no Java runtime and no Firebase CLI, so `firebase emulators:start` and the
`node scripts/ai-e2e-test.mjs` end-to-end run could not be executed here. The AI service itself was
started with `uvicorn` and the trained inference and metrics above were captured from it. On the
owner's Windows laptop, the three-terminal sequence above plus `node scripts\ai-e2e-test.mjs` is the
one-command end-to-end proof.
