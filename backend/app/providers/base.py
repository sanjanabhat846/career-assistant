"""Base abstractions and exceptions for configurable LLM providers."""

from abc import ABC, abstractmethod
from typing import Any


class LLMConfigurationError(Exception):
    """Raised when the external LLM provider or API key is missing/invalid."""


class LLMUpstreamError(Exception):
    """Raised when the external LLM API request fails or times out."""


class LLMResponseValidationError(Exception):
    """Raised when the LLM output is not valid JSON matching the schema."""


class LLMProvider(ABC):
    """Abstract interface allowing LLM providers to be swapped via config."""

    provider_name: str
    model_name: str

    @abstractmethod
    async def generate_json(
        self,
        *,
        system_prompt: str,
        user_prompt: str,
    ) -> dict[str, Any]:
        """Executes a prompt and returns parsed JSON object output."""
