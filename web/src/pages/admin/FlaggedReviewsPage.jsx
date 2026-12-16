import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { Flag, MessageSquare, RefreshCw, RotateCcw, Trash2 } from "lucide-react";

import { useToast } from "../../context/ToastContext.jsx";
import { useDocumentTitle } from "../../hooks/useUi.js";
import { fetchFlaggedReviews, setReviewStatus } from "../../lib/listingsApi.js";
import { formatDate } from "../../lib/format.js";
import PageHeader from "../../components/layout/PageHeader.jsx";
import Badge from "../../components/ui/Badge.jsx";
import Button from "../../components/ui/Button.jsx";
import EmptyState from "../../components/ui/EmptyState.jsx";
import { StarRating } from "../../components/ui/StarRating.jsx";

export default function FlaggedReviewsPage() {
  useDocumentTitle("Flagged reviews");
  const { push } = useToast();
  const [reviews, setReviews] = useState([]);
  const [loading, setLoading] = useState(true);
  const [busyId, setBusyId] = useState("");

  const load = () => {
    setLoading(true);
    fetchFlaggedReviews()
      .then(setReviews)
      .catch((error) => push(error.message || "Could not load reported reviews.", "error"))
      .finally(() => setLoading(false));
  };

  useEffect(load, []);

  const moderate = async (review, status) => {
    setBusyId(review.id);
    try {
      await setReviewStatus(review.id, status);
      setReviews((current) => current.filter((item) => item.id !== review.id));
      push(status === "removed" ? "Review removed from public pages." : "Review restored.", "success");
    } catch (error) {
      push(error.message || "Could not update the review.", "error");
    } finally {
      setBusyId("");
    }
  };

  return (
    <div>
      <PageHeader
        eyebrow="Admin console"
        title="Flagged reviews"
        subtitle="Manual moderation queue. The AI review-authenticity check stays a stub until the NLP module."
        actions={
          <Button variant="outline" size="sm" onClick={load} loading={loading}>
            <RefreshCw className="h-4 w-4" aria-hidden="true" /> Refresh
          </Button>
        }
      />

      {loading ? (
        <div className="mt-6 space-y-3">
          <div className="skeleton h-28 w-full" />
          <div className="skeleton h-28 w-full" />
        </div>
      ) : reviews.length === 0 ? (
        <div className="mt-6">
          <EmptyState icon={Flag} title="No reported reviews" body="Reports from students appear here for a manual decision." />
        </div>
      ) : (
        <ul className="mt-6 space-y-4">
          {reviews.map((review) => (
            <li key={review.id} className="card p-5">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div>
                  <p className="flex items-center gap-2 text-sm font-semibold">
                    <MessageSquare className="h-4 w-4 text-primary" aria-hidden="true" />
                    {review.studentName || "Student"}
                  </p>
                  <p className="mt-0.5 text-xs text-muted">
                    {formatDate(review.createdAt)} · listing{" "}
                    <Link to={`/listings/${review.listingId}`} className="font-medium text-primary hover:underline">
                      {review.listingId}
                    </Link>
                  </p>
                </div>
                <Badge tone="suspicious">Reported</Badge>
              </div>

              <StarRating value={review.rating} size="sm" className="mt-3" />
              <p className="mt-2 rounded-xl bg-subtle p-3 text-sm text-muted">{review.text}</p>
              {review.reportReason ? (
                <p className="mt-2 text-xs text-muted">Reason: {review.reportReason}</p>
              ) : (
                <p className="mt-2 text-xs text-muted">No reason was provided.</p>
              )}

              <div className="mt-4 flex flex-wrap gap-2">
                <Button
                  size="sm"
                  variant="danger"
                  loading={busyId === review.id}
                  onClick={() => moderate(review, "removed")}
                >
                  <Trash2 className="h-4 w-4" aria-hidden="true" /> Remove review
                </Button>
                <Button
                  size="sm"
                  variant="outline"
                  loading={busyId === review.id}
                  onClick={() => moderate(review, "active")}
                >
                  <RotateCcw className="h-4 w-4" aria-hidden="true" /> Restore / dismiss
                </Button>
              </div>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
