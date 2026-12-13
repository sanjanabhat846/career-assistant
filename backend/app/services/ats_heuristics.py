"""Deterministic ATS signal checks derived strictly from supplied resume text."""

from dataclasses import dataclass
import re
from typing import Optional

from ..models import ParsedResumeInput

_CORE_SECTIONS = {
    "education": ("education", "academic", "b.tech", "bachelor", "master", "degree"),
    "skills": ("skills", "technical skills", "technologies", "tech stack"),
    "experience": ("experience", "employment", "work history"),
    "projects": ("projects", "key projects", "academic projects"),
    "certifications": ("certifications", "certificates", "licenses"),
}

_STOP_WORDS = {
    "about", "above", "after", "again", "against", "all", "also", "and", "any",
    "are", "because", "been", "before", "being", "below", "between", "both",
    "but", "can", "could", "did", "does", "doing", "down", "during", "each",
    "few", "for", "from", "further", "had", "has", "have", "having", "here",
    "how", "into", "its", "more", "most", "must", "not", "now", "off", "once",
    "only", "other", "our", "out", "over", "own", "same", "should", "some",
    "such", "than", "that", "the", "their", "them", "then", "there", "these",
    "they", "this", "those", "through", "under", "until", "very", "was", "were",
    "what", "when", "where", "which", "while", "who", "will", "with", "work",
    "you", "your", "role", "team", "using", "experience", "skills", "required",
}


@dataclass(frozen=True)
class AtsSignals:
    detected_sections: list[str]
    missing_sections: list[str]
    word_count: int
    line_count: int
    has_email: bool
    has_phone: bool
    has_quantified_metrics: bool
    jd_matched_terms: list[str]
    jd_missing_terms: list[str]
    formatting_flags: list[str]


def extract_ats_signals(
    *,
    resume_text: str,
    job_description: Optional[str],
    parsed_resume: Optional[ParsedResumeInput],
) -> AtsSignals:
    """Computes factual ATS signals without inventing any resume content."""
    lower = resume_text.lower()
    detected: list[str] = []
    missing: list[str] = []

    for section, markers in _CORE_SECTIONS.items():
        has_parsed = False
        if parsed_resume is not None:
            has_parsed = bool(getattr(parsed_resume, section, []))
        if has_parsed or any(marker in lower for marker in markers):
            detected.append(section.capitalize())
        else:
            missing.append(section.capitalize())

    words = re.findall(r"\b\w+\b", resume_text)
    lines = [ln.strip() for ln in resume_text.splitlines() if ln.strip()]
    has_email = bool(
        re.search(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", resume_text)
    )
    has_phone = bool(re.search(r"\d{10,}", re.sub(r"[^\d]", "", resume_text)))
    has_metrics = bool(re.search(r"\b\d+(?:\.\d+)?%|\b\d+\+", resume_text))

    formatting_flags: list[str] = []
    if len(words) < 120:
        formatting_flags.append(
            "Resume appears brief (< 120 words); key context may be missing."
        )
    if len(words) > 1200:
        formatting_flags.append(
            "Resume is lengthy (> 1200 words); consider tightening to 1-2 pages."
        )
    if not has_email:
        formatting_flags.append("No email address detected in extracted text.")
    if not has_phone:
        formatting_flags.append("No phone number detected in extracted text.")
    if not has_metrics:
        formatting_flags.append(
            "Few or no quantified impact metrics (percentages, counts) detected."
        )

    jd_matched: list[str] = []
    jd_missing: list[str] = []
    if job_description and job_description.strip():
        jd_tokens = {
            tok.lower()
            for tok in re.findall(r"[A-Za-z][A-Za-z0-9+#.-]{2,}", job_description)
            if tok.lower() not in _STOP_WORDS
        }
        resume_tokens = {
            tok.lower()
            for tok in re.findall(r"[A-Za-z][A-Za-z0-9+#.-]{2,}", resume_text)
        }
        jd_matched = sorted(jd_tokens & resume_tokens)[:25]
        jd_missing = sorted(jd_tokens - resume_tokens)[:25]

    return AtsSignals(
        detected_sections=detected,
        missing_sections=missing,
        word_count=len(words),
        line_count=len(lines),
        has_email=has_email,
        has_phone=has_phone,
        has_quantified_metrics=has_metrics,
        jd_matched_terms=jd_matched,
        jd_missing_terms=jd_missing,
        formatting_flags=formatting_flags,
    )
