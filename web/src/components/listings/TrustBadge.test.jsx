import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import TrustBadge from "./TrustBadge.jsx";

describe("TrustBadge", () => {
  it("shows a verified label, icon and fraud score", () => {
    render(<TrustBadge ai={{ fraudLabel: "verified", fraudScore: 18 }} />);
    expect(screen.getByText("Verified")).toBeInTheDocument();
    expect(screen.getByText("· 18/100")).toBeInTheDocument();
    expect(screen.getByLabelText("AI trust status: Verified, fraud score 18 out of 100")).toBeInTheDocument();
  });

  it("never relies on colour alone for high risk", () => {
    render(<TrustBadge ai={{ fraudLabel: "high_risk", fraudScore: 82 }} />);
    expect(screen.getByText("High risk")).toBeInTheDocument();
    expect(screen.getByText("· 82/100")).toBeInTheDocument();
  });

  it("shows a neutral pending state when no AI result exists yet", () => {
    render(<TrustBadge ai={null} />);
    expect(screen.getByText("Verification pending")).toBeInTheDocument();
    expect(screen.getByLabelText("AI trust status: Verification pending")).toBeInTheDocument();
  });

  it("shows an analyzing state while the check is running", () => {
    render(<TrustBadge ai={{ status: "pending" }} />);
    expect(screen.getByText("Analyzing…")).toBeInTheDocument();
  });

  it("shows an unavailable state when analysis failed", () => {
    render(<TrustBadge ai={{ status: "error", error: "AI service down" }} />);
    expect(screen.getByText("Analysis unavailable")).toBeInTheDocument();
  });
});
