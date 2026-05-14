"""
Recommendation model — cached recommendations with expiry + child issues.
"""

from datetime import datetime

from sqlalchemy import DateTime, Float, ForeignKey, Integer, JSON, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin, generate_uuid


class Recommendation(Base, TimestampMixin):
    __tablename__ = "recommendations"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=generate_uuid)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )

    # ── Recommended repo data ───────────────────────────────
    repo_full_name: Mapped[str] = mapped_column(String(512), nullable=False)
    repo_description: Mapped[str] = mapped_column(Text, default="")
    repo_url: Mapped[str] = mapped_column(String(1024), nullable=False)
    repo_language: Mapped[str | None] = mapped_column(String(100), nullable=True)
    repo_stars: Mapped[int] = mapped_column(Integer, default=0)
    repo_forks: Mapped[int] = mapped_column(Integer, default=0)
    repo_topics: Mapped[list] = mapped_column(JSON, default=list)

    # ── Recommendation metadata ─────────────────────────────
    match_score: Mapped[float] = mapped_column(Float, default=0.0)
    match_reason: Mapped[str] = mapped_column(Text, default="")
    # e.g. "Matches your Python & Django experience"
    suggested_action: Mapped[str] = mapped_column(String(255), default="")
    # "Fix this issue", "Improve documentation", "Open a feature PR"

    expires_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    # ── Relationships ──────────────────────────────────────
    user: Mapped["User"] = relationship("User", back_populates="recommendations")
    issues: Mapped[list["RecommendedIssue"]] = relationship(
        "RecommendedIssue", back_populates="recommendation", cascade="all, delete-orphan"
    )

    def __repr__(self) -> str:
        return f"<Recommendation {self.repo_full_name} score={self.match_score:.2f}>"


class RecommendedIssue(Base, TimestampMixin):
    __tablename__ = "recommended_issues"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=generate_uuid)
    recommendation_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("recommendations.id", ondelete="CASCADE"), nullable=False, index=True
    )

    # ── Issue data ──────────────────────────────────────────
    github_issue_number: Mapped[int] = mapped_column(Integer, nullable=False)
    title: Mapped[str] = mapped_column(String(1024), nullable=False)
    url: Mapped[str] = mapped_column(String(1024), nullable=False)
    body_preview: Mapped[str] = mapped_column(Text, default="")
    labels: Mapped[list] = mapped_column(JSON, default=list)
    # ["good first issue", "help wanted"]

    difficulty: Mapped[str] = mapped_column(String(50), default="easy")
    # "easy", "medium", "hard"
    difficulty_score: Mapped[float] = mapped_column(Float, default=0.0)

    comment_count: Mapped[int] = mapped_column(Integer, default=0)
    suggested_action: Mapped[str] = mapped_column(String(255), default="")
    # "Fix this bug", "Add tests", "Improve docs"

    # ── Relationships ──────────────────────────────────────
    recommendation: Mapped["Recommendation"] = relationship(
        "Recommendation", back_populates="issues"
    )

    def __repr__(self) -> str:
        return f"<RecommendedIssue #{self.github_issue_number}: {self.title[:40]}>"


from app.models.user import User  # noqa: E402
# codelingo-137
