"""
QuestClaim model — one row per quest a user has been paid XP for.

The unique constraint on (user_id, quest_key, period_key) is what stops the
same daily or weekly quest from paying out twice, even if two claim requests
race each other.
"""

from sqlalchemy import ForeignKey, Index, Integer, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base, TimestampMixin, generate_uuid


class QuestClaim(Base, TimestampMixin):
    __tablename__ = "quest_claims"
    __table_args__ = (
        UniqueConstraint("user_id", "quest_key", "period_key", name="uq_quest_claims_period"),
        Index("ix_quest_claims_user_created", "user_id", "created_at"),
    )

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=generate_uuid)
    user_id: Mapped[str] = mapped_column(
        String(36), ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )

    quest_key: Mapped[str] = mapped_column(String(64), nullable=False)
    # e.g. "daily_pr", "weekly_issues" — see app/services/quest_catalog.py

    period_key: Mapped[str] = mapped_column(String(32), nullable=False)
    # "day:2026-12-19" or "week:2026-12-14", in the user's local calendar

    xp_awarded: Mapped[int] = mapped_column(Integer, nullable=False, default=0)

    def __repr__(self) -> str:
        return f"<QuestClaim {self.quest_key} {self.period_key} +{self.xp_awarded}xp>"
