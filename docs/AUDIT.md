# Part 2 audit — what exists, what is broken, what is missing

## Update: weights now present

The owner pushed `ai-service/models/image_cnn.pt` (about 16 MB, commit `f33cb3c`). The audit below
describes the state **before** that push. The current service loads the checkpoint in trained mode:
`mode: trained`, `weightsFound: true`, `classifierLoaded: true`, version
`image-cnn-efficientnet_b0-202612131541`, classes `genuine`, `stock_or_reused`. The checkpoint carries
its own evaluation on the current 30-image test split (accuracy 0.7667); the older 23-image file is
still present and is now labelled as a different model version in the admin AI page.

Read-only audit performed before any Part 2 change, on commit `4ce5be5` (branch `main`).

## 1. What exists now

### Dataset (tracked in Git: 321 files)
| Folder | Images |
|---|---|
| `dataset/train/genuine` | 70 |
| `dataset/train/stock_or_reused` | 69 |
| `dataset/val/genuine` | 15 |
| `dataset/val/stock_or_reused` | 15 |
| `dataset/test/genuine` | 15 |
| `dataset/test/stock_or_reused` | 15 |
| `dataset/duplicate_test/originals` | 40 |
| `dataset/duplicate_test/variants` | 80 |

`raw/` (tracked: 200 files): `raw/genuine` 100, `raw/stock` 100. Total repo size is small
(dataset ≈ 16 MB, raw ≈ 33 MB). **No single tracked file is larger than 90 MB**, so plain Git is
used and Git LFS is not required.

### Models (`ai-service/models/`)
| File | Size | What it is |
|---|---|---|
| `.gitkeep` | 0 B | placeholder |
| `image_cnn_meta.json` | 536 B | validation + test metrics only |
| `metadata_iforest.pkl` | 2.1 MB | metadata anomaly model (IsolationForest) |

**The trained image weights file `ai-service/models/image_cnn.pt` is NOT present.**
Evidence:

```text
$ find . -name '*.pt' -o -name '*.pth' -o -name '*.onnx'
(no results)
$ ls ai-service/models/
.gitkeep  image_cnn_meta.json  metadata_iforest.pkl
```

### Metrics
* `ai-service/models/image_cnn_meta.json`: `validation` 23 samples (accuracy 1.0, precision 1.0,
  recall 1.0, F1 1.0), `test` 23 samples (accuracy 0.913, precision 1.0, recall 0.75, F1 0.8571,
  ROC-AUC 1.0). It contains **no class names and no architecture**.
* `ai-service/reports/metrics.json`: `mode: "trained"`, `modelVersion:
  "image-cnn-efficientnet_b0-202611222045"`, backbone `efficientnet_b0`, same 23-sample test
  numbers. Its `duplicateDetection` block says `available: false, reason:
  "dataset/duplicate_test/{originals,variants} not found"` — stale, because those folders exist now.
* `ai-service/reports/confusion_matrix.png` is **absent**.
* Note: `dataset/val` and `dataset/test` currently contain 30 images each, but the metric files
  report 23 samples. The metrics therefore come from an earlier/different split. They are the
  owner's files and are **not regenerated**.

### Training / preprocessing (source of truth: `ai-service/train.py`, `ai-service/app/training.py`)
* Backbone: `efficientnet_b0` (torchvision, ImageNet-pretrained).
* Input: RGB, `Resize(256)` → `CenterCrop(224)`, ImageNet normalisation
  `mean=[0.485,0.456,0.406]`, `std=[0.229,0.224,0.225]`.
* Classes: `datasets.ImageFolder` sorts folder names alphabetically →
  **class index 0 = `genuine`, index 1 = `stock_or_reused`**. The checkpoint also stores
  `"classes": ["genuine","stock_or_reused"]`.
* Checkpoint keys: `state_dict`, `backbone`, `classes`, `model_version`, `metrics`, `threshold`,
  `trained_at`.

## 2. What is broken (with root cause and evidence)

### B1 — Teammates' model pushes were silently dropped (`.gitignore`)
Part 1 added `*.pt`, `*.pth`, `*.onnx`, `models/*.pkl` and `ai-service/reports/*.png` to
`.gitignore`.

Evidence (before the fix):
```text
$ git check-ignore -v ai-service/models/image_cnn.pt
.gitignore:44:*.pt    ai-service/models/image_cnn.pt
```

