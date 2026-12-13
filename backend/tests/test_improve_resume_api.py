"""Tests for Phase 6 AI Resume Improvement endpoint and schema validation."""

from typing import Any
from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app
from app.providers.base import LLMProvider


def _unconfigured_settings() -> Settings:
    return Settings(
        llm_provider="openai",
        llm_api_key="",
        llm_model="gpt-4o-mini",
        llm_base_url="",
        llm_timeout_seconds=30.0,
        allowed_origins=["*"],
    )


def _configured_settings() -> Settings:
    return Settings(
        llm_provider="openai",
        llm_api_key="test-secret-key",
        llm_model="gpt-4o-mini",
        llm_base_url="",
        llm_timeout_seconds=30.0,
        allowed_origins=["*"],
    )


class _FakeLLMProvider(LLMProvider):
    provider_name = "mock-llm"
    model_name = "mock-model"

    def __init__(self, response: dict[str, Any]) -> None:
        self._response = response

    async def generate_json(
        self,
        *,
        system_prompt: str,
        user_prompt: str,
    ) -> dict[str, Any]:
        return dict(self._response)


def _valid_improve_payload() -> dict[str, Any]:
    return {
        "improved_summary": (
            "Computer Science graduate experienced in building Flutter mobile "
            "applications and Python REST APIs."
        ),
        "suggestions": [
            {
                "id": "sug_1",
                "category": "summary",
                "title": "Sharpen Professional Summary",
                "original_text": "I am a CS student looking for software jobs.",
                "improved_text": (
                    "Computer Science graduate experienced in building Flutter "
                    "mobile applications and Python REST APIs."
                ),
                "reason": "Focuses immediately on verified technical strengths.",
                "action_verbs_suggested": ["Built", "Developed"],
                "factual_preservation_note": "Retains CS background, Flutter, and Python only.",
            },
            {
                "id": "sug_2",
                "category": "project",
                "title": "Strengthen Project Description",
                "original_text": "Did a resume matcher project in Flutter.",
                "improved_text": (
                    "Engineered a cross-platform Resume Matcher application in "
                    "Flutter to extract PDF text and evaluate company skill alignment."
                ),
                "reason": "Replaces passive verb 'Did' with 'Engineered' and clarifies scope.",
                "action_verbs_suggested": ["Engineered", "Implemented"],
                "factual_preservation_note": "No metrics or unmentioned tools added.",
            },
            {
                "id": "sug_3",
                "category": "internship",
                "title": "Improve Internship Bullet",
                "original_text": "Helped with backend APIs during internship.",
                "improved_text": (
                    "Developed and tested Python REST API endpoints during "
                    "software engineering internship."
                ),
                "reason": "Clarifies technical ownership without inventing metrics.",
                "action_verbs_suggested": ["Developed", "Tested"],
                "factual_preservation_note": "Preserves internship scope without fabricated numbers.",
            },
        ],
        "grammar_and_readability_notes": [
            "Maintain consistent past-tense action verbs across completed projects and internships."
        ],
        "role_specific_tips": [
            "Highlight Flutter state management and REST API integration clearly for Flutter Developer roles."
        ],
    }


def test_improve_resume_returns_503_when_llm_not_configured() -> None:
    app = create_app(settings_loader=_unconfigured_settings)
    client = TestClient(app)

    resp = client.post(
        "/api/v1/improve-resume",
        json={
            "resume_text": "I am a CS student. Did a resume matcher project in Flutter.",
            "target_role": "Flutter Developer",
        },
    )
    assert resp.status_code == 503
    assert resp.json()["code"] == "llm_not_configured"


def test_improve_resume_returns_validated_before_after_suggestions() -> None:
    fake = _FakeLLMProvider(_valid_improve_payload())
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/improve-resume",
        json={
            "resume_text": (
                "I am a CS student looking for software jobs.\n"
                "Did a resume matcher project in Flutter.\n"
                "Helped with backend APIs during internship."
            ),
            "target_role": "Flutter Developer",
        },
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["target_role"] == "Flutter Developer"
    assert len(data["suggestions"]) == 3
    assert data["suggestions"][0]["category"] == "summary"
    assert data["suggestions"][1]["action_verbs_suggested"] == [
        "Engineered",
        "Implemented",
    ]
    assert "invented" in data["disclaimer"].lower()


def test_improve_resume_rejects_short_text_with_422() -> None:
    fake = _FakeLLMProvider(_valid_improve_payload())
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/improve-resume",
        json={"resume_text": "Too short"},
    )
    assert resp.status_code == 422


def test_improve_resume_returns_502_on_invalid_llm_schema() -> None:
    bad = _valid_improve_payload()
    bad["suggestions"] = []  # min_length=1 violated
    fake = _FakeLLMProvider(bad)
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/improve-resume",
        json={
            "resume_text": "I am a CS student. Did a resume matcher project in Flutter."
        },
    )
    assert resp.status_code == 502
    assert resp.json()["code"] == "llm_invalid_response"
