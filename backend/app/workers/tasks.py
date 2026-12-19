"""
Celery background tasks.
"""

import asyncio
import logging
from datetime import datetime, timezone

from sqlalchemy import select

from app.core.database import async_session_factory
from app.core.security import decrypt_token
from app.models.user import User
from app.services.activity_service import calendar_day_counts, compute_streaks
from app.services.github_service import github_service
from app.services.recommendation_service import recommendation_service
from app.services.firebase_service import send_to_device, send_to_many
from app.workers.celery_app import celery_app

logger = logging.getLogger(__name__)


_loop: asyncio.AbstractEventLoop | None = None


def _run_async(coro):
    """
    Run an async coroutine inside a synchronous Celery task.

    One loop per worker process: the async DB engine pools connections per
    loop, and asyncio.get_event_loop() without a running loop is deprecated.
    """
    global _loop
    if _loop is None or _loop.is_closed():
        _loop = asyncio.new_event_loop()
        asyncio.set_event_loop(_loop)
    return _loop.run_until_complete(coro)


@celery_app.task(name="app.workers.tasks.sync_user_github_data", bind=True, max_retries=3)
def sync_user_github_data(self, user_id: str) -> dict:
    """Perform a full GitHub data sync for a single user."""
    logger.info("Starting background sync for user=%s", user_id)

    async def _sync() -> dict:
        async with async_session_factory() as db:
            stmt = select(User).where(User.id == user_id)
            result = await db.execute(stmt)
            user = result.scalar_one_or_none()

            if not user:
                return {"status": "error", "message": f"User {user_id} not found"}

            try:
                token = decrypt_token(user.encrypted_access_token)
                repos = await github_service.fetch_user_repos(token, user.github_username)
                languages = github_service.aggregate_languages(repos)
                contribs = await github_service.fetch_contributions(token, user.github_username)
                total_commits = contribs.get("totalCommitContributions", 0)
                total_prs = contribs.get("totalPullRequestContributions", 0)
                total_reviews = contribs.get("totalPullRequestReviewContributions", 0)
                total_issues = contribs.get("totalIssueContributions", 0)
                total_all = contribs.get("contributionCalendar", {}).get("totalContributions", 0)
                current_streak, longest_streak = compute_streaks(
                    calendar_day_counts(contribs), datetime.now(timezone.utc).date()
                )
                user.current_streak = current_streak
                user.longest_streak = max(user.longest_streak or 0, longest_streak)
                user.top_languages = languages
                user.total_contributions = total_all
                user.total_commits = total_commits
                user.total_prs = total_prs
                user.total_reviews = total_reviews
                user.total_issues = total_issues
                user.last_synced_at = datetime.now(timezone.utc)
                
                await db.commit()
                
                logger.info("Background sync complete for user=%s", user.github_username)
                return {
                    "status": "success",
                    "repos_synced": len(repos),
                    "languages": list(languages.keys())[:3]
                }
            except Exception as exc:
                logger.error("Sync failed for user=%s: %s", user.github_username, exc)
                raise self.retry(exc=exc, countdown=60)

    return _run_async(_sync())


@celery_app.task(name="app.workers.tasks.refresh_user_recommendations", bind=True)
def refresh_user_recommendations(self, user_id: str) -> dict:
    """Pre-warm the caching of recommendations for a user."""
    async def _refresh() -> dict:
        async with async_session_factory() as db:
            stmt = select(User).where(User.id == user_id)
            result = await db.execute(stmt)
            user = result.scalar_one_or_none()
            
            if not user or not user.top_languages:
                return {"status": "error", "message": "User not ready"}

            try:
                token = decrypt_token(user.encrypted_access_token)
                starred = await github_service.fetch_starred_repos(token)
                
                recs = await recommendation_service.generate_recommendations(
                    token=token,
                    username=user.github_username,
                    top_languages=user.top_languages,
                    starred_repos=starred,
                )
                
                # Automatically dispatch push notification if new quests are found!
                if user.fcm_device_token and len(recs) > 0:
                    send_to_device(
                        token=user.fcm_device_token,
                        title="Fresh issues picked for you",
                        body=f"{len(recs)} repos with open issues that match your languages.",
                        data={"click_action": "FLUTTER_NOTIFICATION_CLICK", "route": "/quests"},
                    )
                    
                return {"status": "success", "recommendations_built": len(recs)}
            except Exception as exc:
                logger.error("Recommendation refresh failed for user=%s: %s", user.github_username, exc)
                return {"status": "error", "message": str(exc)}

    return _run_async(_refresh())


