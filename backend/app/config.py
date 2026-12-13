"""Backend settings loaded strictly from environment variables / .env."""

from dataclasses import dataclass
import os
from pathlib import Path
from dotenv import load_dotenv

_BACKEND_DIR = Path(__file__).resolve().parent.parent
load_dotenv(_BACKEND_DIR / ".env")

_DEFAULT_MODELS = {
    "openai": "gpt-4o-mini",
    "openai_compatible": "gpt-4o-mini",
    "gemini": "gemini-2.5-flash",
    "anthropic": "claude-3-5-sonnet-latest",
}


@dataclass(frozen=True)
class Settings:
    llm_provider: str
    llm_api_key: str
    llm_model: str
    llm_base_url: str
    llm_timeout_seconds: float
    allowed_origins: list[str]
    jobs_api_provider: str = ""
    jobs_api_key: str = ""
    jobs_app_id: str = ""
    jobs_api_host: str = ""
    jobs_country: str = "in"
    require_auth: bool = False
    firebase_web_api_key: str = ""

    @property
    def is_llm_configured(self) -> bool:
        return bool(self.llm_api_key.strip())

    @property
    def is_jobs_api_configured(self) -> bool:
        provider = self.jobs_api_provider.strip().lower()
        if provider == "adzuna":
            return bool(self.jobs_api_key.strip() and self.jobs_app_id.strip())
        if provider == "jsearch":
            return bool(self.jobs_api_key.strip())
        return False


def load_settings() -> Settings:
    env_path = _BACKEND_DIR / ".env"
    if env_path.exists():
        load_dotenv(env_path, override=True)
    provider = os.getenv("LLM_PROVIDER", "openai").strip().lower()
    api_key = os.getenv("LLM_API_KEY", "").strip()
    default_model = _DEFAULT_MODELS.get(provider, "gpt-4o-mini")
    model = os.getenv("LLM_MODEL", default_model).strip() or default_model
    base_url = os.getenv("LLM_BASE_URL", "").strip()
    timeout_raw = os.getenv("LLM_TIMEOUT_SECONDS", "45").strip()
    try:
        timeout = max(5.0, float(timeout_raw))
    except ValueError:
        timeout = 45.0

    origins_raw = os.getenv("ALLOWED_ORIGINS", "*").strip()
    origins = [o.strip() for o in origins_raw.split(",") if o.strip()] or ["*"]

    return Settings(
        llm_provider=provider,
        llm_api_key=api_key,
        llm_model=model,
        llm_base_url=base_url,
        llm_timeout_seconds=timeout,
        allowed_origins=origins,
        jobs_api_provider=os.getenv("JOBS_API_PROVIDER", "").strip().lower(),
        jobs_api_key=os.getenv("JOBS_API_KEY", "").strip(),
        jobs_app_id=os.getenv("JOBS_APP_ID", "").strip(),
        jobs_api_host=os.getenv("JOBS_API_HOST", "").strip(),
        jobs_country=os.getenv("JOBS_COUNTRY", "in").strip().lower() or "in",
        require_auth=os.getenv("REQUIRE_AUTH", "false").strip().lower()
        in ("1", "true", "yes"),
        firebase_web_api_key=os.getenv("FIREBASE_WEB_API_KEY", "").strip(),
    )
