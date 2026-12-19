"""
Quest schemas — the quest board, claims, and the legacy single-quest endpoint.
"""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field


class QuestActivitySummary(BaseModel):
    """What the user did today (local day), used for display and debugging."""
    commits_today: int = 0
    prs_today: int = 0
    reviews_today: int = 0
    issues_closed_today: int = 0
    issues_fixed_today: int = 0


class QuestProgressResponse(BaseModel):
    key: str
    period: Literal["daily", "weekly"]
    type: str
    title: str
    description: str
    xp: int
    target: int
    progress: int
    completed: bool
    claimed: bool
    difficulty: str


class QuestBoardResponse(BaseModel):
    date: str
    week_start: str
    day_ends_at: datetime
    week_ends_at: datetime

    current_streak: int = 0
    longest_streak: int = 0
    active_today: bool = False

    total_xp: int = 0
    level: int = 1
    weekly_xp: int = 0

    quests: list[QuestProgressResponse] = Field(default_factory=list)
    activity: QuestActivitySummary = Field(default_factory=QuestActivitySummary)


class QuestClaimRequest(BaseModel):
    """Claim specific quests, or every finished quest when quest_ids is omitted."""
    quest_ids: list[str] | None = None


class QuestClaimResult(BaseModel):
    key: str
    title: str = ""
    status: Literal["claimed", "already_claimed", "not_done", "unknown"]
    xp_earned: int = 0


class QuestClaimResponse(BaseModel):
    results: list[QuestClaimResult] = Field(default_factory=list)
    xp_earned: int = 0
    total_xp: int = 0
    level: int = 1
    leveled_up: bool = False
    weekly_xp: int = 0


# ── Legacy single-quest endpoint ────────────────────────────


class QuestCompleteRequest(BaseModel):
    """Sent when a user claims they completed a quest."""
    quest_id: str = Field(..., description="Quest key from GET /quests, e.g. 'daily_pr'")
    quest_type: str | None = Field(
        default=None,
        description="Legacy: commit, pullRequest, codeReview, issueFix",
    )
    evidence_url: str | None = Field(
        default=None,
        description="Optional GitHub URL as proof (PR link, commit SHA, etc.)",
    )


class QuestCompleteResponse(BaseModel):
    """Response after verifying quest completion."""
    quest_id: str
    verified: bool = False
    xp_earned: int = 0
    new_total_xp: int = 0
    new_level: int = 1
    message: str = ""
    activity_summary: QuestActivitySummary | None = None