@celery_app.task(name="app.workers.tasks.sync_active_users")
def sync_active_users():
    """Beat task to schedule sync for all active users."""
    async def _schedule_sync():
        async with async_session_factory() as db:
            stmt = select(User.id).where(User.is_active.is_(True))
            result = await db.execute(stmt)
            user_ids = result.scalars().all()
            
            for uid in user_ids:
                sync_user_github_data.delay(uid)
            return {"users_scheduled": len(user_ids)}
            
    return _run_async(_schedule_sync())


@celery_app.task(name="app.workers.tasks.refresh_all_recommendations")
def refresh_all_recommendations():
    """Beat task to rebuild recommendations for all active users overnight."""
    async def _schedule_refresh():
        async with async_session_factory() as db:
            stmt = select(User.id).where(User.is_active.is_(True))
            result = await db.execute(stmt)
            user_ids = result.scalars().all()
            
            for uid in user_ids:
                refresh_user_recommendations.delay(uid)
            return {"users_scheduled": len(user_ids)}
            
    return _run_async(_schedule_refresh())


@celery_app.task(name="app.workers.tasks.check_streaks_and_notify_daily")
def check_streaks_and_notify_daily():
    """Beat task running daily to check if users have committed today. If not, sends a warning."""
    async def _check_and_notify():
        today_str = datetime.now(timezone.utc).strftime("%Y-%m-%d")
        async with async_session_factory() as db:
            stmt = select(User).where(User.is_active.is_(True)).where(User.fcm_device_token.is_not(None))
            result = await db.execute(stmt)
            users = result.scalars().all()
            
            notified_count = 0
            for user in users:
                try:
                    token = decrypt_token(user.encrypted_access_token)
                    contribs = await github_service.fetch_contributions(
                        token, user.github_username, force_refresh=True
                    )
                    day_counts = calendar_day_counts(contribs)
                    committed_today = day_counts.get(today_str, 0) > 0

                    if not committed_today:
                        streak, _ = compute_streaks(day_counts, datetime.now(timezone.utc).date())
                        if streak > 0:
                            title = f"Your {streak}-day streak ends at midnight 🔥"
                            body = "One commit keeps it alive. A typo fix counts."
                        else:
                            title = "Nothing shipped yet today"
                            body = "One small commit starts a new streak."
                        send_to_device(
                            token=user.fcm_device_token,
                            title=title,
                            body=body,
                            data={"click_action": "FLUTTER_NOTIFICATION_CLICK", "route": "/home"},
                        )
                        notified_count += 1
                except Exception as exc:
                    logger.error("Failed streak check for %s: %s", user.github_username, exc)
                    
            return {"streak_warnings_sent": notified_count}
            
    return _run_async(_check_and_notify())


@celery_app.task(name="app.workers.tasks.send_weekly_encouragement")
def send_weekly_encouragement():
    """Beat task running on Friday tracking weekly issue-closing motivations."""
    async def _weekly_blast():
        async with async_session_factory() as db:
            stmt = select(User.fcm_device_token).where(User.is_active.is_(True)).where(User.fcm_device_token.is_not(None))
            result = await db.execute(stmt)
            tokens = result.scalars().all()
            
            if tokens:
                send_to_many(
                    tokens=list(tokens),
                    title="Weekend: fix one issue",
                    body="Your weekly quests reset Monday. Pick an issue from Codlingo and open a PR.",
                    data={"click_action": "FLUTTER_NOTIFICATION_CLICK", "route": "/quests"},
                )
            return {"weekly_inspirations_sent": len(tokens)}
            
    return _run_async(_weekly_blast())
