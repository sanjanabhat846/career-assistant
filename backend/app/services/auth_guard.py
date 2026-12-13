"""Backend authentication & user-ownership validation for Firebase ID tokens."""

from dataclasses import dataclass
from typing import Awaitable, Callable, Optional

import httpx


@dataclass(frozen=True)
class AuthenticatedUser:
    uid: str
    email: Optional[str] = None


class AuthVerificationError(Exception):
    """Raised when authentication fails (401) or ownership mismatches (403)."""

    def __init__(self, status_code: int, code: str, detail: str) -> None:
        super().__init__(detail)
        self.status_code = status_code
        self.code = code
        self.detail = detail


TokenVerifier = Callable[[str], Awaitable[AuthenticatedUser]]


async def verify_firebase_id_token_via_rest(
    id_token: str,
    *,
    firebase_web_api_key: str,
) -> AuthenticatedUser:
    """Verifies a Firebase Auth ID token using Google Identity Toolkit REST API."""
    if not firebase_web_api_key.strip():
        raise AuthVerificationError(
            status_code=503,
            code="auth_verifier_not_configured",
            detail=(
                "Backend Firebase token verification requires "
                "FIREBASE_WEB_API_KEY to be configured in backend/.env."
            ),
        )

    url = (
        "https://identitytoolkit.googleapis.com/v1/accounts:lookup"
        f"?key={firebase_web_api_key}"
    )
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.post(url, json={"idToken": id_token})
    except httpx.HTTPError as exc:
        raise AuthVerificationError(
            status_code=502,
            code="auth_upstream_error",
            detail=f"Failed to verify Firebase token: {exc}",
        ) from exc

    if resp.status_code >= 400:
        raise AuthVerificationError(
            status_code=401,
            code="invalid_token",
            detail="Invalid or expired Firebase authentication token.",
        )

    users = resp.json().get("users", [])
    if not users:
        raise AuthVerificationError(
            status_code=401,
            code="invalid_token",
            detail="Authenticated Firebase user not found.",
        )

    first = users[0]
    uid = str(first.get("localId") or "").strip()
    if not uid:
        raise AuthVerificationError(
            status_code=401,
            code="invalid_token",
            detail="Firebase token did not contain a valid user ID.",
        )
    return AuthenticatedUser(uid=uid, email=first.get("email"))


async def enforce_user_ownership(
    *,
    authorization_header: Optional[str],
    claimed_user_id: Optional[str],
    require_auth: bool,
    verifier: TokenVerifier,
    allow_unverified_when_optional: bool = False,
) -> Optional[AuthenticatedUser]:
    """Validates Bearer token and ensures claimed_user_id matches token uid."""
    token: Optional[str] = None
    if authorization_header and authorization_header.strip():
        parts = authorization_header.strip().split(" ", 1)
        if len(parts) != 2 or parts[0].lower() != "bearer" or not parts[1].strip():
            raise AuthVerificationError(
                status_code=401,
                code="invalid_authorization_header",
                detail="Authorization header must use Bearer <token> format.",
            )
        token = parts[1].strip()

    if token is None:
        if require_auth:
            raise AuthVerificationError(
                status_code=401,
                code="authentication_required",
                detail="Authentication token is required for this endpoint.",
            )
        return None

    if not require_auth and allow_unverified_when_optional:
        return None

    user = await verifier(token)
    if claimed_user_id and claimed_user_id.strip() != user.uid:
        raise AuthVerificationError(
            status_code=403,
            code="ownership_mismatch",
            detail="Access denied: you cannot access another user's records.",
        )
    return user
