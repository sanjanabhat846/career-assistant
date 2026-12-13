"""AI interview preparation service using the configured external LLM provider."""

import json
from typing import Any
from pydantic import ValidationError

from ..data.role_profiles import ROLE_PROFILES
from ..models import (
    EvaluateInterviewAnswerRequest,
    EvaluateInterviewAnswerResponse,
    GenerateInterviewRequest,
    GenerateInterviewResponse,
)
from ..providers.base import LLMProvider, LLMResponseValidationError

_GENERATE_SYSTEM_PROMPT = """You are an experienced technical interviewer and HR coach.
Generate tailored interview preparation questions grounded strictly in the candidate's resume, individual projects, and selected job role.

RULES:
1. Return separate arrays for `technical_questions`, `project_questions`, and `hr_questions`.
2. Include at least one `mcq` question (with 4 concise options and `correct_option_index` 0..3) in `technical_questions`, alongside `open_ended` questions.
3. For `project_questions`, reference specific projects mentioned in the resume (`project_reference`) and never invent projects not in the resume.
4. For `hr_questions`, focus on teamwork, conflict resolution, learning agility, ownership, and career motivation.
5. Return ONLY valid JSON matching the requested schema.
"""

_EVALUATE_SYSTEM_PROMPT = """You are a constructive interview practice coach evaluating a candidate's practice answer.

RULES:
1. Score the answer fairly from 0 to 100 for clarity, technical/behavioral depth, and relevance to the question.
2. Provide honest, actionable feedback, strengths, improvement_suggestions, and sample_strong_points.
3. Never invent candidate work experience or claim this evaluation guarantees recruiter or hiring outcomes.
4. Return ONLY valid JSON matching the requested schema.
"""


def _build_generate_prompt(request: GenerateInterviewRequest) -> str:
    profile = next(
        (
            p
            for name, p in ROLE_PROFILES.items()
            if name.lower() == request.target_role.strip().lower()
        ),
        None,
    )
    role_skills = (
        list(profile.required_skills) if profile is not None else []
    )
    projects = (
        request.parsed_resume.projects
        if request.parsed_resume is not None
        else []
    )

    schema_template = {
        "technical_questions": [
            {
                "id": "tech_1",
                "category": "technical",
                "question_type": "open_ended or mcq",
                "question": "Role & resume-aligned technical question",
                "project_reference": None,
                "options": ["Option A", "Option B", "Option C", "Option D (only if mcq, else [])"],
                "correct_option_index": "0..3 if mcq else null",
                "focus_area": "Skill or topic tested",
            }
        ],
        "project_questions": [
            {
                "id": "proj_1",
                "category": "project",
                "question_type": "open_ended",
                "question": "Architecture/trade-off question about a specific resume project",
                "project_reference": "Exact project name/summary from resume",
                "options": [],
                "correct_option_index": None,
                "focus_area": "Project ownership & design",
            }
        ],
        "hr_questions": [
            {
                "id": "hr_1",
                "category": "hr",
                "question_type": "open_ended",
                "question": "Behavioral or HR interview question",
                "project_reference": None,
                "options": [],
                "correct_option_index": None,
                "focus_area": "Communication / Teamwork / Ownership",
            }
        ],
    }

    return (
        f"REQUIRED JSON SCHEMA:\n{json.dumps(schema_template, indent=2)}\n\n"
        f"TARGET ROLE: {request.target_role}\n"
        f"ROLE CORE SKILLS: {', '.join(role_skills) if role_skills else 'General software engineering'}\n"
        f"QUESTIONS PER SECTION: {request.question_count_per_section}\n"
        f"EXTRACTED PROJECTS: {json.dumps(projects)}\n\n"
        f"RESUME TEXT:\n{request.resume_text}"
    )


def _build_evaluate_prompt(request: EvaluateInterviewAnswerRequest) -> str:
    schema_template = {
        "score": "int 0..100",
        "is_correct": "bool if mcq else null",
        "feedback": "clear, constructive overall evaluation",
        "strengths": ["what the candidate did well"],
        "improvement_suggestions": ["specific ways to improve the answer"],
        "sample_strong_points": ["key points an ideal answer would cover"],
    }

    mcq_block = ""
    if request.question_type == "mcq":
        mcq_block = (
            f"\nMCQ OPTIONS: {json.dumps(request.options)}\n"
            f"CORRECT OPTION INDEX: {request.correct_option_index}\n"
            f"SELECTED OPTION INDEX: {request.selected_option_index}\n"
        )

    return (
        f"REQUIRED JSON SCHEMA:\n{json.dumps(schema_template, indent=2)}\n\n"
        f"TARGET ROLE: {request.target_role or 'General'}\n"
        f"CATEGORY: {request.category}\n"
        f"QUESTION TYPE: {request.question_type}\n"
        f"QUESTION: {request.question}{mcq_block}\n"
        f"CANDIDATE ANSWER:\n{request.user_answer}\n\n"
        f"RESUME CONTEXT (optional):\n{(request.resume_context or '').strip() or 'Not provided'}"
    )


class InterviewPrepService:
    """Generates interview questions and evaluates practice answers via [LLMProvider]."""

    def __init__(self, provider: LLMProvider) -> None:
        self._provider = provider

    async def generate_questions(
        self,
        request: GenerateInterviewRequest,
    ) -> GenerateInterviewResponse:
        raw_json: dict[str, Any] = await self._provider.generate_json(
            system_prompt=_GENERATE_SYSTEM_PROMPT,
            user_prompt=_build_generate_prompt(request),
        )

        raw_json["target_role"] = request.target_role.strip()
        raw_json["provider"] = self._provider.provider_name
        raw_json["model"] = self._provider.model_name
        raw_json.setdefault(
            "disclaimer",
            "Practice questions and AI evaluations are for interview preparation only "
            "and are not a guaranteed recruiter assessment.",
        )

        try:
            return GenerateInterviewResponse.model_validate(raw_json)
        except ValidationError as exc:
            raise LLMResponseValidationError(
                f"External LLM returned invalid interview questions: {exc.errors()}"
            ) from exc

    async def evaluate_answer(
        self,
        request: EvaluateInterviewAnswerRequest,
    ) -> EvaluateInterviewAnswerResponse:
        raw_json: dict[str, Any] = await self._provider.generate_json(
            system_prompt=_EVALUATE_SYSTEM_PROMPT,
            user_prompt=_build_evaluate_prompt(request),
        )

        if (
            request.question_type == "mcq"
            and request.correct_option_index is not None
            and request.selected_option_index is not None
        ):
            raw_json["is_correct"] = (
                request.selected_option_index == request.correct_option_index
            )

        raw_json["provider"] = self._provider.provider_name
        raw_json["model"] = self._provider.model_name
        raw_json.setdefault(
            "disclaimer",
            "AI-generated practice evaluation is for self-study only and is not a "
            "guaranteed recruiter assessment.",
        )

        try:
            return EvaluateInterviewAnswerResponse.model_validate(raw_json)
        except ValidationError as exc:
            raise LLMResponseValidationError(
                f"External LLM returned invalid evaluation response: {exc.errors()}"
            ) from exc
