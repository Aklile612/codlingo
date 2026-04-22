"""
Contribution model — tracks recent commits, PRs, issues, reviews.
"""

from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin, generate_uuid


class UserContribution(Base, TimestampMixin):
    __tablename__ = "user_contributions"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=generate_uuid)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )

    # ── Contribution data ───────────────────────────────────
    contribution_type: Mapped[str] = mapped_column(
        String(50), nullable=False
    )
    # "commit", "pull_request", "issue", "review"

    repo_full_name: Mapped[str] = mapped_column(String(512), nullable=False)
    title: Mapped[str] = mapped_column(String(1024), default="")
    url: Mapped[str] = mapped_column(String(1024), default="")
    body: Mapped[str] = mapped_column(Text, default="")
    state: Mapped[str] = mapped_column(String(50), default="")
    # "open", "closed", "merged"

    contributed_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), nullable=False
    )

    # ── Relationships ──────────────────────────────────────
    user: Mapped["User"] = relationship("User", back_populates="contributions")

    def __repr__(self) -> str:
        return f"<UserContribution {self.contribution_type} in {self.repo_full_name}>"


from app.models.user import User  # noqa: E402
# codelingo-60
# codelingo-63
# codelingo-66
