"""
Quests router — the daily/weekly quest board and XP claims.

    GET  /quests          board with live progress, measured from GitHub
    POST /quests/claim    pay out every finished quest (or the ones listed)
    POST /quest/complete  legacy single-quest claim, kept for older app builds

Every endpoint takes tz_offset (minutes east of UTC, e.g. 180 for UTC+3) so
"today" and "this week" match the user's own calendar.
"""

import httpx
from fastapi import APIRouter, HTTPException, Query, status

from app.core.dependencies import CurrentUser, DbSession
from app.core.security import decrypt_token
from app.schemas.quest import (
    QuestBoardResponse,
    QuestClaimRequest,
    QuestClaimResponse,
    QuestCompleteRequest,
    QuestCompleteResponse,
)
from app.services.activity_service import MAX_OFFSET_MINUTES, MIN_OFFSET_MINUTES, QuestWindow
from app.services.quest_catalog import resolve_quest
from app.services.quest_service import quest_service, summarize_today

router = APIRouter(tags=["quests"])

TzOffset = Query(
    0,
    ge=MIN_OFFSET_MINUTES,
    le=MAX_OFFSET_MINUTES,
    description="Minutes east of UTC for the user's device, e.g. 180 for UTC+3",
)


def _github_unauthorized() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="GitHub no longer accepts this sign-in. Sign in with GitHub again.",
    )


@router.get("/quests", response_model=QuestBoardResponse)
async def get_quest_board(
    current_user: CurrentUser,
    db: DbSession,
    tz_offset: int = TzOffset,
) -> QuestBoardResponse:
    token = decrypt_token(current_user.encrypted_access_token)
    window = QuestWindow.for_offset(tz_offset)
    try:
        return await quest_service.build_board(db, current_user, token, window)
    except httpx.HTTPStatusError as exc:
        if exc.response.status_code == 401:
            raise _github_unauthorized() from exc
        raise


@router.post("/quests/claim", response_model=QuestClaimResponse)
async def claim_quests(
    payload: QuestClaimRequest,
    current_user: CurrentUser,
    db: DbSession,
    tz_offset: int = TzOffset,
) -> QuestClaimResponse:
    token = decrypt_token(current_user.encrypted_access_token)
    window = QuestWindow.for_offset(tz_offset)
    try:
        return await quest_service.claim(db, current_user, token, window, payload.quest_ids)
    except httpx.HTTPStatusError as exc:
        if exc.response.status_code == 401:
            raise _github_unauthorized() from exc
        raise


@router.post("/quest/complete", response_model=QuestCompleteResponse)
async def complete_quest(
    request: QuestCompleteRequest,
    current_user: CurrentUser,
    db: DbSession,
    tz_offset: int = TzOffset,
) -> QuestCompleteResponse:
    """Claim a single quest. Verified against GitHub; pays at most once per period."""
    quest = resolve_quest(request.quest_id, request.quest_type)
    if quest is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"No quest called '{request.quest_id}'",
        )

    token = decrypt_token(current_user.encrypted_access_token)
    window = QuestWindow.for_offset(tz_offset)
    try:
        snapshot = await quest_service.activity.snapshot(token, current_user.github_username, window)
        claim = await quest_service.claim(
            db, current_user, token, window, [quest.key], snapshot=snapshot
        )
    except httpx.HTTPStatusError as exc:
        if exc.response.status_code == 401:
            raise _github_unauthorized() from exc
        raise

    result = claim.results[0]
    messages = {
        "claimed": f"Verified. +{result.xp_earned} XP for \"{quest.title}\".",
        "already_claimed": f"You already collected XP for \"{quest.title}\" this period.",
        "not_done": f"GitHub doesn't show \"{quest.title}\" as done yet. New activity can take a few minutes to appear.",
    }

    return QuestCompleteResponse(
        quest_id=quest.key,
        verified=result.status in ("claimed", "already_claimed"),
        xp_earned=result.xp_earned,
        new_total_xp=claim.total_xp,
        new_level=claim.level,
        message=messages.get(result.status, "Could not verify quest completion."),
        activity_summary=summarize_today(snapshot),
    )
