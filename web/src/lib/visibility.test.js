import { describe, expect, it } from "vitest";

import { filterListings } from "./listingsApi.js";

const listingFromA = {
  id: "listing-a",
  ownerId: "user-a",
  ownerName: "Landlord A",
  status: "active",
  title: "Bright single room near campus",
  description: "A clean room with Wi-Fi and a study desk.",
  city: "Gujrat",
  price: 15000,
  roomType: "single",
  genderRule: "any",
  universityId: "ug-gujrat",
  distanceToUniversityKm: 2,
};

describe("public listing visibility", () => {
  it("does not depend on ownerId, so user B sees user A's active listing", () => {
    const result = filterListings([listingFromA], { keyword: "bright" });
    expect(result.map((item) => item.id)).toEqual(["listing-a"]);
  });

  it("does not require an ai map, so a pending listing is still visible", () => {
    expect(listingFromA.ai).toBeUndefined();
    const result = filterListings([listingFromA], { roomType: "single" });
    expect(result).toHaveLength(1);
  });

  it("returns the same listing for a signed-out visitor (no auth input exists)", () => {
    const visitorResult = filterListings([listingFromA], { city: "Gujrat" });
    expect(visitorResult[0]).toBe(listingFromA);
  });
});
