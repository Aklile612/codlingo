"""
Recommendation schemas — response models for the smart recommendation engine.
"""

from datetime import datetime

from pydantic import BaseModel, Field


class RecommendedIssueResponse(BaseModel):
    """A specific issue within a recommended repository."""
    issue_number: int
    title: str
    url: str
    body_preview: str = ""
    labels: list[str] = Field(default_factory=list)

    kind: str = "task"
    # "bug", "feature", "docs", "tests", "cleanup" or "task"
    why: str = ""
    # 'Maintainers labeled it "help wanted".'

    difficulty: str = "easy"
    # "easy", "medium", "hard"
    difficulty_score: float = 0.0
    comment_count: int = 0

    suggested_action: str = ""
    # "Fix this bug", "Build this feature", "Improve the docs", "Add the missing tests"

    model_config = {"from_attributes": True}


class RecommendedRepoResponse(BaseModel):
    """A recommended repository with matching issues."""
    repo_full_name: str
    repo_description: str = ""
    repo_url: str
    repo_language: str | None = None
    repo_stars: int = 0
    repo_forks: int = 0
    repo_topics: list[str] = Field(default_factory=list)
    repo_license: str | None = None
    # Pull requests from outside contributors merged in the last four months.
    outside_merged_prs: int = 0

    match_score: float = Field(
        default=0.0,
        ge=0.0,
        le=1.0,
        description="How well this repo matches the user's profile (0.0 – 1.0)",
    )
    match_reason: str = ""
    # "Written in Python, your main language. Maintainers merged 4 pull requests ..."
    suggested_action: str = ""
    # The suggested action of the repo's best issue.

    issues: list[RecommendedIssueResponse] = Field(default_factory=list)

    model_config = {"from_attributes": True}


class RecommendationListResponse(BaseModel):
    """Top-level response containing a list of recommendations."""
    user_id: str
    github_username: str
    total: int = 0
    generated_at: datetime
    expires_at: datetime
    # "new", "growing" or "experienced": sets how big the recommended projects are.
    contributor_level: str = "new"
    recommendations: list[RecommendedRepoResponse] = Field(default_factory=list)



class DeepRepoRecommendationResponse(BaseModel):
    """Deep suggestions for a single specific repository."""
    repo_full_name: str
    repo_description: str = ""
    repo_url: str
    repo_language: str | None = None
    repo_stars: int = 0

    match_reason: str = ""
    issues: list[RecommendedIssueResponse] = Field(default_factory=list)
    pr_opportunities: list[str] = Field(default_factory=list)
    # ["Refactor the auth module", "Add unit tests for utils", ...]
    doc_improvements: list[str] = Field(default_factory=list)
    # ["README is missing installation steps", "API docs are outdated"]
