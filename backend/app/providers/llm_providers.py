"""Configurable external LLM provider implementations."""

import json
import re
from typing import Any

import httpx

from ..config import Settings
from .base import (
    LLMConfigurationError,
    LLMProvider,
    LLMResponseValidationError,
    LLMUpstreamError,
)


def _extract_json_object(raw_text: str) -> dict[str, Any]:
    """Parses a JSON object from raw model output, stripping optional fences."""
    cleaned = raw_text.strip()
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned).strip()

    try:
        parsed = json.loads(cleaned)
    except json.JSONDecodeError as exc:
        match = re.search(r"\{.*\}", cleaned, re.DOTALL)
        if not match:
            raise LLMResponseValidationError(
                "External LLM did not return valid JSON."
            ) from exc
        try:
            parsed = json.loads(match.group(0))
        except json.JSONDecodeError as inner_exc:
            raise LLMResponseValidationError(
                "External LLM returned malformed JSON."
            ) from inner_exc

    if not isinstance(parsed, dict):
        raise LLMResponseValidationError("External LLM JSON root must be an object.")
    return parsed


class OpenAICompatibleProvider(LLMProvider):
    """Provider for OpenAI and OpenAI-compatible Chat Completions endpoints."""

    def __init__(
        self,
        *,
        provider_name: str,
        api_key: str,
        model_name: str,
        base_url: str,
        timeout_seconds: float,
    ) -> None:
        self.provider_name = provider_name
        self.model_name = model_name
        self._api_key = api_key
        self._base_url = (base_url or "https://api.openai.com/v1").rstrip("/")
        self._timeout = timeout_seconds

    async def generate_json(
        self,
        *,
        system_prompt: str,
        user_prompt: str,
    ) -> dict[str, Any]:
        url = f"{self._base_url}/chat/completions"
        headers = {
            "Authorization": f"Bearer {self._api_key}",
            "Content-Type": "application/json",
        }
        payload = {
            "model": self.model_name,
            "temperature": 0.2,
            "response_format": {"type": "json_object"},
            "messages": [
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": user_prompt},
            ],
        }
        try:
            async with httpx.AsyncClient(timeout=self._timeout) as client:
                resp = await client.post(url, headers=headers, json=payload)
        except httpx.HTTPError as exc:
            raise LLMUpstreamError(
                f"Failed to reach {self.provider_name} API: {exc}"
            ) from exc

        if resp.status_code >= 400:
            raise LLMUpstreamError(
                f"{self.provider_name} API returned HTTP {resp.status_code}."
            )

        data = resp.json()
        try:
            content = data["choices"][0]["message"]["content"]
        except (KeyError, IndexError, TypeError) as exc:
            raise LLMResponseValidationError(
                f"Unexpected response shape from {self.provider_name}."
            ) from exc
        return _extract_json_object(str(content))


class GeminiProvider(LLMProvider):
    """Provider for Google Gemini REST API (`generateContent`)."""

    def __init__(
        self,
        *,
        api_key: str,
        model_name: str,
        base_url: str,
        timeout_seconds: float,
    ) -> None:
        self.provider_name = "gemini"
        self.model_name = model_name
        self._api_key = api_key
        self._base_url = (
            base_url or "https://generativelanguage.googleapis.com/v1beta"
        ).rstrip("/")
        self._timeout = timeout_seconds

    async def generate_json(
        self,
        *,
        system_prompt: str,
        user_prompt: str,
    ) -> dict[str, Any]:
        url = (
            f"{self._base_url}/models/{self.model_name}:generateContent"
            f"?key={self._api_key}"
        )
        payload = {
            "system_instruction": {"parts": [{"text": system_prompt}]},
            "contents": [{"role": "user", "parts": [{"text": user_prompt}]}],
            "generationConfig": {
                "temperature": 0.2,
                "responseMimeType": "application/json",
            },
        }
        try:
            async with httpx.AsyncClient(timeout=self._timeout) as client:
                resp = await client.post(url, json=payload)
        except httpx.HTTPError as exc:
            raise LLMUpstreamError(f"Failed to reach Gemini API: {exc}") from exc

        if resp.status_code >= 400:
            raise LLMUpstreamError(f"Gemini API returned HTTP {resp.status_code}.")

        data = resp.json()
        try:
            content = data["candidates"][0]["content"]["parts"][0]["text"]
        except (KeyError, IndexError, TypeError) as exc:
            raise LLMResponseValidationError(
                "Unexpected response shape from Gemini."
            ) from exc
        return _extract_json_object(str(content))


class AnthropicProvider(LLMProvider):
    """Provider for Anthropic Messages API."""

    def __init__(
        self,
        *,
        api_key: str,
        model_name: str,
        base_url: str,
        timeout_seconds: float,
    ) -> None:
        self.provider_name = "anthropic"
        self.model_name = model_name
        self._api_key = api_key
        self._base_url = (base_url or "https://api.anthropic.com/v1").rstrip("/")
        self._timeout = timeout_seconds

    async def generate_json(
        self,
        *,
        system_prompt: str,
        user_prompt: str,
    ) -> dict[str, Any]:
        url = f"{self._base_url}/messages"
        headers = {
            "x-api-key": self._api_key,
            "anthropic-version": "2023-06-01",
            "Content-Type": "application/json",
        }
        payload = {
            "model": self.model_name,
            "max_tokens": 2048,
            "temperature": 0.2,
            "system": system_prompt,
            "messages": [{"role": "user", "content": user_prompt}],
        }
        try:
            async with httpx.AsyncClient(timeout=self._timeout) as client:
                resp = await client.post(url, headers=headers, json=payload)
        except httpx.HTTPError as exc:
            raise LLMUpstreamError(f"Failed to reach Anthropic API: {exc}") from exc

        if resp.status_code >= 400:
            raise LLMUpstreamError(
                f"Anthropic API returned HTTP {resp.status_code}."
            )

        data = resp.json()
        try:
            content = data["content"][0]["text"]
        except (KeyError, IndexError, TypeError) as exc:
            raise LLMResponseValidationError(
                "Unexpected response shape from Anthropic."
            ) from exc
        return _extract_json_object(str(content))


def create_llm_provider(settings: Settings) -> LLMProvider:
    """Instantiates the configured [LLMProvider] or raises [LLMConfigurationError]."""
    if not settings.is_llm_configured:
        raise LLMConfigurationError(
            "External LLM API key is not configured. Set LLM_API_KEY in backend/.env."
        )

    provider = settings.llm_provider
    if provider in ("openai", "openai_compatible"):
        return OpenAICompatibleProvider(
            provider_name=provider,
            api_key=settings.llm_api_key,
            model_name=settings.llm_model,
            base_url=settings.llm_base_url,
            timeout_seconds=settings.llm_timeout_seconds,
        )
    if provider == "gemini":
        return GeminiProvider(
            api_key=settings.llm_api_key,
            model_name=settings.llm_model,
            base_url=settings.llm_base_url,
            timeout_seconds=settings.llm_timeout_seconds,
        )
    if provider == "anthropic":
        return AnthropicProvider(
            api_key=settings.llm_api_key,
            model_name=settings.llm_model,
            base_url=settings.llm_base_url,
            timeout_seconds=settings.llm_timeout_seconds,
        )

    raise LLMConfigurationError(
        f"Unsupported LLM_PROVIDER '{provider}'. "
        "Supported values: openai, gemini, anthropic, openai_compatible."
    )
