# Baseline test results (before Part 2 changes)

Captured on the Part 2 working machine (Linux, Python 3.13.15, Node 24.22.3) **before** any Part 2
edit, on commit `4ce5be5` (branch `main`). Backup tag: `backup-before-part2`.

| Suite | Command | Result |
|---|---|---|
| AI service | `cd ai-service && ALLOW_RANDOM_WEIGHTS=true python -m pytest -q` | **40 passed** |
| Dataset tools | `cd dataset-tools && python -m pytest -q` | **7 passed** |
| Cloud Functions | `cd functions && npm test` | **8 passed** |
| Website unit tests | `cd web && npm test` | **13 passed** (4 files) |
| Website production build | `cd web && npm run build` | **success** (built in ~1.3 s; chunk-size warning only) |

Dependencies used for the baseline:

* Python: `pip install -r ai-service/requirements.txt --extra-index-url https://download.pytorch.org/whl/cpu`
  (installs `torch 2.15.0+cpu`, `torchvision 0.29.2+cpu`).
* Node: `npm install` in `web/` and `functions/`.

Notes:

* The AI service tests deliberately use `ALLOW_RANDOM_WEIGHTS=true` and stub the network/CNN edges
  (`ai-service/tests/conftest.py`). No model weights are required for the test suite.
* No tracked file is larger than 90 MB, so plain Git is used (no Git LFS needed). See
  `docs/AUDIT.md`.
* The `web` build warning about chunks larger than 500 kB is pre-existing and not an error.

## Re-run checklist after every phase

```powershell
cd ai-service; $env:ALLOW_RANDOM_WEIGHTS="true"; python -m pytest -q
cd ..\dataset-tools; python -m pytest -q
cd ..\functions; npm test
cd ..\web; npm test; npm run build
```
