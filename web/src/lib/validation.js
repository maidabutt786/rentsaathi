/**
 * Shared client-side validation for the website.
 * Mirrored by Firestore rules (name/email/phone/role) and Cloud Functions where possible.
 * No external dependency: plain functions so the same rules are easy to unit test.
 */

export const NAME_MIN = 2;
export const NAME_MAX = 50;
export const EMAIL_MAX = 254;
export const PASSWORD_MIN = 8;
export const PASSWORD_MAX = 128;

const NAME_PATTERN = /^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .'-]*[A-Za-z\u00C0-\u024F]$/;
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const PK_MOBILE_PATTERN = /^(?:\+92|0092|92|0)3\d{9}$/;

export function normalizeEmail(value) {
  return String(value || "").trim().toLowerCase();
}

export function normalizePhone(value) {
  const raw = String(value || "").trim();
  if (!raw) return "";
  const compact = raw.replace(/[\s()-]/g, "");
  if (!PK_MOBILE_PATTERN.test(compact)) return null;
  const digits = compact.replace(/^\+92|^0092|^92|^0/, "");
  return `+92${digits}`;
}

export function validateFullName(value) {
  const name = String(value || "").trim();
  if (!name) return "Enter your full name.";
  if (name.length < NAME_MIN) return `Use at least ${NAME_MIN} characters.`;
  if (name.length > NAME_MAX) return `Use ${NAME_MAX} characters or fewer.`;
  if (!NAME_PATTERN.test(name)) {
    return "Use letters, spaces, apostrophes, dots or hyphens only.";
  }
  return "";
}

export function validateEmail(value) {
  const email = normalizeEmail(value);
  if (!email) return "Enter your email address.";
  if (email.length > EMAIL_MAX) return `Use ${EMAIL_MAX} characters or fewer.`;
  if (!EMAIL_PATTERN.test(email)) return "Enter a valid email address, for example you@example.com.";
  return "";
}

export function validatePhone(value, { required = false } = {}) {
  const raw = String(value || "").trim();
  if (!raw) return required ? "Enter your phone number." : "";
  if (normalizePhone(raw) === null) {
    return "Use a Pakistani mobile number: 03XXXXXXXXX or +923XXXXXXXXX.";
  }
  return "";
}

export function passwordChecks(password = "") {
  return {
    length: password.length >= PASSWORD_MIN && password.length <= PASSWORD_MAX,
    upper: /[A-Z]/.test(password),
    lower: /[a-z]/.test(password),
    digit: /\d/.test(password),
    special: /[^A-Za-z0-9]/.test(password),
  };
}

export function passwordStrength(password = "") {
  const checks = passwordChecks(password);
  const passed = Object.values(checks).filter(Boolean).length;
  if (!password) return { score: 0, label: "Empty", checks };
  if (!checks.length || passed <= 2) return { score: 1, label: "Weak", checks };
  if (passed === 3) return { score: 2, label: "Fair", checks };
  if (passed === 4) return { score: 3, label: "Good", checks };
  return { score: 4, label: "Strong", checks };
}

export function validatePassword(password = "") {
  const checks = passwordChecks(password);
  if (!password) return "Choose a password.";
  if (!checks.length) {
    return `Use ${PASSWORD_MIN}–${PASSWORD_MAX} characters with upper case, lower case, a number and a special character.`;
  }
  if (!checks.upper) return "Add at least one upper-case letter.";
  if (!checks.lower) return "Add at least one lower-case letter.";
  if (!checks.digit) return "Add at least one number.";
  if (!checks.special) return "Add at least one special character (for example ! @ # $).";
  return "";
}

export function validateSignup({ name, email, phone, password, confirm, role, terms, university }) {
  const errors = {};
  const nameError = validateFullName(name);
  if (nameError) errors.name = nameError;
  const emailError = validateEmail(email);
  if (emailError) errors.email = emailError;
  const phoneError = validatePhone(phone);
  if (phoneError) errors.phone = phoneError;
  const passwordError = validatePassword(password);
  if (passwordError) errors.password = passwordError;
  if (password !== confirm) errors.confirm = "Passwords do not match.";
  if (!["student", "landlord"].includes(role)) errors.role = "Choose student or landlord.";
  if (role === "student" && !university) errors.university = "Choose your university.";
  if (!terms) errors.terms = "Please accept the safety rules and terms.";
  return errors;
}

export function validateLogin({ email, password }) {
  const errors = {};
  const emailError = validateEmail(email);
  if (emailError) errors.email = emailError;
  if (!password) errors.password = "Enter your password.";
  return errors;
}

const ROOM_TYPES = ["single", "shared", "apartment", "house", "hostel"];
const GENDER_RULES = ["boys", "girls", "any"];

export function validateListing(values, imageCount = 0) {
  const errors = {};
  const title = String(values.title || "").trim();
  const description = String(values.description || "").trim();
  const price = Number(values.price);
  const area = Number(values.areaSqft);
  const distance = Number(values.distanceToUniversityKm);
  const address = String(values.address || "").trim();

  if (title.length < 10) errors.title = "Write a clear title (at least 10 characters).";
  else if (title.length > 100) errors.title = "Keep the title under 100 characters.";

  if (description.length < 40) errors.description = "Describe the room in at least 40 characters.";
  else if (description.length > 2000) errors.description = "Keep the description under 2000 characters.";

  if (!Number.isFinite(price) || price <= 0) errors.price = "Enter a monthly rent greater than 0.";
  else if (price < 1000) errors.price = "Enter a monthly rent of at least Rs 1,000.";
  else if (price > 1000000) errors.price = "Enter a realistic monthly rent (Rs 10,00,000 or less).";

  if (!Number.isFinite(area) || area <= 0) errors.areaSqft = "Enter the room area in square feet.";
  else if (area < 50) errors.areaSqft = "Enter at least 50 sqft.";
  else if (area > 20000) errors.areaSqft = "Enter a realistic area (20,000 sqft or less).";

  if (!address || address.length < 5) errors.address = "Add the street or area.";
  else if (address.length > 200) errors.address = "Keep the address under 200 characters.";

  if (!Number.isFinite(distance) || distance < 0) errors.distanceToUniversityKm = "Enter the distance from campus in km.";
  else if (distance > 100) errors.distanceToUniversityKm = "Enter a realistic distance (100 km or less).";

  if (!values.universityId) errors.universityId = "Choose the nearest university.";
  if (!ROOM_TYPES.includes(values.roomType)) errors.roomType = "Choose a room type.";
  if (!GENDER_RULES.includes(values.genderRule)) errors.genderRule = "Choose who can live here.";

  const lat = Number(values.location?.lat);
  const lng = Number(values.location?.lng);
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) {
    errors.location = "Place the room on the map.";
  }

  if (imageCount < 3) errors.images = "Add at least 3 photos so students can trust the listing.";
  else if (imageCount > 10) errors.images = "Use up to 10 photos.";

  return errors;
}
