import { Navigate, useLocation } from "react-router-dom";
import { ShieldX } from "lucide-react";

import { useAuth } from "../../context/AuthContext.jsx";
import { PageLoader } from "../ui/Spinner.jsx";
import Button from "../ui/Button.jsx";
import EmptyState from "../ui/EmptyState.jsx";

export default function ProtectedRoute({ allowedRoles, children }) {
  const { user, profile, loading, isAdmin } = useAuth();
  const location = useLocation();
  const requiresAdmin = Boolean(allowedRoles?.includes("admin"));

  if (loading) return <PageLoader label="Checking your account…" />;

  if (!user) {
    const next = encodeURIComponent(`${location.pathname}${location.search}`);
    return <Navigate to={requiresAdmin ? `/admin/login?next=${next}` : `/login?next=${next}`} replace />;
  }

  if (profile?.suspended) {
    return (
      <div className="container-page py-16">
        <EmptyState
          icon={ShieldX}
          title="This account is suspended"
          body="Contact support if you think this is a mistake. For everyone's safety, suspended accounts cannot use dashboards or messaging."
          action={<Button to="/contact">Contact support</Button>}
        />
      </div>
    );
  }

  if (requiresAdmin && !isAdmin) {
    return (
      <div className="container-page py-16">
        <EmptyState
          icon={ShieldX}
          title="Not authorized"
          body="This area is for RentSaathi administrators only. Your account does not carry the admin claim."
          action={<Button to="/admin/login">Go to admin login</Button>}
        />
      </div>
    );
  }

  if (allowedRoles && !requiresAdmin && !allowedRoles.includes(profile?.role)) {
    return (
      <div className="container-page py-16">
        <EmptyState
          icon={ShieldX}
          title="You do not have access to this page"
          body="This area is restricted to a different account type. If you think this is a mistake, contact the RentSaathi team."
          action={<Button to="/">Go to the home page</Button>}
        />
      </div>
    );
  }

  return children ?? null;
}
