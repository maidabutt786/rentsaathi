import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { onDocumentCreated, onDocumentDeleted, onDocumentWritten } from "firebase-functions/v2/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { setGlobalOptions } from "firebase-functions/v2";
import { logger } from "firebase-functions";

import { AIClient } from "./aiClient.js";
import { getConfig } from "./config.js";
import {
  buildAiPayload,
  buildErrorAi,
  buildMetadata,
  buildPendingAi,
  isValidHttpUrl,
  shouldAnalyze,
} from "./listing.js";

export { manageAdmins } from "./admin.js";

initializeApp();
const db = getFirestore();
db.settings({ ignoreUndefinedProperties: true });

setGlobalOptions({
  region: process.env.FUNCTIONS_REGION || "asia-south1",
  maxInstances: 10,
  memory: "256MiB",
  timeoutSeconds: 120,
});

function client() {
  const config = getConfig();
  return {
    config,
    ai: new AIClient({
      baseUrl: config.aiServiceUrl,
      apiKey: config.aiApiKey,
      timeoutMs: config.timeoutMs,
      maxRetries: config.maxRetries,
      logger,
    }),
  };
}

async function ownerPostingFrequency(ownerId) {
  if (!ownerId) return 1;
  try {
    const since = new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
    const snapshot = await db
      .collection("listings")
      .where("ownerId", "==", ownerId)
      .where("createdAt", ">=", since)
      .count()
      .get();
    return Math.max(1, snapshot.data().count);
  } catch (error) {
    logger.warn("[rentsaathi] Could not count owner listings; defaulting to 1", { error: error.message });
    return 1;
  }
}

function flagRef(listingId) {
  return db.collection("flaggedQueue").doc(`flag_${listingId}`);
}

