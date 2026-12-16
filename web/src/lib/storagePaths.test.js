import { describe, expect, it } from "vitest";

import { isOwnListingPath, listingImagePath } from "./storagePaths.js";

describe("listing image paths", () => {
  it("puts a landlord's photo under their own uid", () => {
    const path = listingImagePath("user-a", 0, "room photo.jpg");
    expect(path.startsWith("listings/user-a/drafts/")).toBe(true);
    expect(path.endsWith("room_photo.jpg")).toBe(true);
    expect(isOwnListingPath("user-a", path)).toBe(true);
  });

  it("does not treat another user's path as the landlord's own", () => {
    expect(isOwnListingPath("user-b", "listings/user-a/drafts/photo.jpg")).toBe(false);
    expect(isOwnListingPath("", "listings/user-a/drafts/photo.jpg")).toBe(false);
  });
});
