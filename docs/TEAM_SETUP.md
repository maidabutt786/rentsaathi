# Team setup — one shared Firebase project (Windows)

Last updated: 2026-12-16

The emulator data lives on each laptop. That is normal, not a bug. When the team wants one shared
database (so everyone sees the same users and listings), create ONE real Firebase project and point
both the website and the app at it with environment variables. No code changes are needed.

> Cost note: Cloud Functions and Cloud Storage require the **Blaze** (pay-as-you-go) plan. For a
> student demo the cost is usually a few rupees. Set a budget alert in Google Cloud Console
> (Billing → Budgets & alerts) at a low amount, for example PKR 500, and keep `maxInstances` low
> (already 10 in `functions/src/index.js`).

## 1. Create the project (owner does this once)

1. Open <https://console.firebase.google.com> and click **Add project**. Name it, for example,
   `rentsaathi-shared`.
2. In **Build**:
   * **Authentication** → Get started → Sign-in method → enable **Email/Password**.
   * **Firestore Database** → Create database → production mode → choose a nearby region
     (`asia-south1` is used by the functions).
   * **Storage** → Get started → production mode.
3. Upgrade to **Blaze** when Firebase asks, because Functions and Storage need it.
4. **Project settings → Your apps**:
   * Add a **Web app** and copy the config values.
   * Add an **Android app** with package name `pk.edu.uog.rentsaathi` (the same id as
     `mobile/android/app/build.gradle.kts`).

## 2. Add the team

**Project settings → Users and permissions → Add member**. Add each teammate's Google account as
**Editor** (or **Viewer** if they only need to look). Never share your own password.

## 3. Point the repository at the project

Edit `.firebaserc` in the repository root:

```json
{
  "projects": {
    "default": "rentsaathi-shared"
  }
}
```

Then deploy the rules, indexes and functions from the repository root (PowerShell):

```powershell
npm install -g firebase-tools
firebase login
firebase use rentsaathi-shared
firebase deploy --only firestore:rules,firestore:indexes,storage,functions
```

## 4. Function secrets

The Functions must know where the AI service is and which API key it uses.

The functions read these values through `defineString`, so put them in
`functions/.env.<your-project-id>` (for example `functions/.env.rentsaathi-e08ef`) before
deploying, or add them as environment variables on the deployed Cloud Run function:

```text
AI_SERVICE_URL=https://your-public-ai-service.example.com
AI_API_KEY=a-long-random-value-same-as-ai-service
AI_ENABLED=true
FUNCTIONS_REGION=asia-south1
```

`functions/.env.*` is git-ignored. `firebase functions:secrets:set` only injects a secret when the
code uses `defineSecret`; this project uses normal parameters, so use the two options above.

The AI service cannot reach someone's `localhost`. For a demo, run a tunnel such as
`cloudflared tunnel --url http://127.0.0.1:8000` and use the HTTPS URL it prints. For a stable
deployment, host the FastAPI service on any container host (Render, Railway, Cloud Run) and set
`AI_SERVICE_URL` to that address.

## 5. Website `.env` (never commit it)

Copy `web/.env.example` to `web/.env` and set the real web app values:

```dotenv
VITE_FIREBASE_API_KEY=...
VITE_FIREBASE_AUTH_DOMAIN=rentsaathi-shared.firebaseapp.com
VITE_FIREBASE_PROJECT_ID=rentsaathi-shared
VITE_FIREBASE_STORAGE_BUCKET=rentsaathi-shared.firebasestorage.app
VITE_FIREBASE_MESSAGING_SENDER_ID=...
VITE_FIREBASE_APP_ID=...
VITE_USE_EMULATORS=false
VITE_DEMO_MODE=false
VITE_IMAGE_STORAGE_PROVIDER=firebase
VITE_AI_SERVICE_URL=https://your-public-ai-service.example.com
```

Only these environment variables switch between the emulator and the shared project. Do not edit
code to switch.

## 6. Mobile app against the shared project

On a laptop with Flutter installed:

```powershell
cd mobile
dart pub global activate flutterfire_cli
flutterfire configure --project=rentsaathi-e08ef
```

`flutterfire configure` rewrites `mobile/lib/firebase_options.dart` with the real options. That file
contains public client keys, not server secrets, but keep it out of screenshots and do not add
service-account JSON.

Run without emulator flags:

```powershell
flutter run
```

## 7. Emulator persistence (local only)

Keep data between emulator restarts:

```powershell
firebase emulators:start --import=./emulator-data --export-on-exit
```

`emulator-data/` is git-ignored. To share a known-good demo snapshot, export it once and commit only
the export:

```powershell
firebase emulators:export ./seed-snapshot --force
```

A teammate imports it read-only:

```powershell
firebase emulators:start --import=./seed-snapshot
```

Do not commit `emulator-data/` and do not put real user data in a snapshot.

## 8. Create the first admin

Admin accounts are never created from public sign-up. Use the CLI:

```powershell
cd functions
$env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\rentsaathi-shared-service-account.json"
node scripts/create-admin.mjs --email owner@example.com --password "ChangeMe@2026" --name "Owner"
```

The service-account JSON is a secret. Keep it outside the repository. For the emulator, use the
documented demo admin from `web/scripts/seed.mjs` instead.

## 9. Checklist before a demo

- [ ] `firebase deploy --only firestore:rules,firestore:indexes,storage,functions` succeeded.
- [ ] `GET /health` on the public AI URL returns `status: ok`.
- [ ] `functions/.env` or Cloud Run variables contain the same `AI_API_KEY` as `ai-service/.env`.
- [ ] Website `.env` has `VITE_USE_EMULATORS=false` and `VITE_DEMO_MODE=false`.
- [ ] A test listing gets `ai.status = "done"` and per-photo chips in the website.
- [ ] The Flutter app shows the same badge (it reads the same `ai` map).
