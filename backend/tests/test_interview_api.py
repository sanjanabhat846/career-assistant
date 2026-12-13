"""Tests for Phase 8 AI Interview Preparation endpoints."""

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


def _sample_questions_payload() -> dict[str, Any]:
    return {
        "technical_questions": [
            {
                "id": "tech_1",
                "category": "technical",
                "question_type": "open_ended",
                "question": "How do you structure state management in a multi-tab Flutter app?",
                "project_reference": None,
                "options": [],
                "correct_option_index": None,
                "focus_area": "Flutter State Management",
            },
            {
                "id": "tech_2",
                "category": "technical",
                "question_type": "mcq",
                "question": "Which HTTP status code indicates a missing backend LLM configuration?",
                "project_reference": None,
                "options": ["200", "404", "503", "301"],
                "correct_option_index": 2,
                "focus_area": "REST API Design",
            },
        ],
        "project_questions": [
            {
                "id": "proj_1",
                "category": "project",
                "question_type": "open_ended",
                "question": "In your Resume Matcher project, how did you handle scanned PDFs?",
                "project_reference": "Resume Matcher App",
                "options": [],
                "correct_option_index": None,
                "focus_area": "PDF Parsing & Error Handling",
            },
        ],
        "hr_questions": [
            {
                "id": "hr_1",
                "category": "hr",
                "question_type": "open_ended",
                "question": "Tell me about a time you resolved a technical disagreement on a team.",
                "project_reference": None,
                "options": [],
                "correct_option_index": None,
                "focus_area": "Collaboration & Conflict Resolution",
            },
        ],
    }


def _sample_evaluation_payload() -> dict[str, Any]:
    return {
        "score": 85,
        "is_correct": None,
        "feedback": "Clear explanation covering Provider state separation and testability.",
        "strengths": ["Mentioned ChangeNotifier separation and widget testability."],
        "improvement_suggestions": ["Give a brief example of avoiding unnecessary rebuilds."],
        "sample_strong_points": ["Selector/Consumer scoping", "Dispose lifecycle"],
    }


def test_interview_endpoints_return_503_when_llm_not_configured() -> None:
    app = create_app(settings_loader=_unconfigured_settings)
    client = TestClient(app)

    gen_resp = client.post(
        "/api/v1/interview/generate",
        json={
            "resume_text": "Priya Sharma\nProjects: Resume Matcher App in Flutter.",
            "target_role": "Flutter Developer",
        },
    )
    assert gen_resp.status_code == 503
    assert gen_resp.json()["code"] == "llm_not_configured"

    eval_resp = client.post(
        "/api/v1/interview/evaluate",
        json={
            "question": "How do you manage state in Flutter?",
            "category": "technical",
            "user_answer": "I use ChangeNotifier with Provider.",
        },
    )
    assert eval_resp.status_code == 503
    assert eval_resp.json()["code"] == "llm_not_configured"


def test_generate_interview_returns_technical_project_hr_and_mcq_questions() -> None:
    fake = _FakeLLMProvider(_sample_questions_payload())
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/interview/generate",
        json={
            "resume_text": (
                "Priya Sharma\nSkills: Flutter, Dart, REST API\n"
                "Projects: Resume Matcher App"
            ),
            "target_role": "Flutter Developer",
            "parsed_resume": {
                "projects": ["Resume Matcher App"],
                "skills": ["Flutter", "Dart"],
            },
        },
    )
    assert resp.status_code == 200
    data = resp.json()
    assert len(data["technical_questions"]) == 2
    assert data["technical_questions"][1]["question_type"] == "mcq"
    assert data["project_questions"][0]["project_reference"] == "Resume Matcher App"
    assert len(data["hr_questions"]) == 1
    assert "not a guaranteed recruiter assessment" in data["disclaimer"].lower()


def test_evaluate_interview_answer_handles_mcq_and_open_ended() -> None:
    fake = _FakeLLMProvider(_sample_evaluation_payload())
    app = create_app(
        settings_loader=_configured_settings,
        provider_factory=lambda _s: fake,
    )
    client = TestClient(app)

    resp = client.post(
        "/api/v1/interview/evaluate",
        json={
            "question": "Which HTTP status code indicates a missing backend LLM configuration?",
            "category": "technical",
            "question_type": "mcq",
            "user_answer": "503",
            "options": ["200", "404", "503", "301"],
            "correct_option_index": 2,
            "selected_option_index": 2,
        },
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["score"] == 85
    assert data["is_correct"] is True
    assert "not a guaranteed recruiter assessment" in data["disclaimer"].lower()
