"""
Leaderboard schemas.
"""

from datetime import datetime

from pydantic import BaseModel


class LeaderboardEntryResponse(BaseModel):
    user_id: str
    username: str
    avatar_url: str = ""
    # XP earned in the requested period (week or month). The name is kept for
    # older app builds that read it for both tabs.
    weekly_xp: int = 0
    total_xp: int = 0
    rank: int
    league_tier: str = "Bronze"
    current_streak: int = 0


class LeaderboardResponse(BaseModel):
    period: str
    period_ends_at: datetime | None = None
    entries: list[LeaderboardEntryResponse]
    me: LeaderboardEntryResponse | None = None