async function updateFlaggedQueue(listingId, listing, result) {
  const ref = flagRef(listingId);
  if (result.fraudLabel === "verified") {
    await ref.delete().catch(() => {});
    return;
  }
  const snapshot = await ref.get();
  const payload = {
    listingId,
    ownerId: listing.ownerId || null,
    fraudScore: result.fraudScore,
    fraudLabel: result.fraudLabel,
    reasons: result.reasons || [],
    duplicateOf: result.duplicateOf || null,
    images: (listing.images || []).slice(0, 6),
    aiImages: Array.isArray(result.images) ? result.images.slice(0, 10) : [],
    aiStatus: "done",
    title: listing.title || "",
    city: listing.city || "",
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (snapshot.exists) {
    payload.status = snapshot.data().status || "open";
  } else {
    payload.status = "open";
    payload.createdAt = FieldValue.serverTimestamp();
  }
  await ref.set(payload, { merge: true });
}

async function analyzeAndStore(listingId, listing) {
  const { config, ai } = client();
  const listingRef = db.collection("listings").doc(listingId);

  if (!config.aiEnabled) {
    logger.info("[rentsaathi] AI_ENABLED=false, skipping analysis", { listingId });
    await listingRef
      .update({ ai: { ...buildErrorAi("AI analysis is disabled on the server (AI_ENABLED=false).") } })
      .catch(() => {});
    return null;
  }

  const imageUrls = (Array.isArray(listing.images) ? listing.images : []).filter(isValidHttpUrl).slice(0, 15);
  const frequency = await ownerPostingFrequency(listing.ownerId);
  const metadata = buildMetadata(listing, frequency);

  await listingRef.update({ ai: buildPendingAi() }).catch(() => {});

  let result;
  try {
    logger.info("[rentsaathi] Analyzing listing", { listingId, images: imageUrls.length });
    result = await ai.analyzeListing({ listingId, imageUrls, metadata });
  } catch (error) {
    logger.error("[rentsaathi] AI service call failed", { listingId, error: error.message });
    await listingRef
      .update({
        ai: {
          ...buildErrorAi(error.message),
          analyzedAt: FieldValue.serverTimestamp(),
        },
      })
      .catch(() => {});
    return null;
  }

  await listingRef.update({
    ai: {
      ...buildAiPayload(result),
      analyzedAt: FieldValue.serverTimestamp(),
    },
  });

  await updateFlaggedQueue(listingId, listing, result);

  // Keep the duplicate index warm; failure here must not fail moderation.
  try {
    if (imageUrls.length > 0) {
      await ai.indexListing({ listingId, imageUrls });
    }
  } catch (error) {
    logger.warn("[rentsaathi] Could not index listing embeddings", { listingId, error: error.message });
  }

  logger.info("[rentsaathi] Analysis stored", {
    listingId,
    fraudScore: result.fraudScore,
    fraudLabel: result.fraudLabel,
    mode: result.mode,
    images: result.images?.length ?? 0,
  });
  return result;
}

export const onListingWrite = onDocumentWritten(
  { document: "listings/{listingId}", retry: true },
  async (event) => {
    const before = event.data?.before?.exists ? event.data.before.data() : null;
    const after = event.data?.after?.exists ? event.data.after.data() : null;
    if (!after) return;
    if (after.status === "removed") return;
    if (!shouldAnalyze(before, after)) return;

    try {
      await analyzeAndStore(event.params.listingId, after);
    } catch (error) {
      logger.error("[rentsaathi] Listing analysis failed", {
        listingId: event.params.listingId,
        error: error.message,
      });
      throw error;
    }
  },
);

export const onListingDelete = onDocumentDeleted(
  { document: "listings/{listingId}", retry: true },
  async (event) => {
    const listingId = event.params.listingId;
    const { config, ai } = client();
    const tasks = [
      db.collection("imageEmbeddings").doc(listingId).delete(),
      flagRef(listingId).delete(),
    ];
    if (config.aiEnabled) {
      tasks.push(ai.deleteIndex(listingId).catch((error) => {
        logger.warn("[rentsaathi] Could not delete AI index entry", { listingId, error: error.message });
      }));
    }
    await Promise.allSettled(tasks);
    logger.info("[rentsaathi] Listing cleanup done", { listingId });
  },
);

export const onChatCreate = onDocumentCreated(
  { document: "chats/{chatId}", retry: true },
  async (event) => {
    const chat = event.data?.data();
    if (!chat?.listingId) return;
    try {
      await db.collection("listings").doc(chat.listingId).update({
        enquiryCount: FieldValue.increment(1),
      });
    } catch (error) {
      logger.warn("[rentsaathi] Could not increment enquiry count", {
        listingId: chat.listingId,
        error: error.message,
      });
    }
  },
);

export const incrementListingView = onCall({ memory: "128MiB", timeoutSeconds: 30 }, async (request) => {
  const listingId = request.data?.listingId;
  if (typeof listingId !== "string" || listingId.length === 0 || listingId.length > 128) {
    throw new HttpsError("invalid-argument", "listingId is required.");
  }
  try {
    await db.collection("listings").doc(listingId).update({ viewCount: FieldValue.increment(1) });
    return { listingId, counted: true };
  } catch (error) {
    logger.warn("[rentsaathi] Could not increment view count", { listingId, error: error.message });
    return { listingId, counted: false };
  }
});

async function isAdminRequest(request) {
  if (!request.auth) return false;
  if (request.auth.token?.admin === true) return true;
  const user = await db.collection("users").doc(request.auth.uid).get();
  return user.exists && user.data().role === "admin";
}

async function assertAdmin(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  if (!(await isAdminRequest(request))) throw new HttpsError("permission-denied", "Admin access required.");
  return request.auth.uid;
}

async function assertOwnerOrAdmin(request, listing) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  if (listing.ownerId === request.auth.uid) return request.auth.uid;
  if (await isAdminRequest(request)) return request.auth.uid;
  throw new HttpsError("permission-denied", "Only the listing owner or an admin can re-run this analysis.");
}

