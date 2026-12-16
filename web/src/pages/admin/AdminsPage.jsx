import { useEffect, useState } from "react";
import { Info, RefreshCw, ShieldCheck, UserPlus, UserX } from "lucide-react";

import { useAuth } from "../../context/AuthContext.jsx";
import { useToast } from "../../context/ToastContext.jsx";
import { useDocumentTitle } from "../../hooks/useUi.js";
import { createAdmin, listAdmins, revokeAdmin } from "../../lib/adminApi.js";
import { demoMode } from "../../lib/firebase.js";
import { normalizeEmail, validateEmail, validateFullName, validatePassword } from "../../lib/validation.js";
import PageHeader from "../../components/layout/PageHeader.jsx";
import Badge from "../../components/ui/Badge.jsx";
import Button from "../../components/ui/Button.jsx";
import EmptyState from "../../components/ui/EmptyState.jsx";
import Modal from "../../components/ui/Modal.jsx";
import { Input } from "../../components/ui/Field.jsx";

export default function AdminsPage() {
  useDocumentTitle("Administrators");
  const { profile } = useAuth();
  const { push } = useToast();
  const [admins, setAdmins] = useState([]);
  const [loading, setLoading] = useState(true);
  const [form, setForm] = useState({ name: "", email: "", password: "" });
  const [errors, setErrors] = useState({});
  const [saving, setSaving] = useState(false);
  const [invite, setInvite] = useState(null);
  const [confirm, setConfirm] = useState(null);
  const [busy, setBusy] = useState(null);

  const load = () => {
    setLoading(true);
    listAdmins()
      .then((data) => setAdmins(data.admins || []))
      .catch((error) => push(error.message || "Could not load administrators.", "error"))
      .finally(() => setLoading(false));
  };

  useEffect(load, []);

  const submit = async (event) => {
    event.preventDefault();
    const next = {};
    const nameError = validateFullName(form.name);
    if (nameError) next.name = nameError;
    const emailError = validateEmail(form.email);
    if (emailError) next.email = emailError;
    if (form.password) {
      const passwordError = validatePassword(form.password);
      if (passwordError) next.password = passwordError;
    }
    setErrors(next);
    if (Object.keys(next).length > 0) return;

    setSaving(true);
    try {
      const result = await createAdmin({
        email: normalizeEmail(form.email),
        name: form.name.trim(),
        password: form.password || undefined,
      });
      push("Administrator created. They can sign in at /admin/login.", "success");
      if (result?.resetLink) setInvite(result.resetLink);
      setForm({ name: "", email: "", password: "" });
      load();
    } catch (error) {
      push(error.message || "Could not create the administrator.", "error");
    } finally {
      setSaving(false);
    }
  };

  const revoke = async () => {
    if (!confirm) return;
    setBusy(confirm.uid);
    try {
      await revokeAdmin(confirm.uid);
      push("Admin access revoked.", "success");
      setConfirm(null);
      load();
    } catch (error) {
      push(error.message || "Could not revoke admin access.", "error");
    } finally {
      setBusy(null);
    }
  };

  return (
    <div>
      <PageHeader
        eyebrow="Admin console"
        title="Administrators"
        subtitle="Only existing administrators can add or remove other administrators. The last admin cannot be removed."
        actions={
          <Button variant="outline" size="sm" onClick={load} loading={loading}>
            <RefreshCw className="h-4 w-4" aria-hidden="true" /> Refresh
          </Button>
        }
      />

      {demoMode ? (
        <p className="mt-4 flex items-start gap-2 rounded-xl border border-status-info/25 bg-status-info/5 p-3 text-xs text-muted">
          <Info className="mt-0.5 h-4 w-4 shrink-0 text-status-info" aria-hidden="true" />
          Preview mode: the list is stored only in this browser. With the emulator or a real project, changes go through
          the <code className="font-mono">manageAdmins</code> Cloud Function and the admin custom claim.
        </p>
      ) : null}

      <div className="mt-6 grid gap-6 lg:grid-cols-[1fr_360px]">
        <section className="card overflow-hidden">
          <div className="border-b border-line bg-subtle px-5 py-3">
            <h2 className="font-heading text-base font-semibold">Current administrators</h2>
          </div>
          {loading ? (
            <div className="space-y-2 p-5">
              <div className="skeleton h-12 w-full" />
              <div className="skeleton h-12 w-full" />
            </div>
          ) : admins.length === 0 ? (
            <div className="p-5">
              <EmptyState icon={ShieldCheck} title="No administrators found" body="Create the first admin with the CLI script or the form." />
            </div>
          ) : (
            <ul className="divide-y divide-line">
              {admins.map((admin) => (
                <li key={admin.uid} className="flex flex-wrap items-center gap-3 px-5 py-3">
                  <div className="min-w-0 flex-1">
                    <p className="truncate text-sm font-semibold">{admin.displayName || admin.email}</p>
                    <p className="truncate text-xs text-muted">{admin.email}</p>
                  </div>
                  {admin.uid === profile?.uid ? <Badge tone="verified">You</Badge> : null}
                  <Button
                    size="sm"
                    variant="danger-outline"
                    onClick={() => setConfirm(admin)}
                    loading={busy === admin.uid}
                    disabled={admin.uid === profile?.uid}
                    title={admin.uid === profile?.uid ? "You cannot revoke your own access" : "Revoke admin access"}
                  >
                    <UserX className="h-4 w-4" aria-hidden="true" /> Revoke
                  </Button>
                </li>
              ))}
            </ul>
          )}
        </section>

        <section className="card h-fit p-5">
          <h2 className="flex items-center gap-2 font-heading text-base font-semibold">
            <UserPlus className="h-4 w-4 text-primary" aria-hidden="true" /> Add an administrator
          </h2>
          <p className="mt-1 text-xs text-muted">
            Leave the password empty to create an invite link instead. Share the link privately.
          </p>
          <form onSubmit={submit} className="mt-4 space-y-3" noValidate>
            <Input
              label="Full name"
              value={form.name}
              onChange={(event) => setForm({ ...form, name: event.target.value })}
              error={errors.name}
              required
            />
            <Input
              label="Email"
              type="email"
              value={form.email}
              onChange={(event) => setForm({ ...form, email: event.target.value })}
              error={errors.email}
              required
            />
            <Input
              label="Temporary password (optional)"
              type="text"
              value={form.password}
              onChange={(event) => setForm({ ...form, password: event.target.value })}
              error={errors.password}
              hint="8–128 characters with upper, lower, number and symbol."
              autoComplete="new-password"
            />
            <Button type="submit" className="w-full" loading={saving}>
              <UserPlus className="h-4 w-4" aria-hidden="true" /> Create administrator
            </Button>
          </form>
        </section>
      </div>

      {invite ? (
        <Modal open onClose={() => setInvite(null)} title="Invite link">
          <p className="text-sm text-muted">Share this one-time password-reset link privately with the new administrator:</p>
          <p className="mt-2 break-all rounded-lg bg-subtle p-3 font-mono text-xs">{invite}</p>
          <Button className="mt-4" onClick={() => setInvite(null)}>
            Done
          </Button>
        </Modal>
      ) : null}

      <Modal
        open={Boolean(confirm)}
        onClose={() => setConfirm(null)}
        title="Revoke admin access?"
        footer={
          <>
            <Button variant="outline" onClick={() => setConfirm(null)}>
              Cancel
            </Button>
            <Button variant="danger" onClick={revoke} loading={Boolean(busy)}>
              Revoke access
            </Button>
          </>
        }
      >
        <p className="text-sm text-muted">
          {confirm?.displayName || confirm?.email} will lose admin access immediately. The last administrator cannot be
          removed.
        </p>
      </Modal>
    </div>
  );
}
