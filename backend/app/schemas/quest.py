"""
Quest schemas — request/response models for quest completion verification.
"""

from pydantic import BaseModel, Field


class QuestActivitySummary(BaseModel):
    """Summary of the user's recent activity used for verification."""
    commits_today: int = 0
    prs_today: int = 0
    reviews_today: int = 0
    issues_closed_today: int = 0


class QuestCompleteRequest(BaseModel):
    """Sent when a user claims they completed a quest."""
    quest_id: str = Field(..., description="Unique quest identifier from the Flutter app")
    quest_type: str = Field(
        ...,
        description="Quest type: commit, pullRequest, codeReview, issueFix",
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
# codelingo-24
