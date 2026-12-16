import { useState } from "react";
import { MailWarning } from "lucide-react";

import { useAuth } from "../../context/AuthContext.jsx";
import { demoMode } from "../../lib/firebase.js";

export default function VerifyEmailBanner() {
  const { user, emailVerified, resendVerification } = useAuth();
  const [status, setStatus] = useState(null);
  const [busy, setBusy] = useState(false);

  if (!user || demoMode || emailVerified) return null;

  const resend = async () => {
    setBusy(true);
    setStatus(null);
    try {
      await resendVerification();
      setStatus({ tone: "ok", text: "Verification email sent. Check your inbox and spam folder." });
    } catch (error) {
      setStatus({ tone: "error", text: error.message || "Could not send the email. Try again shortly." });
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="border-b border-status-suspicious/30 bg-status-suspicious/10">
      <div className="container-page flex flex-wrap items-center gap-3 py-2.5 text-sm">
        <MailWarning className="h-4 w-4 shrink-0 text-status-suspicious" aria-hidden="true" />
        <p className="min-w-0 flex-1 text-status-suspicious">
          <strong>Verify your email.</strong> You can browse listings, but you cannot create listings, send messages or
          post reviews until your email is verified.
        </p>
        {status ? (
          <span
            role="status"
            className={`text-xs font-medium ${status.tone === "ok" ? "text-status-verified" : "text-status-highrisk"}`}
          >
            {status.text}
          </span>
        ) : null}
        <button
          type="button"
          onClick={resend}
          disabled={busy}
          className="rounded-lg border border-status-suspicious/40 bg-surface px-3 py-1.5 text-xs font-semibold text-status-suspicious transition hover:bg-status-suspicious/10 disabled:opacity-60"
        >
          {busy ? "Sending…" : "Resend email"}
        </button>
      </div>
    </div>
  );
}
