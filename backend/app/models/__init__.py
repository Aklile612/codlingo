"""
Models package — re-exports all models for Alembic and general use.
"""

from app.models.base import Base
from app.models.user import User
from app.models.repository import UserRepository
from app.models.contribution import UserContribution
from app.models.recommendation import Recommendation, RecommendedIssue
from app.models.quest_claim import QuestClaim

__all__ = [
    "Base",
    "User",
    "UserRepository",
    "UserContribution",
    "Recommendation",
    "RecommendedIssue",
    "QuestClaim",
]
