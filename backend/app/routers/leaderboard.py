"""
Leaderboard router — GET /leaderboard.
"""

from typing import Literal

from fastapi import APIRouter
from sqlalchemy import asc, desc, select

from app.core.dependencies import CurrentUser, DbSession
from app.models.user import User
from app.schemas.leaderboard import LeaderboardEntryResponse, LeaderboardResponse

router = APIRouter(prefix="/leaderboard", tags=["leaderboard"])


def _league_tier_from_xp(xp: int) -> str:
    if xp >= 5000:
        return "Diamond"
    if xp >= 2000:
        return "Gold"
    if xp >= 500:
        return "Silver"
    return "Bronze"


@router.get("", response_model=LeaderboardResponse)
async def get_leaderboard(
    _current_user: CurrentUser,
    db: DbSession,
    period: Literal["weekly", "monthly"] = "weekly",
    limit: int = 50,
) -> LeaderboardResponse:
    """
    Return ranked users by XP.

    The app currently stores total XP on the backend. Until per-period XP
    snapshots are introduced, the same ranking powers both weekly/monthly views.
    """
    safe_limit = max(1, min(limit, 100))

    stmt = (
        select(User)
        .where(User.is_active.is_(True))
        .order_by(desc(User.xp), desc(User.current_streak), asc(User.created_at))
        .limit(safe_limit)
    )
    result = await db.execute(stmt)
    users = result.scalars().all()

    entries = [
        LeaderboardEntryResponse(
            user_id=user.id,
            username=user.github_username or user.display_name,
            avatar_url=user.avatar_url or "",
            weekly_xp=user.xp,
            rank=index,
            league_tier=_league_tier_from_xp(user.xp),
            current_streak=user.current_streak,
        )
        for index, user in enumerate(users, start=1)
    ]

    return LeaderboardResponse(period=period, entries=entries)
# codelingo-45
