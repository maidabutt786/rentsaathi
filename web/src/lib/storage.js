import { getDownloadURL, ref, uploadBytes } from "firebase/storage";

import { aiServiceUrl, auth, demoMode, storage } from "./firebase.js";
import { listingImagePath } from "./storagePaths.js";

const IMAGE_TYPES = ["image/jpeg", "image/png", "image/webp"];
const DOC_TYPES = ["image/jpeg", "image/png", "image/webp", "application/pdf"];
const IMAGE_STORAGE_PROVIDER = import.meta.env.VITE_IMAGE_STORAGE_PROVIDER || "firebase";
const VERIFICATION_STORAGE_PROVIDER = import.meta.env.VITE_VERIFICATION_STORAGE_PROVIDER || "firebase";
export const MAX_IMAGE_BYTES = 8 * 1024 * 1024;
export const MAX_DOC_BYTES = 10 * 1024 * 1024;

function validate(file, allowed, maxBytes, label) {
  if (!file) throw new Error(`Choose a ${label} first.`);
  if (!allowed.includes(file.type)) {
    throw new Error(`${file.name} is not a supported ${label} (use JPG, PNG, WebP${label === "document" ? " or PDF" : ""}).`);
  }
  if (file.size > maxBytes) {
    throw new Error(`${file.name} is too large. Keep ${label}s under ${Math.round(maxBytes / 1024 / 1024)} MB.`);
  }
}

function readAsDataUrl(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result);
    reader.onerror = () => reject(new Error("Could not read the file."));
    reader.readAsDataURL(file);
  });
}

async function compressListingImage(file) {
  const sourceUrl = URL.createObjectURL(file);

  try {
    const image = await new Promise((resolve, reject) => {
      const element = new Image();
      element.onload = () => resolve(element);
      element.onerror = () => reject(new Error(`Could not read ${file.name}.`));
      element.src = sourceUrl;
    });

    const scale = Math.min(1, 960 / Math.max(image.naturalWidth, image.naturalHeight));
    const canvas = document.createElement("canvas");
    canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
    canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));

    const context = canvas.getContext("2d");
    if (!context) throw new Error("Image compression is not supported by this browser.");
    context.drawImage(image, 0, 0, canvas.width, canvas.height);

    for (const quality of [0.65, 0.55, 0.45]) {
      const blob = await new Promise((resolve) => {
        canvas.toBlob(resolve, "image/jpeg", quality);
      });

      if (blob && blob.size <= 180 * 1024) {
        return blob;
      }
    }

    throw new Error(`${file.name} could not be compressed small enough. Choose a smaller photo.`);
  } finally {
    URL.revokeObjectURL(sourceUrl);
  }
}

function safeName(name) {
  return name.replace(/[^a-zA-Z0-9._-]/g, "_").slice(-80);
}

async function upload(file, path) {
  const storageRef = ref(storage, path);
  await uploadBytes(storageRef, file, { contentType: file.type });
  return getDownloadURL(storageRef);
}

async function uploadToCloudinary(file) {
  const cloudName = import.meta.env.VITE_CLOUDINARY_CLOUD_NAME;
  const uploadPreset = import.meta.env.VITE_CLOUDINARY_UPLOAD_PRESET;
  if (!cloudName || !uploadPreset) {
    throw new Error("Set VITE_CLOUDINARY_CLOUD_NAME and VITE_CLOUDINARY_UPLOAD_PRESET to upload listing photos.");
  }

  const body = new FormData();
  body.append("file", file, "listing-photo.jpg");
  body.append("upload_preset", uploadPreset);

  const response = await fetch(`https://api.cloudinary.com/v1_1/${encodeURIComponent(cloudName)}/image/upload`, {
    method: "POST",
    body,
  });
  const result = await response.json();
  if (!response.ok) {
    throw new Error(result.error?.message || `Cloudinary photo upload failed (${response.status}).`);
  }
  if (!result.secure_url) {
    throw new Error("Cloudinary did not return a secure photo URL.");
  }
  return result.secure_url;
}

export async function uploadListingImages(files, uid, onProgress) {
  const urls = [];
  const list = Array.from(files);
  for (let index = 0; index < list.length; index += 1) {
    const file = list[index];
    validate(file, IMAGE_TYPES, MAX_IMAGE_BYTES, "image");
    if (demoMode) {
      urls.push(await readAsDataUrl(await compressListingImage(file)));
    } else if (IMAGE_STORAGE_PROVIDER === "cloudinary") {
      urls.push(await uploadToCloudinary(await compressListingImage(file)));
    } else if (IMAGE_STORAGE_PROVIDER === "firebase") {
      const compressed = await compressListingImage(file);
      urls.push(await upload(compressed, listingImagePath(uid, index, file.name)));
    } else {
      throw new Error(`Unsupported listing image storage provider: ${IMAGE_STORAGE_PROVIDER}.`);
    }
    onProgress?.(index + 1, list.length);
  }
  return urls;
}

export async function uploadVerificationDocuments(files, uid) {
  const urls = [];
  const list = Array.from(files);
  for (const file of list) {
    validate(file, DOC_TYPES, MAX_DOC_BYTES, "document");
    if (demoMode) {
      urls.push(await readAsDataUrl(file));
    } else if (VERIFICATION_STORAGE_PROVIDER === "private-backend") {
      const currentUser = auth.currentUser;
      if (!currentUser || currentUser.uid !== uid) throw new Error("Sign in again before uploading verification documents.");
      const token = await currentUser.getIdToken();
      const body = new FormData();
      body.append("file", file);
      const response = await fetch(`${aiServiceUrl}/verification-documents`, {
        method: "POST",
        headers: { Authorization: `Bearer ${token}` },
        body,
      });
      const result = await response.json();
      if (!response.ok) throw new Error(result.detail || `Document upload failed (${response.status}).`);
      if (!result.url) throw new Error("The document service did not return a secure URL.");
      urls.push(result.url);
    } else {
      urls.push(await upload(file, `verification/${uid}/${Date.now()}-${safeName(file.name)}`));
    }
  }
  return urls;
}
