# RentSaathi Part 2 — status

Last updated: 2026-12-16

## Done
- Backup tag `backup-before-part2` created and pushed.
- Baseline recorded in `docs/BASELINE.md` (all suites green).
- `.gitignore` fixed: dataset, `raw/`, model weights, metadata, metrics and confusion-matrix files
  are no longer ignored. Secrets/dependencies/caches/build/emulator data stay ignored.
- `docs/AUDIT.md`, `docs/DATA_MODEL_ACTUAL.md`, `docs/TEAM_GIT_GUIDE.md`,
  `scripts/retrain-image-model.ps1`.

## In progress
- Phase 1: admin access + validation.

## Remaining
- Phase 1: `/admin/login`, admin CLI script, Admins page + callable, seed guard, strict validation
  on sign-up/login/listing form, email-verification banner, Firestore rules.
- Phase 2: image-AI end to end (`/analyze-image`, per-photo results, `ai.status`/`ai.error`,
  `analyzeImages` callable, UI panels, AI Health page, smoke + E2E tests, docs).
- Phase 3: requirements matrix, usability plan.
- Phases 4–7: Flutter app in `mobile/`.
- Final docs: `CHANGES_PART2.md`, `TEAM_SETUP.md`, `AI_E2E_VERIFICATION.md`,
  `REQUIREMENTS_MATRIX.md`, `USABILITY_TEST_PLAN.md`, updated `RUN_LOCALLY.md` and `README.md`.
