from io import BytesIO

import pytest
from fastapi import HTTPException, UploadFile
from starlette.datastructures import Headers

from app.config import Settings
from app.verification import MAX_DOCUMENT_BYTES, _landlord_uid, upload_private_verification_document


def make_upload_file(content: bytes, content_type: str = "application/pdf") -> UploadFile:
    return UploadFile(
        filename="proof.pdf",
        file=BytesIO(content),
        headers=Headers({"content-type": content_type}),
    )


def configured_settings() -> Settings:
    return Settings(
        cloudinary_cloud_name="demo-cloud",
        cloudinary_api_key="test-key",
        cloudinary_api_secret="test-secret",
    )


def test_firebase_identity_must_have_landlord_profile(monkeypatch) -> None:
    class UserSnapshot:
        exists = True

        def to_dict(self):
            return {"role": "student"}

    class UserDocument:
        def get(self):
            return UserSnapshot()

    class UserCollection:
        def document(self, uid):
            assert uid == "account-uid"
            return UserDocument()

    class FirestoreClient:
        def collection(self, name):
            assert name == "users"
            return UserCollection()

    monkeypatch.setattr("app.verification._firebase_app", lambda settings: object())
    monkeypatch.setattr(
        "app.verification.firebase_auth.verify_id_token",
        lambda token, app, check_revoked: {"uid": "account-uid"},
    )
    monkeypatch.setattr("app.verification.firestore.client", lambda app: FirestoreClient())

    with pytest.raises(HTTPException) as error:
        _landlord_uid("firebase-token", Settings())

    assert error.value.status_code == 403


def test_firebase_identity_accepts_landlord_profile(monkeypatch) -> None:
    class UserSnapshot:
        exists = True

        def to_dict(self):
            return {"role": "landlord"}

    class UserDocument:
        def get(self):
            return UserSnapshot()

    class UserCollection:
        def document(self, uid):
            return UserDocument()

    class FirestoreClient:
        def collection(self, name):
            return UserCollection()

    monkeypatch.setattr("app.verification._firebase_app", lambda settings: object())
    monkeypatch.setattr(
        "app.verification.firebase_auth.verify_id_token",
        lambda token, app, check_revoked: {"uid": "landlord-uid"},
    )
    monkeypatch.setattr("app.verification.firestore.client", lambda app: FirestoreClient())

    assert _landlord_uid("firebase-token", Settings()) == "landlord-uid"


def test_verification_document_is_uploaded_as_authenticated_asset(monkeypatch) -> None:
    monkeypatch.setattr("app.verification._landlord_uid", lambda token, settings: "landlord-uid")
    uploaded = {}

    def fake_upload(file, **options):
        uploaded.update(options)
        return {
            "public_id": options["public_id"],
            "resource_type": "image",
            "version": 12345,
            "format": "pdf",
        }

    monkeypatch.setattr("app.verification.uploader.upload", fake_upload)
    url = upload_private_verification_document(make_upload_file(b"document"), "firebase-token", configured_settings())

    assert uploaded["type"] == "authenticated"
    assert uploaded["public_id"].startswith("landlord-verification/landlord-uid/")
    assert "/image/authenticated/s--" in url
    assert url.endswith(".pdf")


def test_verification_document_rejects_unsupported_content_type(monkeypatch) -> None:
    monkeypatch.setattr("app.verification._landlord_uid", lambda token, settings: "landlord-uid")

    with pytest.raises(HTTPException) as error:
        upload_private_verification_document(
            make_upload_file(b"not-a-document", "text/plain"),
            "firebase-token",
            configured_settings(),
        )

    assert error.value.status_code == 415


def test_verification_document_enforces_ten_megabyte_limit(monkeypatch) -> None:
    monkeypatch.setattr("app.verification._landlord_uid", lambda token, settings: "landlord-uid")

    with pytest.raises(HTTPException) as error:
        upload_private_verification_document(
            make_upload_file(b"x" * (MAX_DOCUMENT_BYTES + 1)),
            "firebase-token",
            configured_settings(),
        )

    assert error.value.status_code == 413
