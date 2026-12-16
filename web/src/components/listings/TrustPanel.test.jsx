import { render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { describe, expect, it, vi } from "vitest";

import TrustPanel from "./TrustPanel.jsx";

const renderPanel = (props) =>
  render(
    <MemoryRouter>
      <TrustPanel {...props} />
    </MemoryRouter>,
  );

describe("TrustPanel", () => {
  it("keeps the listing visible while analysis is pending", () => {
    renderPanel({ ai: null, images: ["https://example.test/a.jpg"] });
    expect(screen.getByText("Verification pending")).toBeInTheDocument();
    expect(screen.getByText(/listing stays visible/i)).toBeInTheDocument();
  });

  it("renders an overall verdict and a plain-word chip per photo", () => {
    renderPanel({
      ai: {
        status: "done",
        fraudScore: 62,
        fraudLabel: "suspicious",
        mode: "bootstrap",
        modelVersion: "bootstrap-test",
        analyzedAt: new Date().toISOString(),
        reasons: ["One photo looks like a stock image."],
        images: [
          { url: "https://example.test/a.jpg", label: "original", reasons: ["No duplicate found."] },
          {
            url: "https://example.test/b.jpg",
            label: "fake_or_reused",
            duplicateOf: "other-listing",
            similarity: 0.91,
            reasons: ["Near-exact match."],
          },
        ],
      },
      images: ["https://example.test/a.jpg", "https://example.test/b.jpg"],
    });
    expect(screen.getByText("Suspicious")).toBeInTheDocument();
    expect(screen.getByText("62")).toBeInTheDocument();
    expect(screen.getByText("Original photo")).toBeInTheDocument();
    expect(screen.getByText("Duplicate of another listing (91% match)")).toBeInTheDocument();
    expect(screen.getByText(/Trained model weights not found/i)).toBeInTheDocument();
  });

  it("explains an unavailable analysis and offers a re-run", () => {
    const onRerun = vi.fn();
    renderPanel({
      ai: { status: "error", error: "AI service offline" },
      canRerun: true,
      onRerun,
    });
    expect(screen.getByText("Analysis unavailable")).toBeInTheDocument();
    expect(screen.getByText("AI service offline")).toBeInTheDocument();
    screen.getByRole("button", { name: /re-run analysis/i }).click();
    expect(onRerun).toHaveBeenCalled();
  });
});
