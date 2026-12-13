"""Evidence-based job description matching and skill gap analysis service."""

import re
from typing import Optional

from ..data.role_profiles import (
    ROLE_PROFILES,
    ProjectSuggestionTemplate,
    RoleProfile,
    SKILL_ALIASES,
    list_role_names,
)
from ..models import (
    JobMatchRequest,
    JobMatchResponse,
    ParsedResumeInput,
    QualificationCheck,
    RecommendedProject,
    ScoringExplanation,
    SkillEvidenceItem,
)

_APPLIED_SECTION_HEADERS = (
    "experience",
    "work experience",
    "professional experience",
    "employment",
    "projects",
    "key projects",
    "academic projects",
    "personal projects",
    "internships",
    "internship",
    "certifications",
    "certificates",
)

_NON_APPLIED_SECTION_HEADERS = (
    "skills",
    "technical skills",
    "core competencies",
    "technologies",
    "tech stack",
    "education",
    "academic background",
    "summary",
    "objective",
)

_APPLIED_ACTION_VERBS = (
    "built",
    "developed",
    "designed",
    "implemented",
    "created",
    "deployed",
    "engineered",
    "architected",
    "trained",
    "evaluated",
    "integrated",
    "maintained",
    "optimized",
    "tested",
    "automated",
    "analyzed",
    "migrated",
    "shipped",
    "published",
    "certified",
)


def _contains_alias(text_lower: str, alias: str) -> bool:
    escaped = re.escape(alias.lower())
    pattern = rf"(?<![a-z0-9]){escaped}(?![a-z0-9])"
    return bool(re.search(pattern, text_lower))


def _resolve_role(role_name: Optional[str]) -> Optional[RoleProfile]:
    if not role_name or not role_name.strip():
        return None
    target = role_name.strip().lower()
    for name, profile in ROLE_PROFILES.items():
        if name.lower() == target:
            return profile
    return None


def _extract_jd_skills(job_description: str) -> list[str]:
    lower = job_description.lower()
    found: list[str] = []
    for canonical, aliases in SKILL_ALIASES.items():
        if any(_contains_alias(lower, alias) for alias in aliases):
            found.append(canonical)
    return found


def _extract_jd_qualifications(job_description: str) -> list[str]:
    qualifications: list[str] = []
    for raw_line in job_description.splitlines():
        line = raw_line.strip().lstrip("•-* ").strip()
        if not line:
            continue
        lower = line.lower()
        if any(
            marker in lower
            for marker in (
                "bachelor",
                "master",
                "phd",
                "degree",
                "b.tech",
                "years of experience",
                "year of experience",
                "yrs",
                "qualification",
                "certification",
                "diploma",
            )
        ):
            if line not in qualifications:
                qualifications.append(line)
    return qualifications[:8]


def _extract_applied_lines_from_text(resume_text: str) -> list[str]:
    applied_lines: list[str] = []
    in_applied_section = False

    for raw_line in resume_text.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        normalized_header = re.sub(r"[^a-z\s]", "", line.lower()).strip()
        if normalized_header in _APPLIED_SECTION_HEADERS:
            in_applied_section = True
            continue
        if normalized_header in _NON_APPLIED_SECTION_HEADERS:
            in_applied_section = False
            continue

        lower = line.lower()
        has_action_verb = any(_contains_alias(lower, v) for v in _APPLIED_ACTION_VERBS)
        if in_applied_section or (has_action_verb and len(line.split()) >= 5):
            applied_lines.append(line)

    return applied_lines


def _evaluate_single_skill(
    skill: str,
    *,
    resume_text: str,
    applied_sources: list[tuple[str, str]],
) -> SkillEvidenceItem:
    aliases = SKILL_ALIASES.get(skill, (skill.lower(),))

    # 1. Check applied evidence (projects, experience, internships, certifications, action bullets)
    for source_label, snippet in applied_sources:
        snippet_lower = snippet.lower()
        if any(_contains_alias(snippet_lower, alias) for alias in aliases):
            preview = snippet if len(snippet) <= 95 else f"{snippet[:92]}..."
            return SkillEvidenceItem(
                skill=skill,
                status="matched",
                evidence=f"Applied in {source_label}: \"{preview}\"",
            )

    # 2. Check mention-only (e.g. Skills list or coursework without applied proof)
    resume_lower = resume_text.lower()
    if any(_contains_alias(resume_lower, alias) for alias in aliases):
        return SkillEvidenceItem(
            skill=skill,
            status="partial",
            evidence=(
                "Mentioned in resume (e.g. Skills/summary), but no applied "
                "project, internship, certification, or work experience evidence found."
            ),
            recommendation=(
                f"Add a concrete project bullet or measurable work outcome demonstrating {skill}."
            ),
        )

    # 3. Missing completely
    return SkillEvidenceItem(
        skill=skill,
        status="missing",
        evidence="Not detected in resume text or structured sections.",
        recommendation=f"Learn {skill} and build a portfolio artifact using it.",
    )