Root cause: the weights file is matched by `*.pt`, so `git add` skipped it without an obvious
error. The dataset and `raw/` were **not** ignored (321 + 200 files are tracked), so only weights
and the confusion-matrix PNG were lost.

**Fix:** removed all model/dataset/metric ignore rules; kept secrets, dependencies, caches, build
output and emulator data ignored. No existing file was deleted or changed.

### B2 — Service runs bootstrap while `metrics.json` says "trained"
`Settings.trained_model_available` is `False` (no `image_cnn.pt`), so `resolved_mode == "bootstrap"`
and `classifier.available == False`. But `GET /metrics` blindly returns the owner's
`reports/metrics.json`, whose `mode` is `"trained"`. The admin analytics page therefore showed a
"Trained model" badge even though no weights were loaded.

**Fix:** keep the metrics file untouched, but make `/health` and `/metrics` state clearly whether
weights were found/loaded and add a warning. UI shows the honest "Basic checks (trained weights not
found)" label. No accuracy numbers are invented.

### B3 — The website never shows per-photo AI results
`AnalyzeListingResponse` only has an overall score/label; the service never returns per-image
verdicts; `buildAiPayload` never writes `ai.images`; `TrustPanel` has no per-photo strip. So even
when analysis succeeds, students only see an overall badge.

### B4 — Failures are silent (no `ai.status` / `ai.error`)
`onListingWrite` → `analyzeAndStore` throws on AI failure and never writes anything. The listing
keeps `ai: null`, so the UI shows "Analyzing…" forever, with no reason and no re-run button for
the owner.

### B5 — No `analyzeImages` callable and no `/analyze-image` endpoint
Landlords cannot check photos before publishing. Calling the AI service from the browser would
expose `AI_API_KEY`. The service also lacks a single-image endpoint and an index rebuild from
Firestore.

### B6 — Trained-mode class mapping is hard-coded
`app/classifier.py` hard-codes `CLASSES = ["genuine","stock_or_reused"]` and always treats column 1
as "stock". It ignores the checkpoint's `"classes"` field. It happens to match today's training
order, but it is a guess rather than derived from the checkpoint. **Fix (when weights exist):**
derive class names from the checkpoint, falling back to the training-script order.

### B7 — Admin access does not exist end to end
* There is no `/admin/login` page and no admin-creation script.
* `ProtectedRoute` only checks `users/{uid}.role`; it never checks the `admin` custom claim.
* Firestore rules use `users/{uid}.role`; Storage rules use the `admin` claim — inconsistent.
* There is no "Admins" management page and no callable to grant/revoke admin.
* `scripts/seed.mjs` can seed production without an explicit `--force-production` confirmation.

### B8 — Validation is too weak
* Sign-up: name only checked for length ≥ 3; email uses a loose regex; phone accepts almost
  anything; password only needs 8 characters.
* No email-verification enforcement anywhere (unverified users can create listings, message and
  review).
* Listing form caps photos at 3 (proposal requires 3–10) and does not validate a sane maximum
  price, map pin or gender rule explicitly.
* Firestore rules do not enforce name/email/phone format or verified email.

## 3. What is missing
* Trained weights `ai-service/models/image_cnn.pt` (not pushed because of B1).
* `scripts/retrain-image-model.ps1` (added in Part 2; runs the existing `train.py` into a new
  folder `models/retrained_<date>/` without touching existing files).
* Per-photo AI results, `ai.status`, `ai.error`, `analyzeImages` callable, `/analyze-image`,
  `/health` detail, startup index rebuild, AI Health admin page, AI smoke test and E2E test.
* Admin login/creation/management.
* `docs/TEAM_GIT_GUIDE.md`, `docs/TEAM_SETUP.md`, `docs/REQUIREMENTS_MATRIX.md`,
  `docs/AI_E2E_VERIFICATION.md`, `docs/USABILITY_TEST_PLAN.md`, `docs/CHANGES_PART2.md`.
* The Flutter app (`mobile/`).

## 4. What must NOT change
`dataset/`, `raw/`, `ai-service/models/*` (weights, `image_cnn_meta.json`, `metadata_iforest.pkl`),
`ai-service/reports/metrics.json`, the training/evaluation scripts, branding, existing Firestore
field names, and the Part 3/Part 4 stub endpoints (`/predict-price`, `/analyze-review`,
`/recommend`) plus the "Fair price: coming soon" and review-authenticity placeholders.
