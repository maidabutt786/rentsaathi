import base64
import io
import json

from fastapi.testclient import TestClient
from PIL import Image

from tests.conftest import FakeFetcher, make_image


def payload(listing_id: str, urls: list[str]) -> dict:
    return {
        "listingId": listing_id,
        "imageUrls": urls,
        "metadata": {
            "price": 18000,
            "areaSqft": 400,
            "imageCount": len(urls),
            "descriptionLength": 350,
            "ownerPostingFrequency": 2,
            "roomType": "single",
            "city": "Gujrat",
        },
    }


def png_bytes(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


def test_health_reports_bootstrap_and_missing_weights(client: TestClient) -> None:
    body = client.get("/health").json()
    assert body["mode"] == "bootstrap"
    assert body["weightsFound"] is False
    assert body["classifierLoaded"] is False
    assert body["classNames"] == ["genuine", "stock_or_reused"]
    assert "Trained model weights not found" in body["warning"]
    assert body["embeddingIndexSize"] == body["indexedListings"]


def test_analyze_listing_returns_per_image_results(
    client: TestClient, fetcher: FakeFetcher, auth_headers: dict
) -> None:
    fetcher.add("https://img.test/one.jpg", make_image((180, 150, 120), pattern=1))
    fetcher.add("https://img.test/two.jpg", make_image((20, 60, 160), pattern=1))
    response = client.post(
        "/analyze-listing",
        json=payload("listing-images", ["https://img.test/one.jpg", "https://img.test/two.jpg"]),
        headers=auth_headers,
    )
    assert response.status_code == 200
    body = response.json()
    assert len(body["images"]) == 2
    assert [image["url"] for image in body["images"]] == ["https://img.test/one.jpg", "https://img.test/two.jpg"]
    for image in body["images"]:
        assert image["label"] in {"original", "fake_or_reused"}
        assert image["reasons"]
        assert image["duplicateOf"] is None
        assert image["phashMatch"] is False


def test_duplicate_photo_is_marked_per_image(
    client: TestClient, fetcher: FakeFetcher, auth_headers: dict
) -> None:
    fetcher.add("https://img.test/reused.jpg", make_image((30, 90, 160), pattern=1))
    client.post(
        "/index-listing",
        json={"listingId": "existing", "imageUrls": ["https://img.test/reused.jpg"]},
        headers=auth_headers,
    )
    body = client.post(
        "/analyze-listing",
        json=payload("new", ["https://img.test/reused.jpg"]),
        headers=auth_headers,
    ).json()
    assert body["images"][0]["label"] == "fake_or_reused"
    assert body["images"][0]["duplicateOf"] == "existing"
    assert body["images"][0]["similarity"] > 0.95
    assert body["images"][0]["phashMatch"] is True


def test_analyze_image_from_url(client: TestClient, fetcher: FakeFetcher, auth_headers: dict) -> None:
    fetcher.add("https://img.test/single.jpg", make_image((90, 120, 30), pattern=1))
    response = client.post(
        "/analyze-image",
        json={"imageUrl": "https://img.test/single.jpg"},
        headers=auth_headers,
    )
    assert response.status_code == 200
    body = response.json()
    assert body["label"] == "original"
    assert body["url"] == "https://img.test/single.jpg"
    assert body["reasons"]


def test_analyze_image_from_base64(client: TestClient, auth_headers: dict) -> None:
    encoded = base64.b64encode(png_bytes(make_image((120, 30, 90), pattern=1))).decode("ascii")
    response = client.post("/analyze-image", json={"imageBase64": encoded}, headers=auth_headers)
    assert response.status_code == 200
    assert response.json()["label"] == "original"


def test_analyze_image_requires_api_key(client: TestClient) -> None:
    response = client.post("/analyze-image", json={"imageBase64": "AAAA"})
    assert response.status_code == 401


def test_analyze_image_rejects_bad_payload(client: TestClient, auth_headers: dict) -> None:
    assert client.post("/analyze-image", json={}, headers=auth_headers).status_code == 422
    bad = client.post("/analyze-image", json={"imageBase64": "not-base64!"}, headers=auth_headers)
    assert bad.status_code == 422


def test_metrics_reads_owner_metadata_without_regenerating(settings, client: TestClient) -> None:
    settings.classifier_meta_path.parent.mkdir(parents=True, exist_ok=True)
    settings.classifier_meta_path.write_text(
        json.dumps(
            {
                "validation": {"samples": 23, "accuracy": 1.0},
                "test": {"samples": 23, "accuracy": 0.913, "precision": 1.0, "recall": 0.75, "f1": 0.8571, "rocAuc": 1.0},
            }
        )
    )
    body = client.get("/metrics").json()
    assert body["available"] is True
    assert body["test"]["accuracy"] == 0.913
    assert body["mode"] == "bootstrap"
    assert "23 images" in body["note"]


def test_metrics_prefer_the_loaded_checkpoint(service) -> None:
    service.classifier.model = object()
    service.classifier.version = "image-cnn-test-202612131541"
    service.classifier.trained_at = "2026-12-13T15:41:40+00:00"
    service.classifier.checkpoint_metrics = {
        "validation": {"samples": 30, "accuracy": 1.0},
        "test": {"samples": 30, "accuracy": 0.7667, "precision": 1.0, "recall": 0.5333, "f1": 0.6957},
    }
    body = service.metrics()
    assert body["available"] is True
    assert body["modelVersion"] == "image-cnn-test-202612131541"
    assert body["test"]["samples"] == 30
    assert body["test"]["accuracy"] == 0.7667
    assert "30 test images" in body["note"]
    assert body["source"].endswith("image_cnn.pt")
