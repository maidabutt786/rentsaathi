export function listingImagePath(uid, index, name) {
  if (!uid) throw new Error("Sign in before uploading listing photos.");
  const safe = String(name || "photo.jpg").replace(/[^a-zA-Z0-9._-]/g, "_").slice(-80);
  return `listings/${uid}/drafts/${Date.now()}-${index}-${safe}`;
}

export function isOwnListingPath(uid, path) {
  return Boolean(uid) && String(path || "").startsWith(`listings/${uid}/`);
}