def _evaluate_qualifications(
    requirements: list[str],
    *,
    resume_text: str,
    parsed_resume: Optional[ParsedResumeInput],
) -> list[QualificationCheck]:
    lower = resume_text.lower()
    edu_text = " ".join(parsed_resume.education).lower() if parsed_resume else ""
    exp_count = (
        len(parsed_resume.experience) + len(parsed_resume.internships)
        if parsed_resume
        else 0
    )
    cert_count = len(parsed_resume.certifications) if parsed_resume else 0

    has_degree = any(
        token in lower or token in edu_text
        for token in (
            "b.tech",
            "btech",
            "bachelor",
            "bca",
            "b.sc",
            "bsc",
            "b.e",
            "master",
            "m.tech",
            "mca",
            "phd",
            "computer science",
            "engineering",
        )
    )
    has_experience = exp_count > 0 or any(
        token in lower
        for token in ("engineer", "developer", "analyst", "intern", "experience")
    )

    checks: list[QualificationCheck] = []
    for req in requirements:
        req_lower = req.lower()
        if any(tok in req_lower for tok in ("degree", "bachelor", "master", "phd", "b.tech")):
            if has_degree:
                checks.append(
                    QualificationCheck(
                        requirement=req,
                        status="met",
                        evidence="Relevant degree/academic background detected in resume.",
                    )
                )
            else:
                checks.append(
                    QualificationCheck(
                        requirement=req,
                        status="missing",
                        evidence="No matching degree qualification detected.",
                    )
                )
        elif "certification" in req_lower:
            if cert_count > 0 or "certified" in lower or "certification" in lower:
                checks.append(
                    QualificationCheck(
                        requirement=req,
                        status="met",
                        evidence="Certification entries found in resume.",
                    )
                )
            else:
                checks.append(
                    QualificationCheck(
                        requirement=req,
                        status="missing",
                        evidence="No certifications detected.",
                    )
                )
        else:
            # Experience / domain qualification check
            jd_tokens = {
                tok
                for tok in re.findall(r"[a-z]{4,}", req_lower)
                if tok not in {"experience", "strong", "hands", "with", "skills", "field"}
            }
            matched_tokens = [tok for tok in jd_tokens if tok in lower]
            if has_experience and (not jd_tokens or len(matched_tokens) >= 1):
                checks.append(
                    QualificationCheck(
                        requirement=req,
                        status="met" if len(matched_tokens) >= 2 or not jd_tokens else "partial",
                        evidence=(
                            "Work/project experience aligns with requirement."
                            if len(matched_tokens) >= 2 or not jd_tokens
                            else "Partial alignment; emphasize hands-on examples."
                        ),
                    )
                )
            elif matched_tokens:
                checks.append(
                    QualificationCheck(
                        requirement=req,
                        status="partial",
                        evidence="Related keywords found, but applied experience is limited.",
                    )
                )
            else:
                checks.append(
                    QualificationCheck(
                        requirement=req,
                        status="missing",
                        evidence="Supporting experience or evidence not detected.",
                    )
                )

    return checks


def _build_recommended_projects(
    *,
    role_profile: Optional[RoleProfile],
    gap_skills: list[str],
) -> list[RecommendedProject]:
    gap_set = set(gap_skills)
    candidates: list[tuple[int, ProjectSuggestionTemplate]] = []

    if role_profile is not None:
        for template in role_profile.projects:
            overlap = len(gap_set.intersection(template.target_skills))
            candidates.append((overlap + 1, template))

    for profile in ROLE_PROFILES.values():
        if role_profile is not None and profile.name == role_profile.name:
            continue
        for template in profile.projects:
            overlap = len(gap_set.intersection(template.target_skills))
            if overlap > 0:
                candidates.append((overlap, template))

    candidates.sort(key=lambda item: item[0], reverse=True)
    seen_titles: set[str] = set()
    projects: list[RecommendedProject] = []
    for _score, template in candidates:
        if template.title in seen_titles:
            continue
        seen_titles.add(template.title)
        projects.append(
            RecommendedProject(
                title=template.title,
                description=template.description,
                target_skills=list(template.target_skills),
                estimated_scope=template.estimated_scope,
            )
        )
        if len(projects) >= 4:
            break

    if not projects and gap_skills:
        top_gaps = gap_skills[:4]
        projects.append(
            RecommendedProject(
                title=f"Applied Portfolio Project ({', '.join(top_gaps[:2])})",
                description=(
                    f"Build and document an end-to-end project using {', '.join(top_gaps)} "
                    "with automated tests and measurable outcomes."
                ),
                target_skills=top_gaps,
                estimated_scope="2 weeks",
            )
        )

    return projects


