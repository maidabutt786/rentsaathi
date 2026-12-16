import { AlertTriangle, CheckCircle2, Copy, Loader2 } from "lucide-react";

const CHIP = {
  original: {
    label: "Original photo",
    className: "border-status-verified/30 bg-status-verified/10 text-status-verified",
    Icon: CheckCircle2,
  },
  fake_or_reused: {
    label: "Fake / reused photo",
    className: "border-status-highrisk/30 bg-status-highrisk/10 text-status-highrisk",
    Icon: AlertTriangle,
  },
  pending: {
    label: "Analyzing…",
    className: "border-status-info/30 bg-status-info/10 text-status-info",
    Icon: Loader2,
  },
};

function chipFor(image) {
  if (!image) return CHIP.pending;
  if (image.label === "original") return CHIP.original;
  if (image.duplicateOf) {
    return {
      label: `Duplicate of another listing (${Math.round((image.similarity || 0) * 100)}% match)`,
      className: CHIP.fake_or_reused.className,
      Icon: Copy,
    };
  }
  return CHIP.fake_or_reused;
}

export default function AiPhotoStrip({ images = [], fallbackUrls = [], title = "Photo checks" }) {
  const photos = images.length
    ? images
    : fallbackUrls.map((url) => ({ url, label: undefined }));

  if (!photos.length) return null;

  return (
    <div>
      <h3 className="text-sm font-semibold">{title}</h3>
      <ul className="mt-2 grid gap-2 sm:grid-cols-2">
        {photos.map((image, index) => {
          const chip = chipFor(image);
          const Icon = chip.Icon;
          const url = image.url || fallbackUrls[index];
          return (
            <li key={`${url || "photo"}-${index}`} className="overflow-hidden rounded-xl border border-line">
              {url ? (
                <img
                  src={url}
                  alt={`Listing photo ${index + 1}`}
                  className="h-24 w-full object-cover"
                  loading="lazy"
                />
              ) : (
                <div className="h-24 w-full bg-subtle" />
              )}
              <div className="p-2">
                <span
                  className={`inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[11px] font-semibold ${chip.className}`}
                >
                  <Icon className={`h-3 w-3 ${image.label ? "" : "animate-spin"}`} aria-hidden="true" />
                  {chip.label}
                </span>
                {image.reasons?.[0] ? (
                  <p className="mt-1 line-clamp-2 text-[11px] leading-snug text-muted">{image.reasons[0]}</p>
                ) : null}
              </div>
            </li>
          );
        })}
      </ul>
    </div>
  );
}
