"""
Sync schemas — request/response models for GitHub data synchronization.
"""

from datetime import datetime

from pydantic import BaseModel, Field


# ── Responses ───────────────────────────────────────────────

class SyncedRepoSummary(BaseModel):
    """Lightweight repo summary returned after sync."""
    full_name: str
    language: str | None = None
    stargazers_count: int = 0
    is_owned: bool = True

    model_config = {"from_attributes": True}


class SyncProfileResponse(BaseModel):
    """Response after a full GitHub profile sync."""
    user_id: str
    github_username: str
    repos_synced: int = 0
    contributions_synced: int = 0
    top_languages: dict[str, int] = Field(default_factory=dict)
    synced_at: datetime
    message: str = "Profile sync complete"


class SyncStatusResponse(BaseModel):
    """Status of a background sync task."""
    task_id: str
    status: str = "pending"
    # "pending", "running", "completed", "failed"
    message: str = ""
