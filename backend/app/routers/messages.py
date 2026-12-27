import json
import uuid
from collections.abc import AsyncGenerator

from fastapi import APIRouter, Depends, Request
from fastapi.responses import StreamingResponse
from slowapi import Limiter
from slowapi.util import get_remote_address
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import SessionLocal, get_db
from app.models import Conversation, Message, User, utcnow
from app.routers.conversations import get_owned_conversation
from app.schemas import StreamMessageRequest
from app.security import get_current_user
from app.services.gemini import GeminiAPIError, stream_gemini_response

router = APIRouter(prefix="/conversations", tags=["Messages"])
limiter = Limiter(key_func=get_remote_address)
settings = get_settings()

DEFAULT_TITLES = {"percakapan baru", "new chat", "obrolan baru"}


def format_sse(event: str, data: dict) -> str:
    return f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"


def generate_auto_title(content: str) -> str:
    cleaned = " ".join(content.strip().split())
    if len(cleaned) <= 50:
        return cleaned
    return cleaned[:47].rstrip() + "..."


@router.post("/{conversation_id}/stream")
@limiter.limit(settings.stream_rate_limit)
async def stream_message(
    request: Request,
    conversation_id: uuid.UUID,
    payload: StreamMessageRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> StreamingResponse:
    conv = get_owned_conversation(conversation_id, current_user.id, db)
    user_text = payload.content.strip()

    # Save user message immediately before starting stream
    user_msg = Message(
        conversation_id=conv.id,
        role="user",
        content=user_text,
    )
    db.add(user_msg)

    if conv.title.strip().lower() in DEFAULT_TITLES:
        conv.title = generate_auto_title(user_text)
    conv.updated_at = utcnow()
    db.commit()
    db.refresh(user_msg)
    db.refresh(conv)

    # Fetch latest N messages for context window, then reverse to chronological order
    recent_messages = (
        db.query(Message)
        .filter(Message.conversation_id == conv.id)
        .order_by(Message.created_at.desc())
        .limit(settings.max_context_messages)
        .all()
    )
    recent_messages.reverse()
    history = [{"role": m.role, "content": m.content} for m in recent_messages]

    conv_id = conv.id
    conv_title = conv.title
    user_msg_id = user_msg.id
    user_msg_created_at = user_msg.created_at.isoformat()

    async def event_generator() -> AsyncGenerator[str, None]:
        yield format_sse(
            "user_saved",
            {
                "message_id": str(user_msg_id),
                "conversation_id": str(conv_id),
                "title": conv_title,
                "created_at": user_msg_created_at,
            },
        )
        yield format_sse("status", {"message": "Sedang berpikir..."})

        collected: list[str] = []
        sent_answering_status = False

        try:
            async for chunk_text in stream_gemini_response(history):
                if not sent_answering_status:
                    yield format_sse("status", {"message": "Menjawab..."})
                    sent_answering_status = True
                collected.append(chunk_text)
                yield format_sse("chunk", {"text": chunk_text})
        except GeminiAPIError as exc:
            yield format_sse(
                "error",
                {"message": exc.message, "retryable": exc.retryable},
            )
            return
        except Exception:
            yield format_sse(
                "error",
                {
                    "message": "Terjadi kesalahan tak terduga di server. Silakan coba lagi.",
                    "retryable": True,
                },
            )
            return

        full_reply = "".join(collected).strip()
        if not full_reply:
            yield format_sse(
                "error",
                {
                    "message": "AI tidak mengembalikan teks jawaban. Silakan coba lagi.",
                    "retryable": True,
                },
            )
            return

        # Persist assistant reply using a fresh DB session inside the async stream
        stream_db = SessionLocal()
        try:
            assistant_msg = Message(
                conversation_id=conv_id,
                role="assistant",
                content=full_reply,
            )
            stream_db.add(assistant_msg)
            parent_conv = stream_db.query(Conversation).filter(Conversation.id == conv_id).first()
            if parent_conv is not None:
                parent_conv.updated_at = utcnow()
            stream_db.commit()
            stream_db.refresh(assistant_msg)
            yield format_sse(
                "done",
                {
                    "message_id": str(assistant_msg.id),
                    "conversation_id": str(conv_id),
                    "created_at": assistant_msg.created_at.isoformat(),
                },
            )
        finally:
            stream_db.close()

    return StreamingResponse(
        event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "Connection": "keep-alive",
            "X-Accel-Buffering": "no",
        },
    )
