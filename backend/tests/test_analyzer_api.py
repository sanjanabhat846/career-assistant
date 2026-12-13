"""Tests for the FastAPI AI Resume & ATS Compatibility Checker."""

from typing import Any
from fastapi.testclient import TestClient

from app.config import Settings
from app.main import create_app
from app.providers.base import LLMProvider, LLMUpstreamError
from app.providers.llm_providers import (
    AnthropicProvider,
    GeminiProvider,
    OpenAICompatibleProvider,
    create_llm_provider,
)


def _unconfigured_settings() -> Settings:
    return Settings(
        llm_provider="openai",
        llm_api_key="",
        llm_model="gpt-4o-mini",
        llm_base_url="",
        llm_timeout_seconds=30.0,
        allowed_origins=["*"],
    )


def _configured_settings(provider: str = "openai") -> Settings:
    return Settings(
        llm_provider=provider,
        llm_api_key="test-secret-key",
        llm_model="gpt-4o-mini",
        llm_base_url="",
        llm_timeout_seconds=30.0,
        allowed_origins=["*"],
    )


class _FakeLLMProvider(LLMProvider):
    provider_name = "mock-llm"
    model_name = "mock-model"

    def __init__(self, response: dict[str, Any] | Exception) -> None:
        self._response = response

    async def generate_json(
        self,
        *,
        system_prompt: str,
        user_prompt: str,
    ) -> dict[str, Any]:
        if isinstance(self._response, Exception):
            raise self._response
        return dict(self._response)


def _valid_llm_payload() -> dict[str, Any]:
    return {
        "overall_score": 82,
        "ats_score": 78,
        "ats_breakdown": {
            "section_completeness": 85,
            "keyword_relevance": 80,
            "job_description_alignment": 74,
            "readability": 84,
            "formatting_compatibility": 80,
            "skills_relevance": 79,
        },
        "section_feedback": {
            "education": "B.Tech degree is clearly listed with graduation year.",
            "skills": "Core backend and Flutter skills are concise and scannable.",
            "experience": "Lists engineering role; add quantified impact metrics.",
            "projects": "Includes relevant software projects with clear tech stack.",
            "certifications": "No certifications listed; optional unless role requires one.",
        },
        "strengths": [
            "Clear technical skills section with Python, Flutter, and SQL.",
            "Well-structured education and project descriptions.",
        ],
        "weaknesses": [
            "Experience bullets lack measurable outcomes such as latency or revenue impact.",
        ],
        "missing_sections": ["Certifications"],
        "grammar_and_writing_suggestions": [
            "Replace passive phrasing 'Worked on API' with 'Designed and shipped REST APIs'.",
        ],
        "formatting_and_readability_issues": [
            "Use consistent bullet punctuation across all experience entries.",
        ],
        "actionable_suggestions": [
            "Quantify results in at least 2 experience bullets.",
            "Include target job-description keywords where genuinely applicable.",
        ],
        "matched_keywords": ["python", "flutter", "sql", "api"],
        "missing_keywords": ["docker", "ci/cd"],
    }


def test_health_reports_unconfigured_without_leaking_keys() -> None:
    app = create_app(settings_loader=_unconfigured_settings)
    client = TestClient(app)

    resp = client.get("/health")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["llm_configured"] is False
    assert body["provider"] == "openai"


def test_analyze_returns_503_when_llm_key_is_missing() -> None:
    app = create_app(settings_loader=_unconfigured_settings)
    client = TestClient(app)

    resp = client.post(
        "/api/v1/analyze-resume",
        json={
            "resume_text": (
                "Priya Sharma\nEducation: B.Tech CS\nSkills: Python, SQL, API\n"
                "Projects: Built Career Assistant mobile app."
            ),
        },
    )
    assert resp.status_code == 503
    body = resp.json()
    assert body["code"] == "llm_not_configured"


def test_analyze_returns_validated_structured_json_with_provider() -> None:
    fake = _FakeLLMProvider(_valid_llm_payload())
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/analyze-resume",
        json={
            "file_name": "priya_cv.pdf",
            "resume_text": (
                "Priya Sharma\npriya@example.com\nEducation: B.Tech CS\n"
                "Skills: Python, Flutter, SQL, API\n"
                "Experience: Software Engineer at Acme\n"
                "Projects: Career Assistant"
            ),
            "job_description": "Looking for Python, Flutter, SQL, Docker engineer.",
        },
    )

    assert resp.status_code == 200
    data = resp.json()
    assert data["overall_score"] == 82
    assert data["ats_score"] == 78
    assert data["ats_breakdown"]["job_description_alignment"] == 74
    assert data["section_feedback"]["skills"].startswith("Core backend")
    assert data["missing_sections"] == ["Certifications"]
    assert data["provider"] == "mock-llm"
    assert "never" in data["disclaimer"].lower() or "fabricated" in data["disclaimer"].lower()


def test_analyze_rejects_short_resume_text() -> None:
    fake = _FakeLLMProvider(_valid_llm_payload())
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/analyze-resume",
        json={"resume_text": "Too short"},
    )
    assert resp.status_code == 422


def test_analyze_returns_502_when_llm_returns_invalid_schema() -> None:
    bad_payload = _valid_llm_payload()
    bad_payload["overall_score"] = 145  # invalid > 100
    fake = _FakeLLMProvider(bad_payload)
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/analyze-resume",
        json={
            "resume_text": (
                "Priya Sharma\nEducation: B.Tech CS\nSkills: Python, SQL, API\n"
                "Projects: Built Career Assistant mobile app."
            ),
        },
    )
    assert resp.status_code == 502
    assert resp.json()["code"] == "llm_invalid_response"


def test_analyze_returns_502_on_upstream_error() -> None:
    fake = _FakeLLMProvider(LLMUpstreamError("Upstream timeout"))
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/analyze-resume",
        json={
            "resume_text": (
                "Priya Sharma\nEducation: B.Tech CS\nSkills: Python, SQL, API\n"
                "Projects: Built Career Assistant mobile app."
            ),
        },
    )
    assert resp.status_code == 502
    assert resp.json()["code"] == "llm_upstream_error"


def test_provider_factory_supports_swappable_providers() -> None:
    assert isinstance(
        create_llm_provider(_configured_settings("openai")),
        OpenAICompatibleProvider,
    )
    assert isinstance(
        create_llm_provider(_configured_settings("gemini")),
        GeminiProvider,
    )
    assert isinstance(
        create_llm_provider(_configured_settings("anthropic")),
        AnthropicProvider,
    )
