"""FastAPI entrypoint for Career Assistant AI Resume & ATS Analyzer."""

from typing import Callable, Optional
from fastapi import Depends, FastAPI, Header, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from .config import Settings, load_settings
from .data.role_profiles import ROLE_PROFILES, list_role_names
from .models import (
    AnalyzeResumeRequest,
    CareerRoadmapRequest,
    CareerRoadmapResponse,
    EvaluateInterviewAnswerRequest,
    EvaluateInterviewAnswerResponse,
    GenerateInterviewRequest,
    GenerateInterviewResponse,
    HealthResponse,
    ImproveResumeRequest,
    JobMatchRequest,
    JobMatchResponse,
    JobRecommendationsRequest,
    JobRecommendationsResponse,
    ResumeAnalysisResponse,
    ResumeImproveResponse,
)
from .providers.base import (
    LLMConfigurationError,
    LLMProvider,
    LLMResponseValidationError,
    LLMUpstreamError,
)
from .providers.llm_providers import create_llm_provider
from .services.analyzer_service import ResumeAnalyzerService
from .services.auth_guard import (
    AuthVerificationError,
    AuthenticatedUser,
    TokenVerifier,
    enforce_user_ownership,
    verify_firebase_id_token_via_rest,
)
from .services.career_roadmap_service import CareerRoadmapService
from .services.interview_service import InterviewPrepService
from .services.job_matcher_service import JobMatcherService
from .services.job_recommendations_service import JobRecommendationsService
from .services.resume_improver_service import ResumeImproverService


