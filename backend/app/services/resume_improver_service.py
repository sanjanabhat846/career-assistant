"""AI-powered resume rewriting service with strict factual preservation."""

import json
from typing import Any
from pydantic import ValidationError

from ..data.role_profiles import ROLE_PROFILES
from ..models import ImproveResumeRequest, ResumeImproveResponse
from ..providers.base import LLMProvider, LLMResponseValidationError

_IMPROVE_SYSTEM_PROMPT = """You are an expert technical resume editor.
Your job is to improve the clarity, grammar, readability, action verbs, and role alignment of the candidate's resume.

STRICT FACTUAL PRESERVATION RULES (MANDATORY):
1. NEVER invent or fabricate skills, programming languages, tools, job titles, employers, dates, degrees, certifications, or numeric metrics (percentages, dollar amounts, user counts) that are NOT explicitly present in the provided resume text.
2. For each suggestion, copy the exact `original_text` substring from the resume (or "No professional summary present" if proposing an initial summary strictly summarizing facts already in the resume).
3. Use strong, accurate action verbs (e.g., Built, Engineered, Implemented, Designed, Automated, Analyzed, Tested, Deployed) ONLY when consistent with what the candidate actually did.
4. Keep `improved_text` concise, ATS-friendly, and grammatically polished.
5. Return ONLY a valid JSON object matching the requested schema. No markdown fences or extra text.
"""


def _build_improve_prompt(request: ImproveResumeRequest) -> str:
    role_context = "General software/technical role"
    if request.target_role and request.target_role.strip():
        matched = next(
            (
                profile
                for name, profile in ROLE_PROFILES.items()
                if name.lower() == request.target_role.strip().lower()
            ),
            None,
        )
        if matched is not None:
            role_context = (
                f"{matched.name} (core focus areas: {', '.join(matched.required_skills)})"
            )
        else:
            role_context = request.target_role.strip()

    schema_template = {
        "improved_summary": "concise rewritten professional summary grounded strictly in resume facts",
        "suggestions": [
            {
                "id": "unique string id such as sug_1",
                "category": "one of: summary | project | experience | internship | action_verbs | grammar | role_specific",
                "title": "short label describing what is improved",
                "original_text": "exact original sentence/bullet/summary from resume",
                "improved_text": "polished rewrite preserving all facts",
                "reason": "why this rewrite is stronger and clearer",
                "action_verbs_suggested": ["Engineered", "Implemented"],
                "factual_preservation_note": "explanation of how original facts were preserved",
            }
        ],
        "grammar_and_readability_notes": [
            "specific grammar, tense consistency, or conciseness observation"
        ],
        "role_specific_tips": [
            "role-tailored framing tip grounded strictly in candidate's actual background"
        ],
    }

    parsed_block = (
        request.parsed_resume.model_dump()
        if request.parsed_resume is not None
        else {}
    )

    return (
        f"REQUIRED JSON SCHEMA:\n{json.dumps(schema_template, indent=2)}\n\n"
        f"TARGET ROLE:\n{role_context}\n\n"
        f"EXISTING PROFESSIONAL SUMMARY (if provided separately):\n"
        f"{(request.professional_summary or '').strip() or 'Not provided separately'}\n\n"
        f"PARSED SECTIONS:\n{json.dumps(parsed_block, indent=2)}\n\n"
        f"OPTIONAL JOB DESCRIPTION:\n"
        f"{(request.job_description or '').strip() or 'None provided'}\n\n"
        f"EXTRACTED RESUME TEXT:\n{request.resume_text}"
    )


class ResumeImproverService:
    """Generates before-and-after resume rewrite suggestions via [LLMProvider]."""

    def __init__(self, provider: LLMProvider) -> None:
        self._provider = provider

    async def improve(
        self,
        request: ImproveResumeRequest,
    ) -> ResumeImproveResponse:
        raw_json: dict[str, Any] = await self._provider.generate_json(
            system_prompt=_IMPROVE_SYSTEM_PROMPT,
            user_prompt=_build_improve_prompt(request),
        )

        raw_json["target_role"] = request.target_role
        raw_json["provider"] = self._provider.provider_name
        raw_json["model"] = self._provider.model_name
        raw_json.setdefault(
            "disclaimer",
            "Rewrites improve clarity, grammar, and action verbs using only facts "
            "present in your resume. No skills, work experience, metrics, or "
            "qualifications were invented.",
        )

        try:
            return ResumeImproveResponse.model_validate(raw_json)
        except ValidationError as exc:
            raise LLMResponseValidationError(
                f"External LLM returned invalid improvement schema: {exc.errors()}"
            ) from exc
