import json
from collections.abc import AsyncGenerator

import httpx

from app.config import get_settings


class GeminiAPIError(Exception):
    def __init__(self, message: str, retryable: bool = True) -> None:
        super().__init__(message)
        self.message = message
        self.retryable = retryable


def build_gemini_contents(history: list[dict[str, str]]) -> list[dict]:
    """Convert [{role: 'user'|'assistant', content: str}] to Gemini API contents format."""
    contents: list[dict] = []
    for item in history:
        role = "model" if item["role"] == "assistant" else "user"
        contents.append(
            {
                "role": role,
                "parts": [{"text": item["content"]}],
            }
        )
    return contents


async def stream_gemini_response(
    history: list[dict[str, str]],
) -> AsyncGenerator[str, None]:
    settings = get_settings()
    if not settings.gemini_api_key:
        raise GeminiAPIError(
            "GEMINI_API_KEY belum dikonfigurasi di server.",
            retryable=False,
        )

    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{settings.gemini_model}:streamGenerateContent"
    )
    params = {"alt": "sse", "key": settings.gemini_api_key}
    payload: dict = {
        "contents": build_gemini_contents(history),
    }
    if settings.gemini_system_prompt.strip():
        payload["system_instruction"] = {
            "parts": [{"text": settings.gemini_system_prompt.strip()}]
        }

    timeout = httpx.Timeout(connect=15.0, read=120.0, write=15.0, pool=15.0)
    try:
        async with httpx.AsyncClient(timeout=timeout) as client:
            async with client.stream("POST", url, params=params, json=payload) as response:
                if response.status_code != 200:
                    body = await response.aread()
                    error_text = body.decode("utf-8", errors="ignore")
                    retryable = response.status_code in {408, 429, 500, 502, 503, 504}
                    try:
                        parsed = json.loads(error_text)
                        api_message = parsed.get("error", {}).get("message", "")
                    except json.JSONDecodeError:
                        api_message = ""
                    message = (
                        f"Layanan AI mengembalikan status {response.status_code}."
                        + (f" ({api_message})" if api_message else "")
                    )
                    raise GeminiAPIError(message=message, retryable=retryable)

                async for line in response.aiter_lines():
                    if not line or not line.startswith("data:"):
                        continue
                    data_str = line[5:].strip()
                    if not data_str or data_str == "[DONE]":
                        continue
                    try:
                        chunk_json = json.loads(data_str)
                    except json.JSONDecodeError:
                        continue

                    candidates = chunk_json.get("candidates") or []
                    if not candidates:
                        continue
                    parts = candidates[0].get("content", {}).get("parts") or []
                    for part in parts:
                        text = part.get("text")
                        if text:
                            yield text
    except httpx.TimeoutException as exc:
        raise GeminiAPIError(
            "Waktu tunggu ke layanan AI habis. Silakan coba lagi.",
            retryable=True,
        ) from exc
    except httpx.RequestError as exc:
        raise GeminiAPIError(
            "Gagal terhubung ke layanan AI. Periksa koneksi internet server.",
            retryable=True,
        ) from exc
