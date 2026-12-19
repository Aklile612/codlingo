"""
Leaderboard router — GET /leaderboard.

Ranks users by XP earned from quest claims in the current period, so a new
user can win the week against someone with a big lifetime total.
"""

from datetime import datetime, timedelta, timezone
from typing import Literal

from fastapi import APIRouter
from sqlalchemy import and_, func, or_, select

from app.core.dependencies import CurrentUser, DbSession
from app.models.quest_claim import QuestClaim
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


def period_bounds(period: str, now: datetime | None = None) -> tuple[datetime, datetime]:
    """Start and end of the current UTC week (Monday) or month."""
    now = (now or datetime.now(timezone.utc)).astimezone(timezone.utc)
    midnight = now.replace(hour=0, minute=0, second=0, microsecond=0)
    if period == "monthly":
        start = midnight.replace(day=1)
        end = (start + timedelta(days=32)).replace(day=1)
        return start, end
    start = midnight - timedelta(days=now.weekday())
    return start, start + timedelta(days=7)


def ranked_leaderboard_query(start: datetime, limit: int, user_id: str):
    """Users ranked by XP claimed since [start]; the top [limit] plus [user_id]'s row."""
    period_xp = func.coalesce(func.sum(QuestClaim.xp_awarded), 0)
    ranked = (
        select(
            User.id.label("user_id"),
            User.github_username.label("username"),
            User.avatar_url.label("avatar_url"),
            User.xp.label("total_xp"),
            User.current_streak.label("current_streak"),
            period_xp.label("period_xp"),
            func.row_number()
            .over(
                order_by=(
                    period_xp.desc(),
                    User.current_streak.desc(),
                    User.created_at.asc(),
                )
            )
            .label("rank"),
        )
        .select_from(User)
        .outerjoin(
            QuestClaim,
            and_(QuestClaim.user_id == User.id, QuestClaim.created_at >= start),
        )
        .where(User.is_active.is_(True))
        .group_by(User.id)
        .subquery()
    )

    return (
        select(ranked)
        .where(or_(ranked.c.rank <= limit, ranked.c.user_id == user_id))
        .order_by(ranked.c.rank)
    )


@router.get("", response_model=LeaderboardResponse)
async def get_leaderboard(
    current_user: CurrentUser,
    db: DbSession,
    period: Literal["weekly", "monthly"] = "weekly",
    limit: int = 50,
) -> LeaderboardResponse:
    safe_limit = max(1, min(limit, 100))
    start, end = period_bounds(period)
    rows = (await db.execute(ranked_leaderboard_query(start, safe_limit, current_user.id))).all()

    def to_entry(row) -> LeaderboardEntryResponse:
        return LeaderboardEntryResponse(
            user_id=row.user_id,
            username=row.username,
            avatar_url=row.avatar_url or "",
            weekly_xp=int(row.period_xp or 0),
            total_xp=int(row.total_xp or 0),
            rank=int(row.rank),
            league_tier=_league_tier_from_xp(int(row.total_xp or 0)),
            current_streak=int(row.current_streak or 0),
        )

    entries = [to_entry(row) for row in rows if row.rank <= safe_limit]
    me = next((to_entry(row) for row in rows if row.user_id == current_user.id), None)

    return LeaderboardResponse(period=period, period_ends_at=end, entries=entries, me=me)
