"""Pydantic request and response schemas for AI resume & ATS analysis."""

from typing import Literal, Optional
from pydantic import BaseModel, Field, field_validator, model_validator


class ParsedResumeInput(BaseModel):
    name: str = ""
    email: str = ""
    phone: str = ""
    education: list[str] = Field(default_factory=list)
    skills: list[str] = Field(default_factory=list)
    projects: list[str] = Field(default_factory=list)
    experience: list[str] = Field(default_factory=list)
    internships: list[str] = Field(default_factory=list)
    certifications: list[str] = Field(default_factory=list)


class AnalyzeResumeRequest(BaseModel):
    resume_text: str = Field(..., min_length=20, max_length=60000)
    file_name: Optional[str] = Field(default="Resume.pdf", max_length=255)
    job_description: Optional[str] = Field(default=None, max_length=15000)
    parsed_resume: Optional[ParsedResumeInput] = None

    @field_validator("resume_text")
    @classmethod
    def validate_non_blank_resume(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 20:
            raise ValueError("Resume text must contain at least 20 non-whitespace characters.")
        return cleaned


class AtsBreakdown(BaseModel):
    section_completeness: int = Field(..., ge=0, le=100)
    keyword_relevance: int = Field(..., ge=0, le=100)
    job_description_alignment: int = Field(..., ge=0, le=100)
    readability: int = Field(..., ge=0, le=100)
    formatting_compatibility: int = Field(..., ge=0, le=100)
    skills_relevance: int = Field(..., ge=0, le=100)


class SectionFeedback(BaseModel):
    education: str = Field(..., min_length=1)
    skills: str = Field(..., min_length=1)
    experience: str = Field(..., min_length=1)
    projects: str = Field(..., min_length=1)
    certifications: str = Field(..., min_length=1)


class ResumeAnalysisResponse(BaseModel):
    overall_score: int = Field(..., ge=0, le=100)
    ats_score: int = Field(..., ge=0, le=100)
    ats_breakdown: AtsBreakdown
    section_feedback: SectionFeedback
    strengths: list[str] = Field(default_factory=list)
    weaknesses: list[str] = Field(default_factory=list)
    missing_sections: list[str] = Field(default_factory=list)
    grammar_and_writing_suggestions: list[str] = Field(default_factory=list)
    formatting_and_readability_issues: list[str] = Field(default_factory=list)
    actionable_suggestions: list[str] = Field(default_factory=list)
    matched_keywords: list[str] = Field(default_factory=list)
    missing_keywords: list[str] = Field(default_factory=list)
    provider: str
    model: str
    disclaimer: str = (
        "Analysis is grounded strictly in the provided resume text. "
        "No experience, qualifications, or achievements were fabricated."
    )


class HealthResponse(BaseModel):
    status: str
    llm_configured: bool
    provider: str
    model: str


class JobMatchRequest(BaseModel):
    resume_text: str = Field(..., min_length=20, max_length=60000)
    job_description: Optional[str] = Field(default=None, max_length=20000)
    target_role: Optional[str] = Field(default=None, max_length=120)
    parsed_resume: Optional[ParsedResumeInput] = None

    @field_validator("resume_text")
    @classmethod
    def validate_resume_text(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 20:
            raise ValueError("Resume text must contain at least 20 non-whitespace characters.")
        return cleaned

    @model_validator(mode="after")
    def validate_jd_or_role(self) -> "JobMatchRequest":
        has_jd = bool(self.job_description and self.job_description.strip())
        has_role = bool(self.target_role and self.target_role.strip())
        if not has_jd and not has_role:
            raise ValueError(
                "Provide either a job_description or a target_role for matching."
            )
        return self


class SkillEvidenceItem(BaseModel):
    skill: str
    status: Literal["matched", "partial", "missing"]
    evidence: str
    recommendation: Optional[str] = None


class QualificationCheck(BaseModel):
    requirement: str
    status: Literal["met", "partial", "missing"]
    evidence: str


class RecommendedProject(BaseModel):
    title: str
    description: str
    target_skills: list[str] = Field(default_factory=list)
    estimated_scope: str


class ScoringExplanation(BaseModel):
    formula: str
    skills_score: int = Field(..., ge=0, le=100)
    qualifications_score: int = Field(..., ge=0, le=100)
    skills_weight: float
    qualifications_weight: float
    matched_credit: float
    partial_credit: float
    total_required_skills: int
    notes: list[str] = Field(default_factory=list)


class JobMatchResponse(BaseModel):
    target_role: Optional[str] = None
    available_roles: list[str] = Field(default_factory=list)
    compatibility_score: int = Field(..., ge=0, le=100)
    extracted_required_skills: list[str] = Field(default_factory=list)
    extracted_qualifications: list[QualificationCheck] = Field(default_factory=list)
    matching_skills: list[SkillEvidenceItem] = Field(default_factory=list)
    partially_demonstrated_skills: list[SkillEvidenceItem] = Field(default_factory=list)
    missing_skills: list[SkillEvidenceItem] = Field(default_factory=list)
    recommended_skills_to_learn: list[str] = Field(default_factory=list)
    recommended_projects: list[RecommendedProject] = Field(default_factory=list)
    scoring_explanation: ScoringExplanation
    ai_enriched: bool = False


ImprovementCategory = Literal[
    "summary",
    "project",
    "experience",
    "internship",
    "action_verbs",
    "grammar",
    "role_specific",
]


class ImproveResumeRequest(BaseModel):
    resume_text: str = Field(..., min_length=20, max_length=60000)
    target_role: Optional[str] = Field(default=None, max_length=120)
    professional_summary: Optional[str] = Field(default=None, max_length=3000)
    job_description: Optional[str] = Field(default=None, max_length=15000)
    parsed_resume: Optional[ParsedResumeInput] = None

    @field_validator("resume_text")
    @classmethod
    def validate_improve_resume_text(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 20:
            raise ValueError(
                "Resume text must contain at least 20 non-whitespace characters."
            )
        return cleaned


class ResumeImprovementSuggestion(BaseModel):
    id: str = Field(..., min_length=1)
    category: ImprovementCategory
    title: str = Field(..., min_length=1)
    original_text: str = Field(..., min_length=1)
    improved_text: str = Field(..., min_length=1)
    reason: str = Field(..., min_length=1)
    action_verbs_suggested: list[str] = Field(default_factory=list)
    factual_preservation_note: str = Field(
        default="Preserves original facts without adding unverified claims."
    )


class ResumeImproveResponse(BaseModel):
    target_role: Optional[str] = None
    improved_summary: Optional[str] = None
    suggestions: list[ResumeImprovementSuggestion] = Field(..., min_length=1)
    grammar_and_readability_notes: list[str] = Field(default_factory=list)
    role_specific_tips: list[str] = Field(default_factory=list)
    provider: str
    model: str
    disclaimer: str = (
        "Rewrites improve clarity, grammar, and action verbs using only facts "
        "present in your resume. No skills, work experience, metrics, or "
        "qualifications were invented."
    )


class JobRecommendationsRequest(BaseModel):
    resume_skills: list[str] = Field(default_factory=list)
    resume_text: Optional[str] = Field(default=None, max_length=60000)
    role: Optional[str] = Field(default=None, max_length=120)
    location: Optional[str] = Field(default=None, max_length=120)
    experience_level: Literal["all", "entry", "mid", "senior"] = "all"
    preferred_country: Optional[str] = Field(default=None, max_length=80)


class JobListingItem(BaseModel):
    id: str
    title: str
    company: str
    location: str
    experience_level: str
    experience_bucket: Literal["entry", "mid", "senior"]
    required_skills: list[str] = Field(default_factory=list)
    compatibility_percentage: int = Field(..., ge=0, le=100)
    matched_skills: list[str] = Field(default_factory=list)
    missing_skills: list[str] = Field(default_factory=list)
    apply_url: str
    apply_link_label: str
    is_sample: bool
    source: str


class JobRecommendationsResponse(BaseModel):
    jobs: list[JobListingItem] = Field(default_factory=list)
    using_sample_data: bool
    data_notice: str
    applied_filters: dict[str, str] = Field(default_factory=dict)


class CareerRoadmapRequest(BaseModel):
    target_career: str = Field(..., min_length=2, max_length=120)
    resume_skills: list[str] = Field(default_factory=list)
    resume_text: Optional[str] = Field(default=None, max_length=60000)


class LearningResourceItem(BaseModel):
    title: str
    provider: str
    url: str
    skill: str


class RoadmapMilestone(BaseModel):
    id: str
    stage: str
    title: str
    description: str
    skills_covered: list[str] = Field(default_factory=list)
    estimated_duration: str
    resources: list[LearningResourceItem] = Field(default_factory=list)


class CareerRoadmapResponse(BaseModel):
    target_career: str
    available_careers: list[str] = Field(default_factory=list)
    missing_technical_skills: list[str] = Field(default_factory=list)
    covered_skills: list[str] = Field(default_factory=list)
    milestones: list[RoadmapMilestone] = Field(default_factory=list)
    recommended_projects: list[RecommendedProject] = Field(default_factory=list)


InterviewCategory = Literal["technical", "project", "hr"]
InterviewQuestionType = Literal["open_ended", "mcq"]


class GenerateInterviewRequest(BaseModel):
    resume_text: str = Field(..., min_length=20, max_length=60000)
    target_role: str = Field(..., min_length=2, max_length=120)
    parsed_resume: Optional[ParsedResumeInput] = None
    question_count_per_section: int = Field(default=3, ge=2, le=6)

    @field_validator("resume_text")
    @classmethod
    def validate_interview_resume_text(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 20:
            raise ValueError(
                "Resume text must contain at least 20 non-whitespace characters."
            )
        return cleaned


class InterviewQuestionItem(BaseModel):
    id: str = Field(..., min_length=1)
    category: InterviewCategory
    question_type: InterviewQuestionType
    question: str = Field(..., min_length=1)
    project_reference: Optional[str] = None
    options: list[str] = Field(default_factory=list)
    correct_option_index: Optional[int] = Field(default=None, ge=0, le=3)
    focus_area: str = Field(..., min_length=1)

    @model_validator(mode="after")
    def validate_mcq_fields(self) -> "InterviewQuestionItem":
        if self.question_type == "mcq":
            if len(self.options) < 2:
                raise ValueError("MCQ questions must provide at least 2 options.")
            if (
                self.correct_option_index is None
                or self.correct_option_index >= len(self.options)
            ):
                raise ValueError(
                    "MCQ questions must specify a valid correct_option_index."
                )
        return self


class GenerateInterviewResponse(BaseModel):
    target_role: str
    technical_questions: list[InterviewQuestionItem] = Field(..., min_length=1)
    project_questions: list[InterviewQuestionItem] = Field(..., min_length=1)
    hr_questions: list[InterviewQuestionItem] = Field(..., min_length=1)
    provider: str
    model: str
    disclaimer: str = (
        "Practice questions and AI evaluations are for interview preparation only "
        "and are not a guaranteed recruiter assessment."
    )


class EvaluateInterviewAnswerRequest(BaseModel):
    question: str = Field(..., min_length=5, max_length=2000)
    category: InterviewCategory
    question_type: InterviewQuestionType = "open_ended"
    user_answer: str = Field(..., min_length=1, max_length=8000)
    target_role: Optional[str] = Field(default=None, max_length=120)
    resume_context: Optional[str] = Field(default=None, max_length=10000)
    options: list[str] = Field(default_factory=list)
    correct_option_index: Optional[int] = Field(default=None, ge=0, le=3)
    selected_option_index: Optional[int] = Field(default=None, ge=0, le=3)

    @field_validator("user_answer")
    @classmethod
    def validate_non_empty_answer(cls, value: str) -> str:
        cleaned = value.strip()
        if not cleaned:
            raise ValueError("Answer cannot be empty.")
        return cleaned


class EvaluateInterviewAnswerResponse(BaseModel):
    score: int = Field(..., ge=0, le=100)
    is_correct: Optional[bool] = None
    feedback: str = Field(..., min_length=1)
    strengths: list[str] = Field(default_factory=list)
    improvement_suggestions: list[str] = Field(default_factory=list)
    sample_strong_points: list[str] = Field(default_factory=list)
    provider: str
    model: str
    disclaimer: str = (
        "AI-generated practice evaluation is for self-study only and is not a "
        "guaranteed recruiter assessment."
    )