class JobMatcherService:
    """Performs evidence-based JD & role skill-gap matching with transparent scoring."""

    def analyze(self, request: JobMatchRequest) -> JobMatchResponse:
        role_profile = _resolve_role(request.target_role)
        jd_text = (request.job_description or "").strip()

        required_skills: list[str] = []
        if role_profile is not None:
            for skill in role_profile.required_skills:
                if skill not in required_skills:
                    required_skills.append(skill)

        if jd_text:
            for skill in _extract_jd_skills(jd_text):
                if skill not in required_skills:
                    required_skills.append(skill)

        # Fallback if a custom JD contains unfamiliar terms without taxonomy matches
        if not required_skills and role_profile is None:
            required_skills = ["Python", "SQL", "REST API", "Git", "Testing"]

        qualifications_raw: list[str] = []
        if role_profile is not None:
            qualifications_raw.extend(role_profile.qualifications)
        if jd_text:
            for q in _extract_jd_qualifications(jd_text):
                if q not in qualifications_raw:
                    qualifications_raw.append(q)

        # Gather applied-evidence sources from parsed resume and section text
        applied_sources: list[tuple[str, str]] = []
        if request.parsed_resume is not None:
            for entry in request.parsed_resume.experience:
                applied_sources.append(("Experience", entry))
            for entry in request.parsed_resume.projects:
                applied_sources.append(("Projects", entry))
            for entry in request.parsed_resume.internships:
                applied_sources.append(("Internships", entry))
            for entry in request.parsed_resume.certifications:
                applied_sources.append(("Certifications", entry))

        for line in _extract_applied_lines_from_text(request.resume_text):
            applied_sources.append(("Resume Experience/Projects", line))

        matched: list[SkillEvidenceItem] = []
        partial: list[SkillEvidenceItem] = []
        missing: list[SkillEvidenceItem] = []

        for skill in required_skills:
            item = _evaluate_single_skill(
                skill,
                resume_text=request.resume_text,
                applied_sources=applied_sources,
            )
            if item.status == "matched":
                matched.append(item)
            elif item.status == "partial":
                partial.append(item)
            else:
                missing.append(item)

        qual_checks = _evaluate_qualifications(
            qualifications_raw,
            resume_text=request.resume_text,
            parsed_resume=request.parsed_resume,
        )

        # Transparent deterministic scoring
        total_skills = len(required_skills)
        matched_credit = len(matched) * 1.0
        partial_credit = len(partial) * 0.5
        skills_score = (
            round(((matched_credit + partial_credit) / total_skills) * 100)
            if total_skills > 0
            else 0
        )

        if qual_checks:
            qual_points = sum(
                1.0 if q.status == "met" else 0.5 if q.status == "partial" else 0.0
                for q in qual_checks
            )
            qualifications_score = round((qual_points / len(qual_checks)) * 100)
            skills_weight = 0.80
            qualifications_weight = 0.20
            compatibility_score = round(
                skills_weight * skills_score + qualifications_weight * qualifications_score
            )
        else:
            qualifications_score = 100
            skills_weight = 1.0
            qualifications_weight = 0.0
            compatibility_score = skills_score

        recommended_skills = [item.skill for item in missing] + [
            item.skill for item in partial
        ]
        recommended_projects = _build_recommended_projects(
            role_profile=role_profile,
            gap_skills=recommended_skills,
        )

        explanation = ScoringExplanation(
            formula=(
                "Compatibility = (80% × Skills Score) + (20% × Qualifications Score), "
                "where Applied Skills = 1.0 credit, Mention-Only Skills = 0.5 credit, Missing = 0.0"
                if qual_checks
                else "Compatibility = 100% × Skills Score (Applied = 1.0 credit, Mention-Only = 0.5, Missing = 0.0)"
            ),
            skills_score=skills_score,
            qualifications_score=qualifications_score,
            skills_weight=skills_weight,
            qualifications_weight=qualifications_weight,
            matched_credit=matched_credit,
            partial_credit=partial_credit,
            total_required_skills=total_skills,
            notes=[
                f"{len(matched)} skill(s) demonstrated in experience/projects/certifications (1.0 credit each = {matched_credit:.1f}).",
                f"{len(partial)} skill(s) mentioned without applied project/work evidence (0.5 credit each = {partial_credit:.1f}).",
                f"{len(missing)} required skill(s) missing from resume (0.0 credit).",
                f"Qualifications alignment scored {qualifications_score}% across {len(qual_checks)} requirement(s).",
            ],
        )

        return JobMatchResponse(
            target_role=role_profile.name if role_profile else request.target_role,
            available_roles=list_role_names(),
            compatibility_score=max(0, min(100, compatibility_score)),
            extracted_required_skills=required_skills,
            extracted_qualifications=qual_checks,
            matching_skills=matched,
            partially_demonstrated_skills=partial,
            missing_skills=missing,
            recommended_skills_to_learn=recommended_skills,
            recommended_projects=recommended_projects,
            scoring_explanation=explanation,
            ai_enriched=False,
        )
