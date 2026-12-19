"""
Auth schemas — request/response models for GitHub authentication.
"""

from datetime import datetime

from pydantic import BaseModel, Field


# ── Requests ────────────────────────────────────────────────

class GitHubAuthRequest(BaseModel):
    """Sent by the Flutter app after obtaining a GitHub OAuth token."""
    access_token: str = Field(
        ...,
        min_length=10,
        description="GitHub personal access token or OAuth access token",
    )


class GitHubCodeExchangeRequest(BaseModel):
    """Sent by the app with the ?code= from the GitHub OAuth redirect."""
    code: str = Field(..., min_length=4, max_length=256)
    redirect_uri: str | None = Field(default=None, max_length=512)


# ── Responses ───────────────────────────────────────────────

class UserResponse(BaseModel):
    """
    User profile returned to the Flutter app.
    Mirrors the Flutter `UserEntity` fields for seamless integration.
    """
    id: str
    github_id: int
    github_username: str
    display_name: str = ""
    avatar_url: str = ""
    email: str = ""
    bio: str = ""

    # GitHub stats
    public_repos_count: int = 0
    followers_count: int = 0
    top_languages: dict[str, int] = Field(default_factory=dict)

    # Gamification
    xp: int = 0
    level: int = 1
    current_streak: int = 0
    longest_streak: int = 0
    hearts: int = 5
    total_contributions: int = 0
    total_commits: int = 0
    total_prs: int = 0
    total_issues: int = 0
    total_reviews: int = 0

    # Metadata
    last_synced_at: datetime | None = None
    created_at: datetime

    model_config = {"from_attributes": True}


class AuthResponse(BaseModel):
    """Response after successful authentication."""
    user: UserResponse
    message: str = "Authentication successful"
    # Only set by /auth/github/exchange: the app keeps it to call GitHub directly
    # and sends it back as the bearer token for this API.
    access_token: str | None = None
