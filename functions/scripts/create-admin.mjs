#!/usr/bin/env node
/**
 * Create (or update) a RentSaathi administrator.
 *
 * Works with the Firebase Emulator Suite and with a real project.
 * Credentials are NEVER committed: pass a service-account path with
 * --service-account, or set GOOGLE_APPLICATION_CREDENTIALS, or use --emulator.
 *
 * PowerShell (emulator, after `firebase emulators:start` is running):
 *   cd functions
 *   node scripts/create-admin.mjs --emulator --email admin@rentsaathi.pk --password "RentSaathi123!" --name "Ayesha Khan"
 *
 * PowerShell (real project):
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\rentsaathi-service-account.json"
 *   cd functions
 *   node scripts/create-admin.mjs --project rentsaathi-prod --email owner@rentsaathi.pk --name "Owner"
 *   # omit --password to generate a strong one and print it once
 */
import { readFileSync } from "node:fs";
import { randomBytes } from "node:crypto";
import { cert, applicationDefault, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, FieldValue } from "firebase-admin/firestore";

const PASSWORD_PATTERN = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9]).{8,128}$/;

function parseArgs(argv) {
  const args = { emulator: false };
  for (let index = 2; index < argv.length; index += 1) {
    const token = argv[index];
    if (token === "--emulator") args.emulator = true;
    else if (token.startsWith("--")) {
      const key = token.slice(2).replace(/-([a-z])/g, (_, letter) => letter.toUpperCase());
      args[key] = argv[index + 1];
      index += 1;
    }
  }
  return args;
}

function defaultProjectId() {
  try {
    const rc = JSON.parse(readFileSync(new URL("../../.firebaserc", import.meta.url), "utf8"));
    return rc.projects?.default;
  } catch {
    return undefined;
  }
}

function strongPassword() {
  return `Rs!${randomBytes(9).toString("base64url")}9A`;
}

async function main() {
  const args = parseArgs(process.argv);
  const projectId = args.project || process.env.GCLOUD_PROJECT || process.env.FIREBASE_PROJECT_ID || defaultProjectId() || "rentsaathi-e08ef";
  const email = String(args.email || "").trim().toLowerCase();
  const name = String(args.name || "").trim() || email.split("@")[0];
  const password = String(args.password || process.env.ADMIN_PASSWORD || "") || strongPassword();

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email)) {
    throw new Error("Pass a valid email with --email.");
  }
  if (!PASSWORD_PATTERN.test(password)) {
    throw new Error("Password must be 8-128 characters with upper case, lower case, a number and a special character.");
  }
  if (name.length < 2 || name.length > 50) {
    throw new Error("Name must be 2-50 characters.");
  }

  if (args.emulator) {
    const host = args.emulatorHost || "127.0.0.1";
    process.env.FIREBASE_AUTH_EMULATOR_HOST ||= `${host}:9099`;
    process.env.FIRESTORE_EMULATOR_HOST ||= `${host}:8080`;
  }

  let credential;
  if (args.serviceAccount) {
    credential = cert(JSON.parse(readFileSync(args.serviceAccount, "utf8")));
  } else if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    credential = applicationDefault();
  } else if (!args.emulator) {
    throw new Error(
      "No credentials. Use --emulator, or set GOOGLE_APPLICATION_CREDENTIALS, or pass --service-account <file>.",
    );
  }

  const app = initializeApp({ projectId, ...(credential ? { credential } : {}) });
  const auth = getAuth(app);
  const db = getFirestore(app);

  console.log(`RentSaathi admin → project ${projectId}${args.emulator ? " (emulator)" : ""}`);

  let user;
  try {
    user = await auth.getUserByEmail(email);
    await auth.updateUser(user.uid, { password, displayName: name, emailVerified: true, disabled: false });
    console.log(`Updated existing Auth user ${user.uid}`);
  } catch (error) {
    if (error.code !== "auth/user-not-found") throw error;
    user = await auth.createUser({ email, password, displayName: name, emailVerified: true });
    console.log(`Created Auth user ${user.uid}`);
  }

  await auth.setCustomUserClaims(user.uid, { admin: true, role: "admin" });
  await auth.revokeRefreshTokens(user.uid);
  await db.collection("users").doc(user.uid).set(
    {
      name,
      email,
      phone: "",
      role: "admin",
      university: "",
      verificationStatus: "approved",
      documents: [],
      suspended: false,
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  console.log("\nDone. Administrator ready:");
  console.log(`  uid   : ${user.uid}`);
  console.log(`  email : ${email}`);
  console.log(`  pass  : ${password}`);
  console.log("\nSign in at /admin/login. Change the password after the first login.");
  console.log("If the browser was already open, sign out and sign in again so the new claim is loaded.\n");
}

main().catch((error) => {
  console.error("\ncreate-admin failed:", error.message);
  process.exit(1);
});
