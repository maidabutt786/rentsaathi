# Run RentSaathi locally (Windows PowerShell)

Last updated: 2026-12-16

This page runs the whole system: Firebase Emulator Suite, the FastAPI image-AI service, the React
website and the Flutter app. Every command is written for PowerShell.

## 0. One-time tools

- Node.js 20+ and npm
- Python 3.10+ (the tests used Python 3.13)
- Java 11+ (the Firestore emulator needs it)
- Firebase CLI: `npm install -g firebase-tools`
- Flutter stable for the mobile app
- Optional: Google Maps API key

```powershell
firebase --version
java -version
flutter doctor
```

## 1. Install dependencies

```powershell
cd functions; npm install; cd ..
cd web; npm install; cd ..
cd ai-service
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
cd ..
cd mobile
flutter pub get
cd ..
```

## 2. Environment files (never commit the real ones)

```powershell
Copy-Item ai-service\.env.example ai-service\.env
Copy-Item functions\.env.example functions\.env.local
Copy-Item web\.env.example web\.env
```

Set the same `AI_API_KEY` in `ai-service\.env` and `functions\.env.local`. For the emulator flow,
`web\.env` must contain:

```dotenv
VITE_USE_EMULATORS=true
VITE_DEMO_MODE=false
VITE_IMAGE_STORAGE_PROVIDER=firebase
VITE_AI_SERVICE_URL=http://127.0.0.1:8000
```

## 3. Start the stack (four terminals)

### Terminal 1 — AI service

```powershell
cd ai-service
.\.venv\Scripts\Activate.ps1
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Check <http://127.0.0.1:8000/health>. If `image_cnn.pt` is missing, it says
`"Trained model weights not found: using basic checks only"`. That is expected and honest.

### Terminal 2 — Emulator Suite

```powershell
firebase emulators:start --import=./emulator-data --export-on-exit
```

Auth 9099, Firestore 8080, Storage 9199, Functions 5001, UI 4000. `emulator-data/` is git-ignored.

### Terminal 3 — seed demo data

```powershell
cd web
npm run seed
```

This creates the demo admin, landlords, students, listings, chats, visits and reviews. It refuses a
real project unless you pass the documented `--force-production` flag and confirm.

### Terminal 4 — website

```powershell
cd web
npm run dev
```

Open <http://localhost:5173>. The public portal works without signing in.

### Flutter app (terminal 5)

```powershell
cd mobile
flutter run --dart-define=USE_EMULATORS=true
```

Android emulator uses host `10.0.2.2`. A physical phone needs your PC LAN IP:

```powershell
flutter run --dart-define=USE_EMULATORS=true --dart-define=EMULATOR_HOST=192.168.1.50
```

## 4. Create an admin

Admin accounts are never created from public sign-up.

**Emulator:** `npm run seed` creates the demo admin and sets the `admin` custom claim. The
credentials are printed by the seed script and documented in `web/scripts/seed.mjs`.

**Production / shared project:** use the CLI with a service-account JSON that stays outside the
repository:

```powershell
cd functions
$env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\rentsaathi-service-account.json"
node scripts/create-admin.mjs --email owner@example.com --password "ChangeMe@2026" --name "Owner"
```

Then sign in at <http://localhost:5173/admin/login>. A non-admin is signed out with “Not
authorized”.

## 5. One-command AI check

With the AI service running:

```powershell
.\scripts\ai-smoke-test.ps1
```

It reads a few images from `dataset/test`, sends them to `/analyze-image` and `/analyze-listing`,
and prints the per-photo verdicts. It never writes to the dataset or the model files.

Full pipeline check (Emulator Suite + AI service + Functions emulator):

```powershell
# terminal A: serve the owner's test images read-only
python -m http.server 8765 --directory .

# terminal B
node scripts\ai-e2e-test.mjs
```

It creates a temporary listing, waits for `ai.status = "done"`, asserts the overall verdict and
every per-photo label, then deletes the test data.

## 6. Shared Firebase project mode

Follow `docs/TEAM_SETUP.md`. In short:

1. Set `web\.env` with the real project values and `VITE_USE_EMULATORS=false`,
   `VITE_DEMO_MODE=false`.
2. Run `firebase use rentsaathi-shared` and deploy rules/indexes/functions.
3. Set `AI_SERVICE_URL` to a public HTTPS address (a cloudflared tunnel is fine for a demo).
4. For the app, run `flutterfire configure --project=rentsaathi-e08ef`, then `flutter run`
   without emulator flags.

Only environment variables switch between the emulator and the shared project.

## 7. Re-run the checks

```powershell
cd ai-service; python -m pytest -q
cd ..\dataset-tools; python -m pytest -q
cd ..\functions; npm test
cd ..\web; npm test; npm run build
cd ..\mobile; flutter analyze; flutter test
```

## 8. Common problems

| Symptom | Fix |
|---|---|
| `firebase: command not found` | `npm install -g firebase-tools` and reopen PowerShell. |
| Firestore emulator will not start | Install Java 11+ and check `java -version`. |
| Website shows demo data instead of Firestore | `web\.env` still has `VITE_DEMO_MODE=auto` or `VITE_USE_EMULATORS=false`. |
| AI badge stays “Verification pending” | Functions emulator is not running, or `AI_SERVICE_URL` is wrong. |
| `401 Invalid or missing X-API-KEY` | `AI_API_KEY` differs between `ai-service\.env` and `functions\.env.local`. |
| AI cannot download Storage images | Use `127.0.0.1` (not `localhost`) and keep the Storage emulator on 9199. |
| App cannot reach the emulator | Android emulator uses `10.0.2.2`; a phone uses the PC LAN IP and the same Wi-Fi. |
| Map is blank | Add `GOOGLE_MAPS_API_KEY`; the list view works without it. |
