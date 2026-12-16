import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { logger } from "firebase-functions";

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const PASSWORD_PATTERN = /^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z0-9]).{8,128}$/;

// Resolve the default app lazily: this module is imported before initializeApp() runs.
const db = () => getFirestore();
const auth = () => getAuth();

function requireAdminClaim(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  if (request.auth.token?.admin !== true) {
    throw new HttpsError("permission-denied", "Administrator access required.");
  }
  return request.auth.uid;
}

async function listAdminUsers() {
  const result = [];
  let pageToken;
  do {
    const page = await auth().listUsers(1000, pageToken);
    for (const user of page.users) {
      if (user.customClaims?.admin === true) {
        result.push({
          uid: user.uid,
          email: user.email || "",
          displayName: user.displayName || "",
          disabled: user.disabled,
          createdAt: user.metadata?.creationTime || null,
        });
      }
    }
    pageToken = page.pageToken;
  } while (pageToken);
  return result;
}

export const manageAdmins = onCall({ memory: "256MiB", timeoutSeconds: 60 }, async (request) => {
  const callerUid = requireAdminClaim(request);
  const action = request.data?.action;

  if (action === "list") {
    return { admins: await listAdminUsers() };
  }

  if (action === "create") {
    const email = String(request.data?.email || "").trim().toLowerCase();
    const name = String(request.data?.name || "").trim() || email.split("@")[0];
    const password = request.data?.password ? String(request.data.password) : "";
    if (!EMAIL_PATTERN.test(email) || email.length > 254) {
      throw new HttpsError("invalid-argument", "Enter a valid email address.");
    }
    if (password && !PASSWORD_PATTERN.test(password)) {
      throw new HttpsError(
        "invalid-argument",
        "Password must be 8–128 characters with upper case, lower case, a number and a special character.",
      );
    }
    if (name.length < 2 || name.length > 50) {
      throw new HttpsError("invalid-argument", "Enter a name between 2 and 50 characters.");
    }

    let userRecord;
    try {
      userRecord = await auth().createUser({
        email,
        password: password || undefined,
        displayName: name,
        emailVerified: true,
      });
    } catch (error) {
      if (error.code === "auth/email-already-exists") {
        throw new HttpsError("already-exists", "An account with this email already exists.");
      }
      throw new HttpsError("internal", error.message || "Could not create the admin account.");
    }

    await auth().setCustomUserClaims(userRecord.uid, { admin: true, role: "admin" });
    await db().collection("users").doc(userRecord.uid).set(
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
        createdBy: callerUid,
      },
      { merge: true },
    );

    let resetLink = null;
    if (!password) {
      try {
        resetLink = await auth().generatePasswordResetLink(email);
      } catch (error) {
        logger.warn("[rentsaathi] Could not generate an invite link", { error: error.message });
      }
    }
    logger.info("[rentsaathi] Admin created", { uid: userRecord.uid, by: callerUid });
    return { uid: userRecord.uid, email, resetLink };
  }

  if (action === "revoke") {
    const uid = String(request.data?.uid || "");
    if (!uid) throw new HttpsError("invalid-argument", "uid is required.");
    if (uid === callerUid) {
      throw new HttpsError("failed-precondition", "You cannot revoke your own admin access.");
    }
    const admins = await listAdminUsers();
    if (!admins.some((admin) => admin.uid === uid)) {
      throw new HttpsError("not-found", "That account is not an administrator.");
    }
    if (admins.length <= 1) {
      throw new HttpsError("failed-precondition", "The last administrator cannot be removed.");
    }

    await auth().setCustomUserClaims(uid, { admin: false, role: "student" });
    await auth().revokeRefreshTokens(uid);
    await db().collection("users").doc(uid).set(
      { role: "student", verificationStatus: "approved", adminRevokedAt: FieldValue.serverTimestamp() },
      { merge: true },
    );
    logger.info("[rentsaathi] Admin revoked", { uid, by: callerUid });
    return { uid, revoked: true };
  }

  throw new HttpsError("invalid-argument", "Unknown action. Use list, create or revoke.");
});

export const adminHelpers = { EMAIL_PATTERN, PASSWORD_PATTERN };
