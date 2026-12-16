import { useEffect, useRef, useState } from "react";
import { Activity, AlertTriangle, Cpu, Database, ImageUp, RefreshCw, ShieldCheck } from "lucide-react";

import { useToast } from "../../context/ToastContext.jsx";
import { useDocumentTitle } from "../../hooks/useUi.js";
import { getAiHealth, getAiMetrics, testAiImage } from "../../lib/listingsApi.js";
import PageHeader from "../../components/layout/PageHeader.jsx";
import AiPhotoStrip from "../../components/listings/AiPhotoStrip.jsx";
import Badge from "../../components/ui/Badge.jsx";
import Button from "../../components/ui/Button.jsx";

const METRIC_ROWS = [
  ["accuracy", "Accuracy"],
  ["precision", "Precision"],
  ["recall", "Recall"],
  ["f1", "F1 score"],
  ["rocAuc", "ROC-AUC"],
  ["samples", "Samples"],
];

function percent(value) {
  return typeof value === "number" ? `${Math.round(value * 1000) / 10}%` : "—";
}

function MetricTable({ title, metrics }) {
  if (!metrics) return null;
  return (
    <div className="rounded-xl border border-line p-4">
      <h3 className="text-sm font-semibold">{title}</h3>
      <dl className="mt-2 grid grid-cols-2 gap-2 text-sm">
        {METRIC_ROWS.map(([key, label]) => (
          <div key={key} className="flex items-center justify-between rounded-lg bg-subtle px-2.5 py-1.5">
            <dt className="text-muted">{label}</dt>
            <dd className="font-semibold">{key === "samples" ? metrics[key] ?? "—" : percent(metrics[key])}</dd>
          </div>
        ))}
      </dl>
      {Array.isArray(metrics.confusionMatrix) ? (
        <div className="mt-3 overflow-x-auto">
          <table className="w-full text-left text-xs">
            <caption className="mb-1 text-left text-muted">Confusion matrix (rows: actual, columns: predicted)</caption>
            <thead>
              <tr className="text-muted">
                <th className="py-1 pr-2">Actual \ Predicted</th>
                <th className="py-1 pr-2">Genuine</th>
                <th className="py-1">Stock/reused</th>
              </tr>
            </thead>
            <tbody>
              {metrics.confusionMatrix.map((row, index) => (
                <tr key={index} className="border-t border-line">
                  <th className="py-1 pr-2 font-medium">{index === 0 ? "Genuine" : "Stock/reused"}</th>
                  {row.map((value, column) => (
                    <td key={column} className="py-1 pr-2">{value}</td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : null}
    </div>
  );
}

export default function AiHealthPage() {
  useDocumentTitle("AI health");
  const { push } = useToast();
  const [health, setHealth] = useState(null);
  const [metrics, setMetrics] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [testing, setTesting] = useState(false);
  const [testResult, setTestResult] = useState(null);
  const [testError, setTestError] = useState("");
  const fileInput = useRef(null);

  const load = async () => {
    setLoading(true);
    setError("");
    try {
      const [healthData, metricsData] = await Promise.all([getAiHealth(), getAiMetrics()]);
      setHealth(healthData);
      setMetrics(metricsData);
    } catch (err) {
      setError(err.message || "Could not reach the AI service through Cloud Functions.");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    load();
  }, []);

  const runTest = (file) => {
    if (!file) return;
    if (!file.type.startsWith("image/")) {
      setTestError("Choose an image file.");
      return;
    }
    if (file.size > 5 * 1024 * 1024) {
      setTestError("Keep the test image under 5 MB.");
      return;
    }
    setTesting(true);
    setTestError("");
    setTestResult(null);
    const reader = new FileReader();
    reader.onload = async () => {
      try {
        const result = await testAiImage(String(reader.result));
        setTestResult(result);
        push("Test image analysed. Nothing was stored.", "success");
      } catch (err) {
        setTestError(err.message || "Could not analyse the image.");
      } finally {
        setTesting(false);
      }
    };
    reader.onerror = () => {
      setTestError("Could not read the file.");
      setTesting(false);
    };
    reader.readAsDataURL(file);
  };

  return (
    <div>
      <PageHeader
        eyebrow="Admin console"
        title="AI health"
        subtitle="Live status of the self-hosted image service and the owner's existing model metrics."
        actions={
          <Button variant="outline" size="sm" onClick={load} loading={loading}>
            <RefreshCw className="h-4 w-4" aria-hidden="true" /> Refresh
          </Button>
        }
      />

      {error ? (
        <div className="mt-5 rounded-xl border border-status-suspicious/30 bg-status-suspicious/5 p-4 text-sm text-status-suspicious">
          <p className="flex items-center gap-2 font-semibold">
            <AlertTriangle className="h-4 w-4" aria-hidden="true" /> AI service unavailable
          </p>
          <p className="mt-1">{error}</p>
          <p className="mt-2 text-xs">
            Start it with <code className="font-mono">uvicorn app.main:app --port 8000</code> and make sure the
            Functions emulator has <code className="font-mono">AI_SERVICE_URL</code>.
          </p>
        </div>
      ) : null}

      {health?.warning ? (
        <div className="mt-5 rounded-xl border border-status-suspicious/30 bg-status-suspicious/5 p-4 text-sm text-status-suspicious">
          <p className="flex items-center gap-2 font-semibold">
            <AlertTriangle className="h-4 w-4" aria-hidden="true" /> {health.warning}
          </p>
          <p className="mt-1 text-xs">
            Bootstrap mode still checks duplicates and listing details. To enable the trained model, put the owner's
            weights at <code className="font-mono">{health.weightsPath}</code> and restart the service.
          </p>
        </div>
      ) : null}

      <div className="mt-6 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <div className="card p-4">
          <p className="flex items-center gap-1.5 text-xs text-muted"><Activity className="h-3.5 w-3.5" aria-hidden="true" /> Status</p>
          <p className="mt-1 font-heading text-xl font-bold">{health?.status || "—"}</p>
          <Badge tone={health?.mode === "trained" ? "verified" : "suspicious"}>{health?.mode || "unknown"} mode</Badge>
        </div>
        <div className="card p-4">
          <p className="flex items-center gap-1.5 text-xs text-muted"><Cpu className="h-3.5 w-3.5" aria-hidden="true" /> Weights</p>
          <p className="mt-1 font-heading text-xl font-bold">{health?.weightsFound ? "Found" : "Not found"}</p>
          <p className="text-xs text-muted">{health?.classifierLoaded ? "Loaded" : "Using basic checks only"}</p>
        </div>
        <div className="card p-4">
          <p className="flex items-center gap-1.5 text-xs text-muted"><Database className="h-3.5 w-3.5" aria-hidden="true" /> Embedding index</p>
          <p className="mt-1 font-heading text-xl font-bold">{health?.embeddingIndexSize ?? "—"}</p>
          <p className="text-xs text-muted">{health?.indexBackend || "—"} backend</p>
        </div>
        <div className="card p-4">
          <p className="flex items-center gap-1.5 text-xs text-muted"><ShieldCheck className="h-3.5 w-3.5" aria-hidden="true" /> Model</p>
          <p className="mt-1 break-all text-sm font-semibold">{health?.modelVersion || "—"}</p>
          <p className="text-xs text-muted">{health?.backbone || "—"} · classes: {(health?.classNames || []).join(", ") || "—"}</p>
        </div>
      </div>

      <section className="card mt-6 p-5">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="font-heading text-lg font-semibold">Owner's model metrics</h2>
          <Badge tone="neutral">Read-only</Badge>
        </div>
        <p className="mt-1 text-xs text-muted">
          These values are read from the loaded model checkpoint when trained weights are present, otherwise from the
          existing metadata file. They are never regenerated here.{" "}
          {metrics?.test?.samples
            ? `Evaluated on ${metrics.test.samples} test images, so treat them as a guide, not a guarantee.`
            : "Evaluated on a small test set, so treat them as a guide, not a guarantee."}
        </p>
        {metrics?.warning ? (
          <p className="mt-3 rounded-lg border border-status-suspicious/30 bg-status-suspicious/5 p-3 text-xs text-status-suspicious">
            {metrics.warning}
            {metrics.fileSource ? (
              <span className="mt-1 block break-all text-[11px] text-muted">Older file: {metrics.fileSource}</span>
            ) : null}
          </p>
        ) : null}
        {metrics?.available ? (
          <div className="mt-4 grid gap-4 lg:grid-cols-2">
            <MetricTable title="Validation" metrics={metrics.validation} />
            <MetricTable title="Test" metrics={metrics.test || metrics.classifier} />
          </div>
        ) : (
          <p className="mt-3 rounded-lg bg-subtle p-3 text-sm text-muted">
            Metrics are not available. The service reads <code className="font-mono">models/image_cnn_meta.json</code> or{" "}
            <code className="font-mono">reports/metrics.json</code>.
          </p>
        )}
        {metrics?.source ? <p className="mt-2 break-all text-[11px] text-muted">Source: {metrics.source}</p> : null}
        {metrics?.modelVersion ? (
          <p className="mt-1 break-all text-[11px] text-muted">
            Model version: {metrics.modelVersion}
            {metrics.trainedAt ? ` · trained ${metrics.trainedAt}` : ""}
          </p>
        ) : null}
      </section>

      <section className="card mt-6 p-5">
        <h2 className="font-heading text-lg font-semibold">Test an image</h2>
        <p className="mt-1 text-xs text-muted">Upload any photo to see the image verdict. Nothing is stored.</p>
        <div className="mt-3 flex flex-wrap items-center gap-2">
          <Button type="button" size="sm" variant="outline" loading={testing} onClick={() => fileInput.current?.click()}>
            <ImageUp className="h-4 w-4" aria-hidden="true" /> Choose image
          </Button>
          <input
            ref={fileInput}
            type="file"
            accept="image/jpeg,image/png,image/webp"
            className="sr-only"
            onChange={(event) => {
              runTest(event.target.files?.[0]);
              event.target.value = "";
            }}
          />
        </div>
        {testError ? <p className="mt-3 text-sm text-status-suspicious">{testError}</p> : null}
        {testResult ? (
          <div className="mt-4 max-w-md">
            <AiPhotoStrip images={[testResult]} title="Test result" />
          </div>
        ) : null}
      </section>
    </div>
  );
}
