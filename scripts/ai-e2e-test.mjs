#!/usr/bin/env node
/**
 * End-to-end image-AI check for the Emulator Suite + running AI service.
 *
 * Start everything first (three terminals):
 *   python -m http.server 8765 --directory .                 # serves dataset/test read-only
 *   cd ai-service && uvicorn app.main:app --port 8000
 *   firebase emulators:start --only auth,firestore,storage,functions
 *
 * Then:
 *   node scripts/ai-e2e-test.mjs
 *
 * It creates a temporary verified user and one listing with real test images, waits for the
 * onListingWrite trigger to write ai.status="done", asserts per-image verdicts, then cleans up.
 * It never modifies dataset/, models/ or reports/.
 */
import { randomUUID } from "node:crypto";
import { readdirSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";

// Reuse the functions folder install so the repo root needs no extra dependency.
const requireFromFunctions = createRequire(new URL("../functions/package.json", import.meta.url));
const { initializeApp } = requireFromFunctions("firebase-admin/app");
const { getAuth } = requireFromFunctions("firebase-admin/auth");
const { getFirestore } = requireFromFunctions("firebase-admin/firestore");

const projectId = process.env.GCLOUD_PROJECT || process.env.FIREBASE_PROJECT_ID || "rentsaathi-e08ef";
const serviceUrl = (process.env.AI_SERVICE_URL || "http://127.0.0.1:8000").replace(/\/$/, "");
const imageBaseUrl = (process.env.IMAGE_BASE_URL || "http://127.0.0.1:8765").replace(/\/$/, "");
const apiKey = process.env.AI_API_KEY || "dev-local-key";

process.env.FIRESTORE_EMULATOR_HOST ||= "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST ||= "127.0.0.1:9099";
process.env.FIREBASE_STORAGE_EMULATOR_HOST ||= "127.0.0.1:9199";

const app = initializeApp({ projectId });
const db = getFirestore(app);
const auth = getAuth(app);

function firstImages(relativeDir, count) {
  return readdirSync(join(process.cwd(), relativeDir))
    .filter((name) => /\.(jpe?g|png|webp)$/i.test(name))
    .slice(0, count)
    .map((name) => `${imageBaseUrl}/${relativeDir}/${encodeURIComponent(name)}`);
}

const images = [...firstImages("dataset/test/genuine", 2), ...firstImages("dataset/test/stock_or_reused", 1)];

function fail(message) {
  console.error(`\nFAIL: ${message}`);
  process.exitCode = 1;
}

async function waitForDone(listingId, timeoutMs = 90_000) {
  const started = Date.now();
  while (Date.now() - started < timeoutMs) {
    const snapshot = await db.collection("listings").doc(listingId).get();
    const ai = snapshot.data()?.ai;
    if (ai?.status === "done" || ai?.status === "error") return ai;
    await new Promise((resolve) => setTimeout(resolve, 1500));
  }
  return null;
}

async function main() {
  console.log(`Project ${projectId}; AI ${serviceUrl}; images ${imageBaseUrl}`);
  const health = await fetch(`${serviceUrl}/health`).then((response) => response.json());
  console.log("Health:", JSON.stringify(health));
  if (health.warning) console.warn("Warning:", health.warning);

  const uid = `e2e-${randomUUID().slice(0, 8)}`;
  const email = `${uid}@example.test`;
  await auth.createUser({ uid, email, password: "RentSaathi1!", emailVerified: true, displayName: "E2E Landlord" });
  await db.collection("users").doc(uid).set({
    name: "E2E Landlord",
    email,
    role: "landlord",
    verificationStatus: "pending",
    suspended: false,
    createdAt: new Date(),
  });

  const listingId = `e2e-listing-${randomUUID().slice(0, 8)}`;
  await db.collection("listings").doc(listingId).set({
    ownerId: uid,
    ownerName: "E2E Landlord",
    title: "E2E room near campus",
    description: "Temporary listing created by scripts/ai-e2e-test.mjs to prove the AI pipeline works.",
    price: 18000,
    areaSqft: 380,
    roomType: "single",
    genderRule: "any",
    facilities: ["Wi-Fi"],
    city: "Gujrat",
    address: "Test address",
    distanceToUniversityKm: 2,
    universityId: "ug-gujrat",
    location: { lat: 32.57, lng: 74.08 },
    images,
    status: "active",
    viewCount: 0,
    enquiryCount: 0,
    ai: null,
    createdAt: new Date(),
  });

  try {
    const ai = await waitForDone(listingId);
    if (!ai) {
      fail("Timed out waiting for ai.status. Is the functions emulator running with AI_SERVICE_URL?");
      return;
    }
    console.log("AI result:", JSON.stringify(ai, null, 2));
    if (ai.status !== "done") {
      fail(`ai.status=${ai.status}: ${ai.error || "no error message"}`);
      return;
    }
    if (typeof ai.fraudScore !== "number" || !ai.fraudLabel) fail("Missing fraudScore/fraudLabel.");
    if (!Array.isArray(ai.images) || ai.images.length !== images.length) {
      fail(`Expected ${images.length} per-image results, got ${ai.images?.length ?? 0}.`);
    }
    if (!ai.images.every((image) => ["original", "fake_or_reused"].includes(image.label))) {
      fail("Every image needs label original|fake_or_reused.");
    }
    if (!process.exitCode) console.log("\nPASS: ai.status=done with overall verdict and per-image labels.");
  } finally {
    await db.collection("listings").doc(listingId).delete().catch(() => {});
    await auth.deleteUser(uid).catch(() => {});
  }
}

main().catch((error) => {
  fail(error.message);
  console.error(error);
});
