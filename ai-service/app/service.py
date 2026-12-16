"""Orchestration: fetch -> embed -> duplicate search -> classify -> anomaly -> score."""
from __future__ import annotations

import base64
import binascii
import io
import json
import logging
import os
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import pandas as pd
from PIL import Image

from .anomaly import MetadataAnomalyDetector
from .classifier import StockPhotoClassifier
from .config import Settings
from .embeddings import ImageEmbedder
from .fetcher import HttpImageFetcher, ImageFetcher, ImageFetchError
from .hashing import compute_hashes
from .index import EmbeddingIndex
from .schemas import AnalyzeListingResponse, IndexListingResponse, ListingMetadata, RetrainResponse
from .scoring import ScoreInputs, build_reasons, combine_scores, label_for_score

logger = logging.getLogger(__name__)


class FraudDetectionService:
    def __init__(
        self,
        settings: Settings,
        embedder: ImageEmbedder | None = None,
        fetcher: ImageFetcher | None = None,
        index: EmbeddingIndex | None = None,
        anomaly: MetadataAnomalyDetector | None = None,
        classifier: StockPhotoClassifier | None = None,
    ) -> None:
        self.settings = settings
        self.settings.ensure_dirs()
        self.embedder = embedder or ImageEmbedder(
            backbone=settings.embedding_backbone,
            pretrained=not settings.allow_random_weights,
            device=settings.device,
        )
        self.fetcher = fetcher or _default_fetcher(settings)
        self.index = index or EmbeddingIndex()
        self.anomaly = anomaly or MetadataAnomalyDetector(
            settings.anomaly_model_path, settings.synthetic_metadata_path
        )
        self.classifier = classifier or StockPhotoClassifier(
            settings.classifier_path, settings.classifier_meta_path, settings.device
        )
        self._bootstrap()
        self.rebuild_index_from_firestore()

    def _bootstrap(self) -> None:
        self.anomaly.ensure_ready()
        if self.settings.resolved_mode == "trained":
            loaded = self.classifier.load()
            if not loaded:
                logger.warning("AI_MODE=trained but no classifier checkpoint was loaded; staying in bootstrap scoring.")

    @property
    def mode(self) -> str:
        return "trained" if self.classifier.available else "bootstrap"

    @property
    def model_version(self) -> str:
        if self.classifier.available:
            return self.classifier.version
        return f"bootstrap-{self.embedder.model_version()}"

    def _fetch_images(self, urls: list[str]) -> tuple[list[Image.Image], int]:
        images: list[Image.Image] = []
        failures = 0
        for url in urls[: self.settings.max_images]:
            try:
                images.append(self.fetcher.fetch(url))
            except ImageFetchError as exc:
                failures += 1
                logger.warning("Image download failed: %s", exc)
        return images, failures

    def _embed(self, images: list[Image.Image]):
        vectors = self.embedder.embed_batch(images) if images else None
        hashes = [compute_hashes(image) for image in images]
        return vectors, hashes

    def _per_image_analysis(
        self,
        images: list[Image.Image],
        vectors: np.ndarray | None,
        hashes: list[dict[str, str]],
        listing_id: str | None,
        urls: list[str] | None = None,
    ) -> list[dict]:
        results: list[dict] = []
        for index, image in enumerate(images):
            probabilities = self.classifier.predict_one(image) if self.classifier.available else {}
            stock_probability = probabilities.get("stock_or_reused")
            genuine_probability = probabilities.get("genuine")
            duplicate = None
            if vectors is not None and index < len(vectors):
                duplicate = self.index.search(
                    vectors[index : index + 1], [hashes[index]], exclude_listing_id=listing_id
                )

            reasons: list[str] = []
            fake = False
            if stock_probability is not None and stock_probability >= 0.5:
                fake = True
                reasons.append(
                    f"The trained image model classifies this photo as stock or reused "
                    f"({round(stock_probability * 100)}% confidence)."
                )
            if duplicate is not None and duplicate.phash >= self.settings.duplicate_phash_threshold:
                fake = True
                reasons.append(
                    f"Near-exact visual match ({round(duplicate.phash * 100)}%) with a photo in listing "
                    f"{duplicate.listing_id}."
                )
            elif duplicate is not None and duplicate.cosine >= self.settings.duplicate_cosine_threshold:
                fake = True
                reasons.append(
                    f"Looks {round(duplicate.cosine * 100)}% similar to a photo in listing {duplicate.listing_id}."
                )
            if not reasons:
                if self.classifier.available:
                    reasons.append("The trained model sees no stock/reuse signal in this photo.")
                else:
                    reasons.append("Basic checks only: no duplicate or near-exact match was found for this photo.")

            results.append(
                {
                    "url": urls[index] if urls and index < len(urls) else None,
                    "label": "fake_or_reused" if fake else "original",
                    "genuineProb": round(genuine_probability, 4) if genuine_probability is not None else None,
                    "stockOrReusedProb": round(stock_probability, 4) if stock_probability is not None else None,
                    "duplicateOf": duplicate.listing_id
                    if duplicate and duplicate.similarity >= 0.75
                    else None,
                    "similarity": round(duplicate.similarity, 4) if duplicate else 0.0,
                    "phashMatch": bool(
                        duplicate is not None and duplicate.phash >= self.settings.duplicate_phash_threshold
                    ),
                    "reasons": reasons,
                }
            )
        return results

    def analyze_listing(
        self,
        listing_id: str,
        image_urls: list[str],
        metadata: ListingMetadata,
    ) -> AnalyzeListingResponse:
        images, failures = self._fetch_images(image_urls)
        vectors, hashes = self._embed(images)
        image_analyses = self._per_image_analysis(images, vectors, hashes, listing_id, image_urls)

        duplicate = None
        if vectors is not None and len(vectors):
            duplicate = self.index.search(vectors, hashes, exclude_listing_id=listing_id)

        classifier_probability = self.classifier.predict_stock_probability(images) if images else None
        anomaly_result = self.anomaly.score(metadata)

        score = combine_scores(
            ScoreInputs(
                duplicate=duplicate,
                classifier_probability=classifier_probability,
                anomaly_risk=anomaly_result.risk,
                duplicate_floor=self.settings.duplicate_floor,
                cosine_threshold=self.settings.duplicate_cosine_threshold,
                phash_threshold=self.settings.duplicate_phash_threshold,
                weights={
                    "duplicate": self.settings.weight_duplicate,
                    "classifier": self.settings.weight_classifier,
                    "anomaly": self.settings.weight_anomaly,
                },
            )
        )
        label = label_for_score(score, self.settings.suspicious_threshold, self.settings.high_risk_threshold)
        reasons = build_reasons(
            duplicate=duplicate,
            classifier_probability=classifier_probability,
            anomaly_reasons=anomaly_result.reasons,
            cosine_threshold=self.settings.duplicate_cosine_threshold,
            phash_threshold=self.settings.duplicate_phash_threshold,
            mode=self.mode,
        )
        if failures:
            reasons.insert(0, f"{failures} photo(s) could not be downloaded or were too large; the score uses the remaining photos.")
        if not image_urls:
            reasons.insert(0, "This listing has no photos, so image checks could not run.")

        return AnalyzeListingResponse(
            fraudScore=score,
            fraudLabel=label,  # type: ignore[arg-type]
            duplicateOf=duplicate.listing_id if duplicate and duplicate.similarity >= 0.75 else None,
            duplicateSimilarity=round(duplicate.similarity, 4) if duplicate else 0.0,
            reasons=reasons,
            mode=self.mode,  # type: ignore[arg-type]
            modelVersion=self.model_version,
            analyzedAt=datetime.now(timezone.utc).isoformat(),
            images=image_analyses,
        )

    def analyze_image(
        self,
        image: Image.Image,
        url: str | None = None,
        listing_id: str | None = None,
    ) -> dict:
        vectors, hashes = self._embed([image])
        analysis = self._per_image_analysis([image], vectors, hashes, listing_id, [url] if url else None)[0]
        return analysis

    def analyze_image_url(self, image_url: str, listing_id: str | None = None) -> dict:
        image = self.fetcher.fetch(image_url)
        return self.analyze_image(image, url=image_url, listing_id=listing_id)

    def analyze_image_base64(self, payload: str, listing_id: str | None = None) -> dict:
        raw = payload.split(",", 1)[1] if payload.startswith("data:") and "," in payload else payload
        try:
            data = base64.b64decode(raw, validate=True)
        except (ValueError, binascii.Error) as exc:
            raise ValueError("imageBase64 is not valid base64") from exc
        if len(data) > self.settings.image_max_bytes:
            raise ValueError("Image exceeds the size limit")
        try:
            image = Image.open(io.BytesIO(data))
            image.load()
        except (OSError, ValueError) as exc:
            raise ValueError("imageBase64 is not a readable image") from exc
        return self.analyze_image(image.convert("RGB"), listing_id=listing_id)

    def index_listing(self, listing_id: str, image_urls: list[str]) -> IndexListingResponse:
        images, _ = self._fetch_images(image_urls)
        if not images:
            return IndexListingResponse(indexed=False, listingId=listing_id, images=0, modelVersion=self.model_version)
        vectors, hashes = self._embed(images)
        assert vectors is not None
        self.index.add(listing_id, vectors, hashes)
        self._persist_index(listing_id, vectors, hashes)
        return IndexListingResponse(
            indexed=True, listingId=listing_id, images=len(images), modelVersion=self.model_version
        )

    def delete_listing(self, listing_id: str) -> bool:
        self._delete_persisted_index(listing_id)
        return self.index.remove(listing_id)

    def health(self) -> dict:
        metrics_available = self.settings.metrics_path.exists() or self.settings.classifier_meta_path.exists()
        warning = None
        if not self.classifier.available:
            if self.classifier.weights_found:
                warning = "AI_MODE is set to bootstrap; the trained weights are present but not loaded."
            else:
                warning = self.classifier.load_error or "Trained model weights not found: using basic checks only"
        return {
            "status": "ok",
            "mode": self.mode,
            "modelVersion": self.model_version,
            "classifierLoaded": self.classifier.available,
            "indexedListings": self.index.size,
            "indexBackend": self.index.backend,
            "backbone": self.embedder.backbone,
            "pretrainedWeights": self.embedder.uses_pretrained_weights,
            "weightsFound": self.classifier.weights_found,
            "weightsPath": str(self.settings.classifier_path),
            "classNames": self.classifier.class_names,
            "embeddingIndexSize": self.index.size,
            "metricsAvailable": metrics_available,
            "warning": warning,
        }

    def _metrics_file(self) -> tuple[dict | None, Path | None]:
        for path in (self.settings.metrics_path, self.settings.classifier_meta_path):
            if not path.exists():
                continue
            try:
                return json.loads(path.read_text()), path
            except (json.JSONDecodeError, OSError) as exc:
                logger.warning("Could not read metrics file %s: %s", path, exc)
        return None, None

    def metrics(self) -> dict:
        file_payload, file_path = self._metrics_file()
        checkpoint = self.classifier.checkpoint_metrics if self.classifier.available else {}
        if checkpoint:
            test = checkpoint.get("test") or {}
            samples = test.get("samples")
            payload = {
                "available": True,
                "mode": self.mode,
                "source": str(self.settings.classifier_path),
                "modelVersion": self.model_version,
                "trainedAt": self.classifier.trained_at,
                "validation": checkpoint.get("validation"),
                "test": test,
                "classifier": {
                    **test,
                    "split": "test",
                    "labels": self.classifier.class_names,
                },
                "note": (
                    f"Metrics are stored inside the loaded checkpoint and were evaluated on "
                    f"{samples if samples is not None else 'unknown'} test images. They are read-only "
                    "and are never regenerated here."
                ),
            }
            if file_payload and file_payload.get("modelVersion") not in (None, self.model_version):
                payload["fileSource"] = str(file_path)
                payload["fileModelVersion"] = file_payload.get("modelVersion")
                payload["warning"] = (
                    "The separate metrics file describes a different model version. The numbers above "
                    "come from the loaded checkpoint, so they match the weights actually serving requests."
                )
            return payload
        if file_payload is not None and file_path is not None:
            file_payload["available"] = True
            file_payload["source"] = str(file_path)
            # The owner's file records the run that produced it; report the mode actually loaded now.
            file_payload["mode"] = self.mode
            test = file_payload.get("test") or file_payload.get("classifier") or {}
            samples = test.get("samples")
            file_payload["note"] = (
                f"Metrics were evaluated on a small test set ({samples if samples is not None else 'unknown'} images) "
                "and are read from the owner's existing metrics file; they are never regenerated here."
            )
            return file_payload
        return {"available": False, "mode": self.mode}

    # ------------------------------------------------------------------ Firestore index
    def _firestore(self):
        if not self.settings.firebase_project_id:
            return None
        try:
            import firebase_admin
            from firebase_admin import credentials, firestore
        except ImportError:  # pragma: no cover
            return None
        try:
            try:
                app = firebase_admin.get_app()
            except ValueError:
                if self.settings.firebase_service_account_json:
                    credential = credentials.Certificate(json.loads(self.settings.firebase_service_account_json))
                elif os.getenv("GOOGLE_APPLICATION_CREDENTIALS"):
                    credential = credentials.ApplicationDefault()
                else:
                    credential = None
                options = {"projectId": self.settings.firebase_project_id}
                app = firebase_admin.initialize_app(credential, options) if credential else firebase_admin.initialize_app(options=options)
            return firestore.client(app=app)
        except Exception as exc:  # emulator without credentials, or misconfiguration
            logger.info("Firestore index persistence unavailable: %s", exc)
            return None

    def rebuild_index_from_firestore(self) -> int:
        client = self._firestore()
        if client is None:
            return 0
        restored = 0
        try:
            for document in client.collection("imageEmbeddings").stream():
                data = document.to_dict() or {}
                vectors = data.get("vectors") or []
                hashes = data.get("hashes") or []
                if vectors and len(vectors) == len(hashes):
                    self.index.add(document.id, np.asarray(vectors, dtype=np.float32), hashes)
                    restored += 1
            if restored:
                logger.info("Restored %s listing(s) into the embedding index from Firestore", restored)
        except Exception as exc:
            logger.warning("Could not rebuild the embedding index from Firestore: %s", exc)
        return restored

    def _persist_index(self, listing_id: str, vectors: np.ndarray, hashes: list[dict[str, str]]) -> None:
        client = self._firestore()
        if client is None:
            return
        try:
            client.collection("imageEmbeddings").document(listing_id).set(
                {
                    "vectors": np.asarray(vectors, dtype=np.float32).tolist(),
                    "hashes": hashes,
                    "updatedAt": datetime.now(timezone.utc).isoformat(),
                }
            )
        except Exception as exc:
            logger.warning("Could not persist embeddings for %s: %s", listing_id, exc)

    def _delete_persisted_index(self, listing_id: str) -> None:
        client = self._firestore()
        if client is None:
            return
        try:
            client.collection("imageEmbeddings").document(listing_id).delete()
        except Exception as exc:
            logger.warning("Could not delete persisted embeddings for %s: %s", listing_id, exc)

    def retrain_metadata(self, csv_path: str | None = None) -> RetrainResponse:
        target = Path(csv_path).resolve() if csv_path else self.settings.synthetic_metadata_path
        if csv_path:
            allowed_root = self.settings.data_dir.resolve()
            if not target.is_relative_to(allowed_root):
                raise ValueError("metadataCsv must live inside DATA_DIR")
        if not target.exists():
            if csv_path:
                raise FileNotFoundError(f"CSV not found: {target}")
            self.anomaly.train()
        else:
            frame = pd.read_csv(target)
            self.anomaly.train(frame)
        return RetrainResponse(
            retrained=True,
            model="metadata_isolation_forest",
            rows=self.anomaly.rows,
            mode=self.mode,  # type: ignore[arg-type]
            message=(
                "Metadata anomaly model retrained. The image classifier is retrained offline with "
                "train.py (it needs labelled photos)."
            ),
        )


def _default_fetcher(settings: Settings) -> HttpImageFetcher:
    return HttpImageFetcher(timeout_seconds=settings.image_timeout_seconds, max_bytes=settings.image_max_bytes)
