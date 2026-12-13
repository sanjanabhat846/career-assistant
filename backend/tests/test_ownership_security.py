"""Tests for Phase 10 backend authentication & user ownership validation."""

from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app
from app.services.auth_guard import AuthVerificationError, AuthenticatedUser


def _auth_required_settings() -> Settings:
    return Settings(
        llm_provider="openai",
        llm_api_key="",
        llm_model="gpt-4o-mini",
        llm_base_url="",
        llm_timeout_seconds=30.0,
        allowed_origins=["*"],
        require_auth=True,
        firebase_web_api_key="test-web-key",
    )


async def _fake_verifier(token: str) -> AuthenticatedUser:
    if token == "token-user-a":
        return AuthenticatedUser(uid="user_a", email="a@example.com")
    raise AuthVerificationError(
        status_code=401,
        code="invalid_token",
        detail="Invalid token.",
    )


def test_ownership_endpoint_rejects_unauthenticated_and_cross_user_access() -> None:
    app = create_app(
        settings_loader=_auth_required_settings,
        token_verifier=_fake_verifier,
    )
    client = TestClient(app)

    # 1. Missing Authorization header -> 401
    missing = client.get("/api/v1/users/user_a/access-check")
    assert missing.status_code == 401

    # 2. Cross-user access (user_a token requesting user_b) -> 403
    forbidden = client.get(
        "/api/v1/users/user_b/access-check",
        headers={"Authorization": "Bearer token-user-a"},
    )
    assert forbidden.status_code == 403
    assert forbidden.json()["code"] == "ownership_mismatch"

    # 3. Matching user_a token requesting user_a -> 200
    ok = client.get(
        "/api/v1/users/user_a/access-check",
        headers={"Authorization": "Bearer token-user-a"},
    )
    assert ok.status_code == 200
    assert ok.json() == {"authorized": True, "uid": "user_a"}


def test_protected_endpoint_enforces_token_and_x_user_id_when_require_auth() -> None:
    app = create_app(
        settings_loader=_auth_required_settings,
        token_verifier=_fake_verifier,
    )
    client = TestClient(app)

    # Missing token when REQUIRE_AUTH=true -> 401
    resp_401 = client.post(
        "/api/v1/job-match",
        json={
            "resume_text": "Priya Sharma\nProjects: Built Flutter app.",
            "target_role": "Flutter Developer",
        },
    )
    assert resp_401.status_code == 401

    # Spoofed X-User-Id header mismatching token uid -> 403
    resp_403 = client.post(
        "/api/v1/job-match",
        headers={
            "Authorization": "Bearer token-user-a",
            "X-User-Id": "user_b",
        },
        json={
            "resume_text": "Priya Sharma\nProjects: Built Flutter app.",
            "target_role": "Flutter Developer",
        },
    )
    assert resp_403.status_code == 403

    # Valid token + matching X-User-Id -> 200
    resp_200 = client.post(
        "/api/v1/job-match",
        headers={
            "Authorization": "Bearer token-user-a",
            "X-User-Id": "user_a",
        },
        json={
            "resume_text": "Priya Sharma\nProjects: Built Flutter app.",
            "target_role": "Flutter Developer",
        },
    )
    assert resp_200.status_code == 200


def test_optional_auth_does_not_fail_with_503_when_firebase_web_api_key_missing() -> None:
    def _optional_auth_no_key() -> Settings:
        return Settings(
            llm_provider="openai",
            llm_api_key="",
            llm_model="gpt-4o-mini",
            llm_base_url="",
            llm_timeout_seconds=30.0,
            allowed_origins=["*"],
            require_auth=False,
            firebase_web_api_key="",
        )

    app = create_app(settings_loader=_optional_auth_no_key)
    client = TestClient(app)

    resp = client.post(
        "/api/v1/job-match",
        headers={
            "Authorization": "Bearer client-token-present",
            "X-User-Id": "user_a",
        },
        json={
            "resume_text": "Priya Sharma\nProjects: Built Flutter app.",
            "target_role": "Flutter Developer",
        },
    )
    assert resp.status_code == 200
