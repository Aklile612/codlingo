"""
Leaderboard schemas.
"""

from pydantic import BaseModel


class LeaderboardEntryResponse(BaseModel):
    user_id: str
    username: str
    avatar_url: str = ""
    weekly_xp: int = 0
    rank: int
    league_tier: str = "Bronze"
    current_streak: int = 0


class LeaderboardResponse(BaseModel):
    period: str
    entries: list[LeaderboardEntryResponse]
