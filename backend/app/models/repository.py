"""
Repository model — tracks the user's own repos and starred repos.
"""

from sqlalchemy import Boolean, ForeignKey, Integer, JSON, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.models.base import Base, TimestampMixin, generate_uuid


class UserRepository(Base, TimestampMixin):
    __tablename__ = "user_repositories"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=generate_uuid)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )

    # ── GitHub repo data ────────────────────────────────────
    github_repo_id: Mapped[int] = mapped_column(Integer, nullable=False)
    full_name: Mapped[str] = mapped_column(String(512), nullable=False)
    # e.g. "octocat/Hello-World"
    name: Mapped[str] = mapped_column(String(255), nullable=False)
    description: Mapped[str] = mapped_column(Text, default="")
    html_url: Mapped[str] = mapped_column(String(1024), nullable=False)
    language: Mapped[str | None] = mapped_column(String(100), nullable=True)
    languages: Mapped[dict] = mapped_column(JSON, default=dict)
    # e.g. {"Python": 12000, "JavaScript": 3000}

    stargazers_count: Mapped[int] = mapped_column(Integer, default=0)
    forks_count: Mapped[int] = mapped_column(Integer, default=0)
    open_issues_count: Mapped[int] = mapped_column(Integer, default=0)
    topics: Mapped[list] = mapped_column(JSON, default=list)

    is_fork: Mapped[bool] = mapped_column(Boolean, default=False)
    is_starred: Mapped[bool] = mapped_column(Boolean, default=False)
    # True if this is a repo the user starred (vs owns)
    is_owned: Mapped[bool] = mapped_column(Boolean, default=True)

    # ── Relationships ──────────────────────────────────────
    user: Mapped["User"] = relationship("User", back_populates="repositories")

    def __repr__(self) -> str:
        return f"<UserRepository {self.full_name}>"


from app.models.user import User  # noqa: E402
# codelingo-39
