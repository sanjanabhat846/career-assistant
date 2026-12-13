"""Orchestrates grounded AI resume & ATS compatibility analysis."""

import json
from typing import Any
from pydantic import ValidationError

from ..models import AnalyzeResumeRequest, ResumeAnalysisResponse
from ..providers.base import LLMProvider, LLMResponseValidationError
from .ats_heuristics import AtsSignals, extract_ats_signals

_SYSTEM_PROMPT = """You are an expert career coach and ATS (Applicant Tracking System) evaluator.
Analyze ONLY the resume text and optional job description provided by the user.

STRICT GROUNDING RULES:
1. NEVER fabricate, assume, or invent experience, degrees, certifications, job titles, employers, skills, or metrics that are NOT present in the provided resume text.
2. If a section (such as Experience, Projects, or Certifications) is missing or empty, state clearly that it was not detected and recommend adding it ONLY if the candidate actually has relevant work.
3. Return ONLY a valid JSON object matching the exact schema requested. Do not wrap in markdown or add prose outside JSON.
"""


def _build_user_prompt(
    request: AnalyzeResumeRequest,
    signals: AtsSignals,
) -> str:
    schema_template = {
        "overall_score": "int 0..100",
        "ats_score": "int 0..100",
        "ats_breakdown": {
            "section_completeness": "int 0..100",
            "keyword_relevance": "int 0..100",
            "job_description_alignment": "int 0..100",
            "readability": "int 0..100",
            "formatting_compatibility": "int 0..100",
            "skills_relevance": "int 0..100",
        },
        "section_feedback": {
            "education": "concise factual assessment",
            "skills": "concise factual assessment",
            "experience": "concise factual assessment",
            "projects": "concise factual assessment",
            "certifications": "concise factual assessment",
        },
        "strengths": ["list of concrete strengths grounded in the resume"],
        "weaknesses": ["list of concrete weaknesses grounded in the resume"],
        "missing_sections": ["missing standard resume sections"],
        "grammar_and_writing_suggestions": ["specific grammar/clarity improvements"],
        "formatting_and_readability_issues": ["specific ATS/formatting/readability issues"],
        "actionable_suggestions": ["prioritized actionable improvements"],
        "matched_keywords": ["keywords present in the resume"],
        "missing_keywords": ["relevant keywords missing compared to target role/JD"],
    }

    factual_context = {
        "file_name": request.file_name,
        "word_count": signals.word_count,
        "line_count": signals.line_count,
        "detected_sections": signals.detected_sections,
        "missing_sections": signals.missing_sections,
        "has_email": signals.has_email,
        "has_phone": signals.has_phone,
        "has_quantified_metrics": signals.has_quantified_metrics,
        "formatting_flags": signals.formatting_flags,
        "jd_matched_terms": signals.jd_matched_terms,
        "jd_missing_terms": signals.jd_missing_terms,
    }

    jd_block = (
        request.job_description.strip()
        if request.job_description and request.job_description.strip()
        else "None provided (evaluate general software/technical ATS alignment)."
    )

    return (
        f"REQUIRED JSON SCHEMA:\n{json.dumps(schema_template, indent=2)}\n\n"
        f"DETERMINISTIC PRE-CHECK SIGNALS:\n{json.dumps(factual_context, indent=2)}\n\n"
        f"TARGET JOB DESCRIPTION:\n{jd_block}\n\n"
        f"EXTRACTED RESUME TEXT:\n{request.resume_text}"
    )


class ResumeAnalyzerService:
    """Runs grounded resume + ATS analysis through a configurable [LLMProvider]."""

    def __init__(self, provider: LLMProvider) -> None:
        self._provider = provider

    async def analyze(
        self,
        request: AnalyzeResumeRequest,
    ) -> ResumeAnalysisResponse:
        signals = extract_ats_signals(
            resume_text=request.resume_text,
            job_description=request.job_description,
            parsed_resume=request.parsed_resume,
        )

        raw_json: dict[str, Any] = await self._provider.generate_json(
            system_prompt=_SYSTEM_PROMPT,
            user_prompt=_build_user_prompt(request, signals),
        )

        raw_json["provider"] = self._provider.provider_name
        raw_json["model"] = self._provider.model_name
        raw_json.setdefault(
            "disclaimer",
            "Analysis is grounded strictly in the provided resume text. "
            "No experience, qualifications, or achievements were fabricated.",
        )

        try:
            return ResumeAnalysisResponse.model_validate(raw_json)
        except ValidationError as exc:
            raise LLMResponseValidationError(
                f"External LLM returned data failing schema validation: {exc.errors()}"
            ) from exc
