"""
Quest service — builds the quest board and pays out XP for finished quests.

Progress is always measured on the server from real GitHub activity; the app
never tells us how much it did. Each quest pays once per local day or week,
enforced by the quest_claims unique constraint.
"""

import logging
from datetime import datetime

from sqlalchemy import func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.quest_claim import QuestClaim
from app.models.user import User
from app.schemas.quest import (
    QuestActivitySummary,
    QuestBoardResponse,
    QuestClaimResponse,
    QuestClaimResult,
    QuestProgressResponse,
)
from app.services.activity_service import (
    ActivityService,
    ActivitySnapshot,
    QuestWindow,
    activity_service,
    compute_streaks,
)
from app.services.quest_catalog import QUESTS, QUESTS_BY_KEY, QuestDefinition, level_for_xp

logger = logging.getLogger(__name__)


def summarize_today(snapshot: ActivitySnapshot) -> QuestActivitySummary:
    since = snapshot.window.day_start
    return QuestActivitySummary(
        commits_today=snapshot.count("commits", since),
        prs_today=snapshot.count("prs", since),
        reviews_today=snapshot.count("reviews", since),
        issues_closed_today=sum(1 for moment in snapshot.issues_closed if moment >= since),
        issues_fixed_today=snapshot.count("issues_fixed", since),
    )


def quest_progress(quest: QuestDefinition, snapshot: ActivitySnapshot) -> int:
    return snapshot.count(quest.activity, snapshot.window.start_of(quest.period))


class QuestService:
    def __init__(self, activity: ActivityService | None = None) -> None:
        self.activity = activity or activity_service

    # ── Queries ─────────────────────────────────────────────

    async def _claimed(self, db: AsyncSession, user_id: str, window: QuestWindow) -> set[tuple[str, str]]:
        period_keys = {window.period_key("daily"), window.period_key("weekly")}
        result = await db.execute(
            select(QuestClaim.quest_key, QuestClaim.period_key).where(
                QuestClaim.user_id == user_id,
                QuestClaim.period_key.in_(period_keys),
            )
        )
        return {(row.quest_key, row.period_key) for row in result}

    async def xp_since(self, db: AsyncSession, user_id: str, since: datetime) -> int:
        result = await db.execute(
            select(func.coalesce(func.sum(QuestClaim.xp_awarded), 0)).where(
                QuestClaim.user_id == user_id,
                QuestClaim.created_at >= since,
            )
        )
        return int(result.scalar_one() or 0)

    def _apply_streaks(self, user: User, snapshot: ActivitySnapshot) -> None:
        if not snapshot.day_counts:
            return  # calendar unavailable: keep the last known values
        current, longest = compute_streaks(snapshot.day_counts, snapshot.window.local_today)
        user.current_streak = current
        user.longest_streak = max(user.longest_streak or 0, longest)

    # ── Board ───────────────────────────────────────────────

    async def build_board(
        self, db: AsyncSession, user: User, token: str, window: QuestWindow
    ) -> QuestBoardResponse:
        snapshot = await self.activity.snapshot(token, user.github_username, window)
        claimed = await self._claimed(db, user.id, window)
        self._apply_streaks(user, snapshot)

        quests = []
        for quest in QUESTS:
            progress = quest_progress(quest, snapshot)
            quests.append(
                QuestProgressResponse(
                    key=quest.key,
                    period=quest.period,
                    type=quest.kind,
                    title=quest.title,
                    description=quest.description,
                    xp=quest.xp,
                    target=quest.target,
                    progress=min(progress, quest.target),
                    completed=progress >= quest.target,
                    claimed=(quest.key, window.period_key(quest.period)) in claimed,
                    difficulty=quest.difficulty,
                )
            )

        return QuestBoardResponse(
            date=window.local_today.isoformat(),
            week_start=window.local_week_start.isoformat(),
            day_ends_at=window.day_ends_at,
            week_ends_at=window.week_ends_at,
            current_streak=user.current_streak or 0,
            longest_streak=user.longest_streak or 0,
            active_today=snapshot.active_today,
            total_xp=user.xp or 0,
            level=level_for_xp(user.xp or 0),
            weekly_xp=await self.xp_since(db, user.id, window.week_start),
            quests=quests,
            activity=summarize_today(snapshot),
        )

    # ── Claims ──────────────────────────────────────────────

    async def claim(
        self,
        db: AsyncSession,
        user: User,
        token: str,
        window: QuestWindow,
        quest_keys: list[str] | None = None,
        snapshot: ActivitySnapshot | None = None,
    ) -> QuestClaimResponse:
        if snapshot is None:
            snapshot = await self.activity.snapshot(token, user.github_username, window)
        claimed = await self._claimed(db, user.id, window)
        self._apply_streaks(user, snapshot)
        level_before = level_for_xp(user.xp or 0)

        results: list[QuestClaimResult] = []
        keys = quest_keys if quest_keys is not None else [quest.key for quest in QUESTS]
        earned = 0

        for key in keys:
            quest = QUESTS_BY_KEY.get(key)
            if quest is None:
                results.append(QuestClaimResult(key=key, status="unknown"))
                continue

            period_key = window.period_key(quest.period)
            if (quest.key, period_key) in claimed:
                results.append(QuestClaimResult(key=key, title=quest.title, status="already_claimed"))
                continue

            if quest_progress(quest, snapshot) < quest.target:
                results.append(QuestClaimResult(key=key, title=quest.title, status="not_done"))
                continue

            try:
                async with db.begin_nested():
                    db.add(
                        QuestClaim(
                            user_id=user.id,
                            quest_key=quest.key,
                            period_key=period_key,
                            xp_awarded=quest.xp,
                        )
                    )
            except IntegrityError:
                # Another request claimed it a moment ago.
                results.append(QuestClaimResult(key=key, title=quest.title, status="already_claimed"))
                continue

            claimed.add((quest.key, period_key))
            earned += quest.xp
            results.append(
                QuestClaimResult(key=key, title=quest.title, status="claimed", xp_earned=quest.xp)
            )

        await db.flush()
        if earned:
            # Increment in SQL so concurrent claims can't overwrite each other.
            await db.execute(update(User).where(User.id == user.id).values(xp=User.xp + earned))
            await db.refresh(user)

        level_after = level_for_xp(user.xp or 0)
        if user.level != level_after:
            user.level = level_after

        if earned:
            logger.info("User %s claimed %d XP", user.github_username, earned)

        return QuestClaimResponse(
            results=results,
            xp_earned=earned,
            total_xp=user.xp or 0,
            level=level_after,
            leveled_up=level_after > level_before,
            weekly_xp=await self.xp_since(db, user.id, window.week_start),
        )


quest_service = QuestService()