async function enforceAiRateLimit(uid, limit = 12, windowMs = 5 * 60 * 1000) {
  const ref = db.collection("aiRateLimits").doc(uid);
  const now = Date.now();
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    const data = snapshot.exists ? snapshot.data() : null;
    if (!data || !data.windowStart || now - data.windowStart > windowMs) {
      transaction.set(ref, { windowStart: now, count: 1, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
      return;
    }
    if (Number(data.count || 0) >= limit) {
      throw new HttpsError("resource-exhausted", "Too many photo checks. Wait a few minutes and try again.");
    }
    transaction.set(
      ref,
      { count: Number(data.count || 0) + 1, updatedAt: FieldValue.serverTimestamp() },
      { merge: true },
    );
  });
}

export const rerunListingAnalysis = onCall({ memory: "256MiB", timeoutSeconds: 120 }, async (request) => {
  const listingId = request.data?.listingId;
  if (typeof listingId !== "string" || listingId.length === 0) {
    throw new HttpsError("invalid-argument", "listingId is required.");
  }
  const snapshot = await db.collection("listings").doc(listingId).get();
  if (!snapshot.exists) {
    throw new HttpsError("not-found", "Listing not found.");
  }
  const listing = snapshot.data();
  await assertOwnerOrAdmin(request, listing);
  const result = await analyzeAndStore(listingId, listing);
  if (!result) {
    throw new HttpsError("failed-precondition", "Analysis could not run. Check the AI service and AI_ENABLED.");
  }
  return {
    listingId,
    fraudScore: result.fraudScore,
    fraudLabel: result.fraudLabel,
    duplicateOf: result.duplicateOf ?? null,
    duplicateSimilarity: result.duplicateSimilarity ?? 0,
    reasons: result.reasons,
    mode: result.mode,
    modelVersion: result.modelVersion,
    images: result.images ?? [],
  };
});

export const analyzeImages = onCall({ memory: "512MiB", timeoutSeconds: 120 }, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  if (request.auth.token?.email_verified !== true) {
    throw new HttpsError("failed-precondition", "Verify your email before checking photos.");
  }
  const rawUrls = request.data?.imageUrls;
  if (!Array.isArray(rawUrls) || rawUrls.length === 0 || rawUrls.length > 10) {
    throw new HttpsError("invalid-argument", "Send between 1 and 10 image URLs.");
  }
  const imageUrls = rawUrls.filter(isValidHttpUrl);
  if (imageUrls.length !== rawUrls.length) {
    throw new HttpsError("invalid-argument", "Every image URL must be an absolute http(s) URL.");
  }
  const { config, ai } = client();
  if (!config.aiEnabled) {
    throw new HttpsError("failed-precondition", "AI analysis is disabled on the server.");
  }
  await enforceAiRateLimit(request.auth.uid);
  return ai.analyzeListing({
    listingId: typeof request.data?.listingId === "string" ? request.data.listingId : `preview_${request.auth.uid}`,
    imageUrls,
    metadata: request.data?.metadata && typeof request.data.metadata === "object" ? request.data.metadata : {},
  });
});

export const aiHealth = onCall({ memory: "128MiB", timeoutSeconds: 30 }, async (request) => {
  await assertAdmin(request);
  const { ai } = client();
  return ai.health();
});

export const aiMetrics = onCall({ memory: "128MiB", timeoutSeconds: 30 }, async (request) => {
  await assertAdmin(request);
  const { ai } = client();
  return ai.metrics();
});

export const analyzeTestImage = onCall({ memory: "512MiB", timeoutSeconds: 60 }, async (request) => {
  await assertAdmin(request);
  const imageBase64 = request.data?.imageBase64;
  if (typeof imageBase64 !== "string" || imageBase64.length < 32) {
    throw new HttpsError("invalid-argument", "Send a base64 image.");
  }
  if (imageBase64.length > 8 * 1024 * 1024) {
    throw new HttpsError("invalid-argument", "Keep the test image under 6 MB.");
  }
  const { config, ai } = client();
  if (!config.aiEnabled) {
    throw new HttpsError("failed-precondition", "AI analysis is disabled on the server.");
  }
  return ai.analyzeImage({ imageBase64, listingId: "admin_test" });
});
