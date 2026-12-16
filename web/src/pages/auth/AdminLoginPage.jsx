import { useEffect, useState } from "react";
import { Link, useNavigate, useSearchParams } from "react-router-dom";
import { getIdTokenResult } from "firebase/auth";
import { Eye, EyeOff, Info, ShieldCheck } from "lucide-react";

import { useAuth, friendlyAuthError } from "../../context/AuthContext.jsx";
import { useDocumentTitle } from "../../hooks/useUi.js";
import { DEMO_CREDENTIALS } from "../../lib/constants.js";
import { auth, demoMode } from "../../lib/firebase.js";
import { normalizeEmail, validateLogin } from "../../lib/validation.js";
import Logo from "../../components/ui/Logo.jsx";
import Button from "../../components/ui/Button.jsx";
import { Input } from "../../components/ui/Field.jsx";

export default function AdminLoginPage() {
  useDocumentTitle("Admin login");
  const { login, logout, user, isAdmin } = useAuth();
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const [form, setForm] = useState({ email: "", password: "" });
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState("");
  const [errors, setErrors] = useState({});
  const [saving, setSaving] = useState(false);

  const next = searchParams.get("next") || "/admin";
  const canSubmit = Object.keys(validateLogin(form)).length === 0 && !saving;

  useEffect(() => {
    if (user && isAdmin) navigate(next, { replace: true });
  }, [user, isAdmin, next, navigate]);

  const submit = async (event) => {
    event.preventDefault();
    setError("");
    const nextErrors = validateLogin(form);
    setErrors(nextErrors);
    if (Object.keys(nextErrors).length > 0) return;

    setSaving(true);
    try {
      const account = await login(normalizeEmail(form.email), form.password);
      let adminClaim = false;
      if (demoMode) {
        adminClaim = account?.role === "admin";
      } else if (auth.currentUser) {
        const token = await getIdTokenResult(auth.currentUser, true);
        adminClaim = token.claims?.admin === true;
      }
      if (!adminClaim) {
        await logout();
        setError("Not authorized. This account is not an administrator.");
        return;
      }
      navigate(next, { replace: true });
    } catch (err) {
      setError(friendlyAuthError(err));
    } finally {
      setSaving(false);
    }
  };

  const adminDemo = DEMO_CREDENTIALS.find((account) => account.role === "Admin");

  return (
    <div className="container-page flex min-h-[80vh] items-center justify-center py-12">
      <div className="w-full max-w-md">
        <div className="rounded-3xl border border-line bg-surface p-8 shadow-card">
          <Logo height={48} />
          <div className="mt-6 inline-flex items-center gap-2 rounded-full bg-primary-soft px-3 py-1 text-xs font-semibold text-primary">
            <ShieldCheck className="h-4 w-4" aria-hidden="true" />
            Administrator area
          </div>
          <h1 className="mt-4 font-heading text-2xl font-bold tracking-tight">Admin login</h1>
          <p className="mt-2 text-sm text-muted">
            This page is only for RentSaathi administrators. We check the{" "}
            <code className="font-mono text-xs">admin</code> custom claim after sign-in and sign you out immediately if
            it is missing.
          </p>

          {demoMode && adminDemo ? (
            <div className="mt-4 rounded-xl border border-status-info/25 bg-status-info/5 p-3 text-xs text-muted">
              <p className="flex items-center gap-2 font-semibold text-status-info">
                <Info className="h-4 w-4" aria-hidden="true" /> Preview mode admin
              </p>
              <p className="mt-1">
                Email <span className="font-mono">{adminDemo.email}</span> · password{" "}
                <span className="font-mono">{adminDemo.password}</span>
              </p>
            </div>
          ) : null}

          <form onSubmit={submit} className="mt-6 space-y-4" noValidate>
            <Input
              label="Admin email"
              type="email"
              autoComplete="email"
              value={form.email}
              onChange={(event) => setForm({ ...form, email: event.target.value })}
              error={errors.email}
              placeholder="admin@rentsaathi.pk"
              required
            />
            <div className="relative">
              <Input
                label="Password"
                type={showPassword ? "text" : "password"}
                autoComplete="current-password"
                value={form.password}
                onChange={(event) => setForm({ ...form, password: event.target.value })}
                error={errors.password}
                placeholder="Your password"
                required
              />
              <button
                type="button"
                onClick={() => setShowPassword((value) => !value)}
                className="absolute right-3 top-[34px] rounded-md p-1 text-muted hover:text-ink"
                aria-label={showPassword ? "Hide password" : "Show password"}
              >
                {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
              </button>
            </div>

            {error ? (
              <p className="rounded-lg bg-status-highrisk/10 px-3 py-2 text-sm font-medium text-status-highrisk" role="alert">
                {error}
              </p>
            ) : null}

            <Button type="submit" className="w-full" size="lg" loading={saving} disabled={!canSubmit}>
              <ShieldCheck className="h-4 w-4" aria-hidden="true" /> Sign in as admin
            </Button>
          </form>

          <p className="mt-5 text-center text-xs text-muted">
            Not an administrator?{" "}
            <Link to="/login" className="font-semibold text-primary hover:underline">
              Go to the normal login
            </Link>
            . There is no public admin sign-up.
          </p>
        </div>
      </div>
    </div>
  );
}
