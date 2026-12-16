import { describe, expect, it } from "vitest";

import {
  normalizeEmail,
  normalizePhone,
  passwordStrength,
  validateEmail,
  validateFullName,
  validateListing,
  validateLogin,
  validatePassword,
  validatePhone,
  validateSignup,
} from "./validation.js";

const goodSignup = {
  name: "Ayesha Khan",
  email: "ayesha@example.com",
  phone: "03012345678",
  password: "RentSaathi1!",
  confirm: "RentSaathi1!",
  role: "student",
  university: "uog",
  terms: true,
};

const goodListing = {
  title: "Bright room near University of Gujrat",
  description: "A clean furnished room with Wi-Fi, a study desk and a shared kitchen close to campus.",
  price: 22000,
  areaSqft: 220,
  address: "Satellite Town, Gujrat",
  distanceToUniversityKm: 2,
  universityId: "uog",
  roomType: "single",
  genderRule: "girls",
  location: { lat: 32.57, lng: 74.08 },
};

describe("signup validation", () => {
  it("accepts a complete valid student signup", () => {
    expect(validateSignup(goodSignup)).toEqual({});
  });

  it("rejects fake names, emails, weak passwords and missing consent", () => {
    const errors = validateSignup({
      ...goodSignup,
      name: "A1",
      email: "not-an-email",
      password: "password",
      confirm: "different",
      terms: false,
    });
    expect(errors.name).toBeTruthy();
    expect(errors.email).toBeTruthy();
    expect(errors.password).toBeTruthy();
    expect(errors.confirm).toBeTruthy();
    expect(errors.terms).toBeTruthy();
  });

  it("only allows student or landlord roles", () => {
    expect(validateSignup({ ...goodSignup, role: "admin" }).role).toBeTruthy();
  });

  it("requires a university for students only", () => {
    expect(validateSignup({ ...goodSignup, university: "" }).university).toBeTruthy();
    expect(validateSignup({ ...goodSignup, role: "landlord", university: "" }).university).toBeUndefined();
  });
});

describe("name, email and phone", () => {
  it("trims and lowercases emails", () => {
    expect(normalizeEmail("  Ayesha@Example.COM ")).toBe("ayesha@example.com");
    expect(validateEmail("a@b.co")).toBe("");
  });

  it("rejects names with digits or symbols", () => {
    expect(validateFullName("Ali 2")).toBeTruthy();
    expect(validateFullName("Ayesha Khan")).toBe("");
    expect(validateFullName("Muhammad Ali-Raza")).toBe("");
  });

  it("normalizes Pakistani mobile numbers", () => {
    expect(normalizePhone("03012345678")).toBe("+923012345678");
    expect(normalizePhone("+92 301 2345678")).toBe("+923012345678");
    expect(normalizePhone("0092 301 2345678")).toBe("+923012345678");
    expect(normalizePhone("12345")).toBeNull();
    expect(validatePhone("")).toBe("");
    expect(validatePhone("0301", { required: true })).toBeTruthy();
  });
});

describe("passwords", () => {
  it("requires upper, lower, digit and special characters", () => {
    expect(validatePassword("alllowercase1!")).toBeTruthy();
    expect(validatePassword("ALLUPPER1!")).toBeTruthy();
    expect(validatePassword("NoDigits!!")).toBeTruthy();
    expect(validatePassword("NoSpecial1")).toBeTruthy();
    expect(validatePassword("GoodPass1!")).toBe("");
  });

  it("scores strength from weak to strong", () => {
    expect(passwordStrength("").label).toBe("Empty");
    expect(passwordStrength("abc").label).toBe("Weak");
    expect(passwordStrength("Abcdefg1").score).toBeLessThan(4);
    expect(passwordStrength("Abcdefg1!").label).toBe("Strong");
  });
});

describe("login validation", () => {
  it("asks for a valid email and a password", () => {
    expect(Object.keys(validateLogin({ email: "", password: "" }))).toEqual(["email", "password"]);
    expect(validateLogin({ email: "a@b.co", password: "x" })).toEqual({});
  });
});

describe("listing validation", () => {
  it("accepts a complete listing with 3 photos", () => {
    expect(validateListing(goodListing, 3)).toEqual({});
  });

  it("rejects missing fields, impossible prices and photo counts", () => {
    const errors = validateListing({ ...goodListing, price: 0, title: "Hi", location: {} }, 1);
    expect(errors.price).toBeTruthy();
    expect(errors.title).toBeTruthy();
    expect(errors.location).toBeTruthy();
    expect(errors.images).toBeTruthy();
  });

  it("rejects more than 10 photos", () => {
    expect(validateListing(goodListing, 11).images).toBeTruthy();
  });
});
