"""Job recommendation service supporting live job APIs and labeled sample portals."""

from dataclasses import dataclass
import re
from typing import Any, Optional

import httpx

from ..config import Settings
from ..data.role_profiles import SKILL_ALIASES
from ..models import (
    JobListingItem,
    JobRecommendationsRequest,
    JobRecommendationsResponse,
)


@dataclass(frozen=True)
class _SampleJobTemplate:
    id: str
    title: str
    company: str
    role_category: str
    location: str
    experience_level: str
    experience_bucket: str
    required_skills: tuple[str, ...]
    apply_url: str


# Clearly identified sample reference listings pointing to official company
# career portals (never fabricated active job IDs or fake application URLs).
_SAMPLE_LISTINGS: tuple[_SampleJobTemplate, ...] = (
    _SampleJobTemplate(
        id="sample_flutter_1",
        title="Flutter Developer (Sample Reference)",
        company="Google Careers Portal",
        role_category="Flutter Developer",
        location="Bengaluru, India",
        experience_level="Entry Level (0-2 yrs)",
        experience_bucket="entry",
        required_skills=("Flutter", "Dart", "State Management", "REST API", "Git", "Testing"),
        apply_url="https://www.google.com/about/careers/applications/",
    ),
    _SampleJobTemplate(
        id="sample_python_1",
        title="Python Backend Developer (Sample Reference)",
        company="Zoho Careers Portal",
        role_category="Python Developer",
        location="Chennai, India",
        experience_level="Entry Level (0-2 yrs)",
        experience_bucket="entry",
        required_skills=("Python", "FastAPI", "REST API", "SQL", "Git", "Testing"),
        apply_url="https://www.zoho.com/careers/",
    ),
    _SampleJobTemplate(
        id="sample_ai_1",
        title="AI Engineer (Sample Reference)",
        company="Microsoft Careers Portal",
        role_category="AI Engineer",
        location="Remote / Hybrid (USA)",
        experience_level="Mid Level (2-4 yrs)",
        experience_bucket="mid",
        required_skills=("Python", "LLM & Prompt Engineering", "RAG", "FastAPI", "Docker"),
        apply_url="https://careers.microsoft.com/",
    ),
    _SampleJobTemplate(
        id="sample_ml_1",
        title="Machine Learning Engineer (Sample Reference)",
        company="Amazon Jobs Portal",
        role_category="Machine Learning Engineer",
        location="Hyderabad, India",
        experience_level="Mid Level (1-3 yrs)",
        experience_bucket="mid",
        required_skills=("Python", "Machine Learning", "PyTorch", "SQL", "Docker", "MLOps"),
        apply_url="https://www.amazon.jobs/",
    ),
    _SampleJobTemplate(
        id="sample_data_analyst_1",
        title="Data Analyst (Sample Reference)",
        company="Infosys Careers Portal",
        role_category="Data Analyst",
        location="Pune, India",
        experience_level="Entry Level (0-2 yrs)",
        experience_bucket="entry",
        required_skills=("SQL", "Python", "Pandas", "Excel", "Data Visualization", "Tableau"),
        apply_url="https://www.infosys.com/careers/",
    ),
    _SampleJobTemplate(
        id="sample_swe_1",
        title="Software Developer (Sample Reference)",
        company="Atlassian Careers Portal",
        role_category="Software Developer",
        location="Remote (UK / Europe)",
        experience_level="Senior (3+ yrs)",
        experience_bucket="senior",
        required_skills=("Data Structures & Algorithms", "REST API", "SQL", "System Design", "Docker", "Git"),
        apply_url="https://www.atlassian.com/company/careers",
    ),
    _SampleJobTemplate(
        id="sample_ds_1",
        title="Data Scientist (Sample Reference)",
        company="IBM Careers Portal",
        role_category="Data Scientist",
        location="New York, USA",
        experience_level="Mid Level (2-4 yrs)",
        experience_bucket="mid",
        required_skills=("Python", "Statistics", "Machine Learning", "Pandas", "Scikit-Learn", "SQL"),
        apply_url="https://www.ibm.com/careers",
    ),
)


def _normalize_candidate_skills(
    resume_skills: list[str],
    resume_text: Optional[str],
) -> set[str]:
    normalized: set[str] = set()
    combined = " ".join(resume_skills) + "\n" + (resume_text or "")
    lower = combined.lower()

    for canonical, aliases in SKILL_ALIASES.items():
        for alias in aliases:
            pattern = rf"(?<![a-z0-9]){re.escape(alias.lower())}(?![a-z0-9])"
            if re.search(pattern, lower):
                normalized.add(canonical.lower())
                break

    for s in resume_skills:
        cleaned = s.strip().lower()
        if cleaned:
            normalized.add(cleaned)
    return normalized


