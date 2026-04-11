"""
User model — stores GitHub profile data, gamification state, and encrypted token.
"""

from datetime import datetime

from sqlalchemy import Boolean, Integer, JSON, String, Text, DateTime
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin, generate_uuid


class User(Base, TimestampMixin):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=generate_uuid)
    github_id: Mapped[int] = mapped_column(Integer, unique=True, index=True, nullable=False)
    github_username: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    display_name: Mapped[str] = mapped_column(String(255), default="")
    avatar_url: Mapped[str] = mapped_column(String(1024), default="")
    email: Mapped[str] = mapped_column(String(320), default="")
    bio: Mapped[str] = mapped_column(Text, default="")
    location: Mapped[str] = mapped_column(String(255), default="")
    company: Mapped[str] = mapped_column(String(255), default="")
    blog: Mapped[str] = mapped_column(String(1024), default="")

    # ── Encrypted credentials ───────────────────────────────
    encrypted_access_token: Mapped[str] = mapped_column(String(1024), nullable=False)
    token_hash: Mapped[str] = mapped_column(String(64), unique=True, index=True, nullable=False)

    # ── GitHub stats ────────────────────────────────────────
    public_repos_count: Mapped[int] = mapped_column(Integer, default=0)
    followers_count: Mapped[int] = mapped_column(Integer, default=0)
    following_count: Mapped[int] = mapped_column(Integer, default=0)
    top_languages: Mapped[dict] = mapped_column(JSON, default=dict)
    # e.g. {"Python": 45000, "TypeScript": 30000, "Rust": 12000}

    # ── Gamification state ──────────────────────────────────
    xp: Mapped[int] = mapped_column(Integer, default=0)
    level: Mapped[int] = mapped_column(Integer, default=1)
    current_streak: Mapped[int] = mapped_column(Integer, default=0)
    longest_streak: Mapped[int] = mapped_column(Integer, default=0)
    hearts: Mapped[int] = mapped_column(Integer, default=5)
    total_contributions: Mapped[int] = mapped_column(Integer, default=0)
    total_commits: Mapped[int] = mapped_column(Integer, default=0)
    total_prs: Mapped[int] = mapped_column(Integer, default=0)
    total_issues: Mapped[int] = mapped_column(Integer, default=0)
    total_reviews: Mapped[int] = mapped_column(Integer, default=0)

    # ── Sync metadata ──────────────────────────────────────
    last_synced_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    fcm_device_token: Mapped[str | None] = mapped_column(String, nullable=True)

    # ── Relationships ──────────────────────────────────────
    repositories: Mapped[list["UserRepository"]] = relationship(
        "UserRepository", back_populates="user", cascade="all, delete-orphan"
    )
    contributions: Mapped[list["UserContribution"]] = relationship(
        "UserContribution", back_populates="user", cascade="all, delete-orphan"
    )
    recommendations: Mapped[list["Recommendation"]] = relationship(
        "Recommendation", back_populates="user", cascade="all, delete-orphan"
    )

    def __repr__(self) -> str:
        return f"<User {self.github_username} (id={self.id})>"


# Prevent circular import issues — import at module level for type hints
from app.models.repository import UserRepository  # noqa: E402
from app.models.contribution import UserContribution  # noqa: E402
from app.models.recommendation import Recommendation  # noqa: E402
# codelingo-25
