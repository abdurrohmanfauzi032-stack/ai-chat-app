import asyncio
import os
import sys
import tempfile
from pathlib import Path
from unittest.mock import patch

import httpx

# Add backend directory to sys.path so `app` is importable
BACKEND_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND_DIR))

# Use a temporary SQLite database for automated tests
TEST_DB_FD, TEST_DB_PATH = tempfile.mkstemp(suffix=".db")
os.close(TEST_DB_FD)
os.environ["DATABASE_URL"] = f"sqlite:///{TEST_DB_PATH}"
os.environ["JWT_SECRET"] = "test-secret-key-for-automated-tests-1234567890"
os.environ["GEMINI_API_KEY"] = "fake-test-key"

from app.database import init_db  # noqa: E402
from app.main import app  # noqa: E402
from app.services.gemini import GeminiAPIError  # noqa: E402


async def fake_gemini_stream(history):
    assert len(history) >= 1
    yield "Halo! "
    yield "Ini adalah jawaban uji."


async def failing_gemini_stream(history):
    raise GeminiAPIError("Kuota AI sementara habis.", retryable=True)
    yield ""  # pragma: no cover


def parse_sse_text(raw: str) -> list[tuple[str, str]]:
    events: list[tuple[str, str]] = []
    event_name = "message"
    data_lines: list[str] = []
    for line in raw.splitlines():
        if not line:
            if data_lines:
                events.append((event_name, "\n".join(data_lines)))
            event_name = "message"
            data_lines = []
        elif line.startswith("event:"):
            event_name = line[6:].strip()
        elif line.startswith("data:"):
            data_lines.append(line[5:].strip())
    if data_lines:
        events.append((event_name, "\n".join(data_lines)))
    return events


async def run_tests() -> None:
    init_db()
    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://testserver") as client:
        # 1. Health
        r = await client.get("/health")
        assert r.status_code == 200, r.text
        assert r.json()["status"] == "ok"

        # 2. Register user A
        r = await client.post(
            "/auth/register",
            json={"name": "User A", "email": "a@example.com", "password": "password123"},
        )
        assert r.status_code == 201, r.text
        token_a = r.json()["access_token"]
        headers_a = {"Authorization": f"Bearer {token_a}"}

        # 3. Duplicate email -> 409
        r = await client.post(
            "/auth/register",
            json={"name": "User A2", "email": "a@example.com", "password": "password123"},
        )
        assert r.status_code == 409, r.text

        # 4. Login user A + wrong password -> 401
        r = await client.post(
            "/auth/login",
            json={"email": "a@example.com", "password": "wrong"},
        )
        assert r.status_code == 401, r.text

        r = await client.post(
            "/auth/login",
            json={"email": "a@example.com", "password": "password123"},
        )
        assert r.status_code == 200, r.text

        # 5. /auth/me
        r = await client.get("/auth/me", headers=headers_a)
        assert r.status_code == 200, r.text
        assert r.json()["email"] == "a@example.com"

        # 6. Register user B (for isolation test)
        r = await client.post(
            "/auth/register",
            json={"name": "User B", "email": "b@example.com", "password": "password123"},
        )
        assert r.status_code == 201, r.text
        headers_b = {"Authorization": f"Bearer {r.json()['access_token']}"}

        # 7. Create conversation for A
        r = await client.post("/conversations", json={}, headers=headers_a)
        assert r.status_code == 201, r.text
        conv_id = r.json()["id"]
        assert r.json()["title"] == "Percakapan Baru"

        # 8. User B cannot access A's conversation
        r = await client.get(f"/conversations/{conv_id}", headers=headers_b)
        assert r.status_code == 404, r.text

        # 9. Stream message (mocked Gemini)
        with patch("app.routers.messages.stream_gemini_response", fake_gemini_stream):
            r = await client.post(
                f"/conversations/{conv_id}/stream",
                json={"content": "Jelaskan FastAPI secara singkat"},
                headers=headers_a,
            )
            assert r.status_code == 200, r.text
            events = parse_sse_text(r.text)
            event_names = [e[0] for e in events]
            assert "user_saved" in event_names, event_names
            assert "status" in event_names, event_names
            assert "chunk" in event_names, event_names
            assert "done" in event_names, event_names

        # 10. Verify messages persisted & auto-title updated
        r = await client.get(f"/conversations/{conv_id}", headers=headers_a)
        assert r.status_code == 200, r.text
        detail = r.json()
        assert detail["title"] == "Jelaskan FastAPI secara singkat"
        assert len(detail["messages"]) == 2
        assert detail["messages"][0]["role"] == "user"
        assert detail["messages"][1]["role"] == "assistant"
        assert detail["messages"][1]["content"] == "Halo! Ini adalah jawaban uji."

        # 11. Rename conversation
        r = await client.patch(
            f"/conversations/{conv_id}",
            json={"title": "Catatan FastAPI"},
            headers=headers_a,
        )
        assert r.status_code == 200, r.text
        assert r.json()["title"] == "Catatan FastAPI"

        # 12. Stream error handling emits retryable error event
        with patch("app.routers.messages.stream_gemini_response", failing_gemini_stream):
            r = await client.post(
                f"/conversations/{conv_id}/stream",
                json={"content": "Tes error"},
                headers=headers_a,
            )
            assert r.status_code == 200, r.text
            events = parse_sse_text(r.text)
            event_names = [e[0] for e in events]
            assert "error" in event_names, event_names

        # 13. Delete conversation
        r = await client.delete(f"/conversations/{conv_id}", headers=headers_a)
        assert r.status_code == 204, r.text

        r = await client.get(f"/conversations/{conv_id}", headers=headers_a)
        assert r.status_code == 404, r.text

    print("ALL 13 BACKEND API TESTS PASSED!")


if __name__ == "__main__":
    try:
        asyncio.run(run_tests())
    finally:
        try:
            os.remove(TEST_DB_PATH)
        except OSError:
            pass