def _score_against_skills(
    required_skills: list[str],
    candidate_skills: set[str],
) -> tuple[int, list[str], list[str]]:
    if not required_skills:
        return (50, [], [])

    matched: list[str] = []
    missing: list[str] = []
    for req in required_skills:
        req_lower = req.lower()
        aliases = SKILL_ALIASES.get(req, (req_lower,))
        is_present = req_lower in candidate_skills or any(
            alias.lower() in candidate_skills for alias in aliases
        )
        if is_present:
            matched.append(req)
        else:
            missing.append(req)

    pct = round((len(matched) / len(required_skills)) * 100)
    return (pct, matched, missing)


def _infer_experience_bucket(text: str) -> tuple[str, str]:
    lower = text.lower()
    if any(tok in lower for tok in ("senior", "staff", "lead", "5+ years", "4+ years", "3+ years")):
        return ("Senior (3+ yrs)", "senior")
    if any(tok in lower for tok in ("junior", "entry", "fresher", "intern", "graduate", "0-2")):
        return ("Entry Level (0-2 yrs)", "entry")
    return ("Mid Level (1-3 yrs)", "mid")


class JobRecommendationsService:
    """Recommends jobs from a configured job API or clearly labeled sample portals."""

    def __init__(self, settings: Settings) -> None:
        self._settings = settings

    async def recommend(
        self,
        request: JobRecommendationsRequest,
    ) -> JobRecommendationsResponse:
        candidate_skills = _normalize_candidate_skills(
            request.resume_skills,
            request.resume_text,
        )

        if self._settings.is_jobs_api_configured:
            live_jobs = await self._fetch_live_jobs(request, candidate_skills)
            if live_jobs is not None:
                filtered = self._apply_filters(live_jobs, request)
                return JobRecommendationsResponse(
                    jobs=filtered,
                    using_sample_data=False,
                    data_notice=(
                        f"Live listings fetched via configured "
                        f"{self._settings.jobs_api_provider.upper()} API."
                    ),
                    applied_filters=self._filter_summary(request),
                )

        # Fallback to clearly labeled sample reference listings
        sample_items = [
            self._build_sample_item(tpl, candidate_skills)
            for tpl in _SAMPLE_LISTINGS
        ]
        filtered = self._apply_filters(sample_items, request)
        return JobRecommendationsResponse(
            jobs=filtered,
            using_sample_data=True,
            data_notice=(
                "Showing clearly labeled Sample Reference Listings because no external "
                "job listing API (JOBS_API_PROVIDER / JOBS_API_KEY) is configured. "
                "Links lead to genuine official company career portals, not fabricated openings."
            ),
            applied_filters=self._filter_summary(request),
        )

    def _build_sample_item(
        self,
        tpl: _SampleJobTemplate,
        candidate_skills: set[str],
    ) -> JobListingItem:
        req = list(tpl.required_skills)
        pct, matched, missing = _score_against_skills(req, candidate_skills)
        return JobListingItem(
            id=tpl.id,
            title=tpl.title,
            company=tpl.company,
            location=tpl.location,
            experience_level=tpl.experience_level,
            experience_bucket=tpl.experience_bucket,  # type: ignore[arg-type]
            required_skills=req,
            compatibility_percentage=pct,
            matched_skills=matched,
            missing_skills=missing,
            apply_url=tpl.apply_url,
            apply_link_label="Official Career Portal (Sample)",
            is_sample=True,
            source="sample_reference",
        )

    def _apply_filters(
        self,
        items: list[JobListingItem],
        request: JobRecommendationsRequest,
    ) -> list[JobListingItem]:
        role_q = (request.role or "").strip().lower()
        loc_q = (request.location or "").strip().lower()
        exp = request.experience_level
        pref_country = (request.preferred_country or "").strip().lower()

        filtered: list[JobListingItem] = []
        for item in items:
            if role_q and role_q != "all":
                if role_q not in item.title.lower() and not any(
                    role_q in s.lower() for s in item.required_skills
                ):
                    continue
            if loc_q and loc_q != "all":
                if loc_q not in item.location.lower():
                    continue
            if exp != "all" and item.experience_bucket != exp:
                continue
            filtered.append(item)

        filtered.sort(
            key=lambda j: (
                j.compatibility_percentage,
                1 if pref_country and pref_country in j.location.lower() else 0,
            ),
            reverse=True,
        )
        return filtered

    def _filter_summary(
        self, request: JobRecommendationsRequest
    ) -> dict[str, str]:
        return {
            "role": request.role or "all",
            "location": request.location or "all",
            "experience_level": request.experience_level,
        }

    async def _fetch_live_jobs(
        self,
        request: JobRecommendationsRequest,
        candidate_skills: set[str],
    ) -> Optional[list[JobListingItem]]:
        provider = self._settings.jobs_api_provider
        query_parts = [request.role or "Software Developer"]
        if request.resume_skills:
            query_parts.extend(request.resume_skills[:3])
        what_query = " ".join(query_parts).strip()

        try:
            async with httpx.AsyncClient(timeout=15.0) as client:
                if provider == "adzuna":
                    country = (
                        (request.preferred_country or self._settings.jobs_country)
                        .strip()
                        .lower()
                    )
                    country_code = {"india": "in", "usa": "us", "uk": "gb"}.get(
                        country, country if len(country) == 2 else "in"
                    )
                    resp = await client.get(
                        f"https://api.adzuna.com/v1/api/jobs/{country_code}/search/1",
                        params={
                            "app_id": self._settings.jobs_app_id,
                            "app_key": self._settings.jobs_api_key,
                            "what": what_query,
                            **({"where": request.location} if request.location else {}),
                            "results_per_page": 15,
                        },
                    )
                    if resp.status_code >= 400:
                        return None
                    results = resp.json().get("results", [])
                    return self._map_adzuna_results(results, candidate_skills)

                if provider == "jsearch":
                    host = (
                        self._settings.jobs_api_host or "jsearch.p.rapidapi.com"
                    )
                    resp = await client.get(
                        f"https://{host}/search",
                        headers={
                            "X-RapidAPI-Key": self._settings.jobs_api_key,
                            "X-RapidAPI-Host": host,
                        },
                        params={
                            "query": f"{what_query} {request.location or ''}".strip(),
                            "num_pages": "1",
                        },
                    )
                    if resp.status_code >= 400:
                        return None
                    results = resp.json().get("data", [])
                    return self._map_jsearch_results(results, candidate_skills)
        except httpx.HTTPError:
            return None
        return None

    def _map_adzuna_results(
        self,
        results: list[dict[str, Any]],
        candidate_skills: set[str],
    ) -> list[JobListingItem]:
        mapped: list[JobListingItem] = []
        for idx, raw in enumerate(results):
            title = str(raw.get("title") or "Role")
            description = str(raw.get("description") or "")
            company = str((raw.get("company") or {}).get("display_name") or "Employer")
            location = str(
                (raw.get("location") or {}).get("display_name") or "Location listed"
            )
            apply_url = str(raw.get("redirect_url") or "").strip()
            if not apply_url:
                continue
            req_skills = self._extract_skills_from_text(f"{title} {description}")
            pct, matched, missing = _score_against_skills(req_skills, candidate_skills)
            exp_label, exp_bucket = _infer_experience_bucket(f"{title} {description}")
            mapped.append(
                JobListingItem(
                    id=str(raw.get("id") or f"adzuna_{idx}"),
                    title=title,
                    company=company,
                    location=location,
                    experience_level=exp_label,
                    experience_bucket=exp_bucket,  # type: ignore[arg-type]
                    required_skills=req_skills,
                    compatibility_percentage=pct,
                    matched_skills=matched,
                    missing_skills=missing,
                    apply_url=apply_url,
                    apply_link_label="Apply on Job Listing",
                    is_sample=False,
                    source="adzuna",
                )
            )
        return mapped

    def _map_jsearch_results(
        self,
        results: list[dict[str, Any]],
        candidate_skills: set[str],
    ) -> list[JobListingItem]:
        mapped: list[JobListingItem] = []
        for idx, raw in enumerate(results):
            title = str(raw.get("job_title") or "Role")
            description = str(raw.get("job_description") or "")
            company = str(raw.get("employer_name") or "Employer")
            city = raw.get("job_city") or ""
            country = raw.get("job_country") or ""
            location = ", ".join(p for p in (city, country) if p) or "Remote / Unspecified"
            apply_url = str(raw.get("job_apply_link") or "").strip()
            if not apply_url:
                continue
            req_skills = self._extract_skills_from_text(f"{title} {description}")
            pct, matched, missing = _score_against_skills(req_skills, candidate_skills)
            exp_label, exp_bucket = _infer_experience_bucket(f"{title} {description}")
            mapped.append(
                JobListingItem(
                    id=str(raw.get("job_id") or f"jsearch_{idx}"),
                    title=title,
                    company=company,
                    location=location,
                    experience_level=exp_label,
                    experience_bucket=exp_bucket,  # type: ignore[arg-type]
                    required_skills=req_skills,
                    compatibility_percentage=pct,
                    matched_skills=matched,
                    missing_skills=missing,
                    apply_url=apply_url,
                    apply_link_label="Apply on Job Listing",
                    is_sample=False,
                    source="jsearch",
                )
            )
        return mapped

    def _extract_skills_from_text(self, text: str) -> list[str]:
        lower = text.lower()
        extracted: list[str] = []
        for canonical, aliases in SKILL_ALIASES.items():
            for alias in aliases:
                pattern = rf"(?<![a-z0-9]){re.escape(alias.lower())}(?![a-z0-9])"
                if re.search(pattern, lower):
                    extracted.append(canonical)
                    break
        return extracted[:8]
