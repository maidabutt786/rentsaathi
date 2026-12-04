"""Private landlord document uploads backed by authenticated Cloudinary assets."""
from __future__ import annotations

import json
import logging
import uuid

import cloudinary
import firebase_admin
from cloudinary import uploader
from cloudinary.exceptions import Error as CloudinaryError
from cloudinary.utils import cloudinary_url
from fastapi import HTTPException, UploadFile
from firebase_admin import auth as firebase_auth
from firebase_admin import credentials, firestore
from google.api_core.exceptions import GoogleAPIError
from google.auth.exceptions import GoogleAuthError

from .config import Settings

logger = logging.getLogger("rentsaathi.ai.verification")

MAX_DOCUMENT_BYTES = 10 * 1024 * 1024
ALLOWED_DOCUMENT_TYPES = {
    "image/jpeg",
    "image/png",
    "image/webp",
    "application/pdf",
}


def _firebase_app(settings: Settings) -> firebase_admin.App:
    if not settings.firebase_project_id:
        raise HTTPException(status_code=503, detail="Verification service Firebase project is not configured.")

    try:
        return firebase_admin.get_app("verification")
    except ValueError:
        try:
            if settings.firebase_service_account_json:
                service_account = json.loads(settings.firebase_service_account_json)
                credential = credentials.Certificate(service_account)
            else:
                credential = credentials.ApplicationDefault()
            return firebase_admin.initialize_app(
                credential,
                {"projectId": settings.firebase_project_id},
                name="verification",
            )
        except (ValueError, GoogleAuthError) as error:
            logger.error("Firebase Admin credentials are unavailable: %s", error)
            raise HTTPException(status_code=503, detail="Verification service Firebase credentials are not configured.") from error


def _landlord_uid(token: str, settings: Settings) -> str:
    app = _firebase_app(settings)
    try:
        claims = firebase_auth.verify_id_token(token, app=app, check_revoked=True)
    except (firebase_auth.InvalidIdTokenError, ValueError) as error:
        raise HTTPException(status_code=401, detail="Your sign-in has expired. Sign in again.") from error
    except firebase_auth.CertificateFetchError as error:
        logger.error("Could not fetch Firebase token verification certificates: %s", error)
        raise HTTPException(status_code=503, detail="Firebase sign-in verification is temporarily unavailable.") from error

    uid = claims.get("uid")
    if not uid:
        raise HTTPException(status_code=401, detail="The Firebase sign-in token has no user ID.")

    try:
        user = firestore.client(app=app).collection("users").document(uid).get()
    except (GoogleAPIError, GoogleAuthError) as error:
        logger.exception("Could not verify landlord profile")
        raise HTTPException(status_code=503, detail="Could not verify your landlord account.") from error
    profile = user.to_dict() if user.exists else None
    if not profile or profile.get("role") != "landlord" or profile.get("suspended"):
        raise HTTPException(status_code=403, detail="Only landlord accounts can submit verification documents.")
    return uid


def upload_private_verification_document(file: UploadFile, token: str, settings: Settings) -> str:
    uid = _landlord_uid(token, settings)
    if file.content_type not in ALLOWED_DOCUMENT_TYPES:
        raise HTTPException(status_code=415, detail="Use JPG, PNG, WebP or PDF documents.")
    if not settings.cloudinary_cloud_name or not settings.cloudinary_api_key or not settings.cloudinary_api_secret:
        raise HTTPException(status_code=503, detail="Private document storage is not configured on the server.")

    file.file.seek(0, 2)
    size = file.file.tell()
    file.file.seek(0)
    if size > MAX_DOCUMENT_BYTES:
        raise HTTPException(status_code=413, detail="Keep each verification document under 10 MB.")

    cloudinary.config(
        cloud_name=settings.cloudinary_cloud_name,
        api_key=settings.cloudinary_api_key,
        api_secret=settings.cloudinary_api_secret,
        secure=True,
    )
    public_id = f"landlord-verification/{uid}/{uuid.uuid4().hex}"
    try:
        asset = uploader.upload(
            file.file,
            public_id=public_id,
            resource_type="auto",
            type="authenticated",
            overwrite=False,
            unique_filename=False,
            allowed_formats=["jpg", "jpeg", "png", "webp", "pdf"],
        )
        url, _ = cloudinary_url(
            asset["public_id"],
            resource_type=asset["resource_type"],
            type="authenticated",
            version=asset.get("version"),
            format=asset.get("format"),
            sign_url=True,
            secure=True,
        )
    except CloudinaryError as error:
        logger.error("Cloudinary private document upload failed: %s", error)
        raise HTTPException(status_code=502, detail="Private document upload failed. Try again.") from error

    return url