def create_app(
    *,
    settings_loader: Callable[[], Settings] = load_settings,
    provider_factory: Callable[[Settings], LLMProvider] = create_llm_provider,
    token_verifier: Optional[TokenVerifier] = None,
) -> FastAPI:
    """Creates and configures the FastAPI application."""
    initial_settings = settings_loader()
    app = FastAPI(
        title="Career Assistant AI Resume Analyzer",
        version="1.0.0",
        description="Backend API for AI-powered resume review and ATS compatibility scoring.",
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=initial_settings.allowed_origins,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    def get_settings() -> Settings:
        return settings_loader()

    def get_analyzer_service(
        settings: Settings = Depends(get_settings),
    ) -> ResumeAnalyzerService:
        provider = provider_factory(settings)
        return ResumeAnalyzerService(provider)

    def get_improver_service(
        settings: Settings = Depends(get_settings),
    ) -> ResumeImproverService:
        provider = provider_factory(settings)
        return ResumeImproverService(provider)

    def get_interview_service(
        settings: Settings = Depends(get_settings),
    ) -> InterviewPrepService:
        provider = provider_factory(settings)
        return InterviewPrepService(provider)

    async def verify_request_ownership(
        authorization: Optional[str] = Header(default=None),
        x_user_id: Optional[str] = Header(default=None),
        settings: Settings = Depends(get_settings),
    ) -> Optional[AuthenticatedUser]:
        verifier: TokenVerifier = token_verifier or (
            lambda token: verify_firebase_id_token_via_rest(
                token,
                firebase_web_api_key=settings.firebase_web_api_key,
            )
        )
        return await enforce_user_ownership(
            authorization_header=authorization,
            claimed_user_id=x_user_id,
            require_auth=settings.require_auth,
            verifier=verifier,
            allow_unverified_when_optional=(
                token_verifier is None and not settings.firebase_web_api_key.strip()
            ),
        )

    @app.exception_handler(AuthVerificationError)
    async def handle_auth_error(
        _request: Request, exc: AuthVerificationError
    ) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content={"code": exc.code, "detail": exc.detail},
        )

    @app.exception_handler(LLMConfigurationError)
    async def handle_config_error(
        _request: Request, exc: LLMConfigurationError
    ) -> JSONResponse:
        return JSONResponse(
            status_code=503,
            content={"code": "llm_not_configured", "detail": str(exc)},
        )

    @app.exception_handler(LLMUpstreamError)
    async def handle_upstream_error(
        _request: Request, exc: LLMUpstreamError
    ) -> JSONResponse:
        return JSONResponse(
            status_code=502,
            content={"code": "llm_upstream_error", "detail": str(exc)},
        )

    @app.exception_handler(LLMResponseValidationError)
    async def handle_validation_error(
        _request: Request, exc: LLMResponseValidationError
    ) -> JSONResponse:
        return JSONResponse(
            status_code=502,
            content={"code": "llm_invalid_response", "detail": str(exc)},
        )

    @app.get("/")
    async def root() -> dict[str, str]:
        return {
            "service": "Career Assistant AI Backend",
            "status": "ok",
            "health": "/health",
            "docs": "/docs",
        }

    @app.get("/health", response_model=HealthResponse)
    async def health(settings: Settings = Depends(get_settings)) -> HealthResponse:
        return HealthResponse(
            status="ok",
            llm_configured=settings.is_llm_configured,
            provider=settings.llm_provider,
            model=settings.llm_model,
        )

    @app.get("/api/v1/users/{user_id}/access-check")
    async def check_user_ownership(
        user_id: str,
        authorization: Optional[str] = Header(default=None),
        settings: Settings = Depends(get_settings),
    ) -> dict[str, object]:
        verifier: TokenVerifier = token_verifier or (
            lambda token: verify_firebase_id_token_via_rest(
                token,
                firebase_web_api_key=settings.firebase_web_api_key,
            )
        )
        user = await enforce_user_ownership(
            authorization_header=authorization,
            claimed_user_id=user_id,
            require_auth=True,
            verifier=verifier,
        )
        return {"authorized": True, "uid": user.uid if user else user_id}

    @app.post(
        "/api/v1/analyze-resume",
        response_model=ResumeAnalysisResponse,
    )
    async def analyze_resume(
        payload: AnalyzeResumeRequest,
        _user: Optional[AuthenticatedUser] = Depends(verify_request_ownership),
        service: ResumeAnalyzerService = Depends(get_analyzer_service),
    ) -> ResumeAnalysisResponse:
        return await service.analyze(payload)

    matcher_service = JobMatcherService()

    @app.get("/api/v1/roles")
    async def list_roles() -> dict[str, object]:
        return {
            "roles": list_role_names(),
            "profiles": {
                name: {
                    "required_skills": list(profile.required_skills),
                    "preferred_skills": list(profile.preferred_skills),
                    "qualifications": list(profile.qualifications),
                }
                for name, profile in ROLE_PROFILES.items()
            },
        }

    @app.post(
        "/api/v1/job-match",
        response_model=JobMatchResponse,
    )
    async def match_job(
        payload: JobMatchRequest,
        _user: Optional[AuthenticatedUser] = Depends(verify_request_ownership),
    ) -> JobMatchResponse:
        return matcher_service.analyze(payload)

    @app.post(
        "/api/v1/improve-resume",
        response_model=ResumeImproveResponse,
    )
    async def improve_resume(
        payload: ImproveResumeRequest,
        _user: Optional[AuthenticatedUser] = Depends(verify_request_ownership),
        service: ResumeImproverService = Depends(get_improver_service),
    ) -> ResumeImproveResponse:
        return await service.improve(payload)

    roadmap_service = CareerRoadmapService()

    @app.post(
        "/api/v1/job-recommendations",
        response_model=JobRecommendationsResponse,
    )
    async def recommend_jobs(
        payload: JobRecommendationsRequest,
        _user: Optional[AuthenticatedUser] = Depends(verify_request_ownership),
        settings: Settings = Depends(get_settings),
    ) -> JobRecommendationsResponse:
        service = JobRecommendationsService(settings)
        return await service.recommend(payload)

    @app.post(
        "/api/v1/career-roadmap",
        response_model=CareerRoadmapResponse,
    )
    async def career_roadmap(
        payload: CareerRoadmapRequest,
        _user: Optional[AuthenticatedUser] = Depends(verify_request_ownership),
    ) -> CareerRoadmapResponse:
        return roadmap_service.build_roadmap(payload)

    @app.post(
        "/api/v1/interview/generate",
        response_model=GenerateInterviewResponse,
    )
    async def generate_interview(
        payload: GenerateInterviewRequest,
        _user: Optional[AuthenticatedUser] = Depends(verify_request_ownership),
        service: InterviewPrepService = Depends(get_interview_service),
    ) -> GenerateInterviewResponse:
        return await service.generate_questions(payload)

    @app.post(
        "/api/v1/interview/evaluate",
        response_model=EvaluateInterviewAnswerResponse,
    )
    async def evaluate_interview(
        payload: EvaluateInterviewAnswerRequest,
        _user: Optional[AuthenticatedUser] = Depends(verify_request_ownership),
        service: InterviewPrepService = Depends(get_interview_service),
    ) -> EvaluateInterviewAnswerResponse:
        return await service.evaluate_answer(payload)

    return app


app = create_app()
