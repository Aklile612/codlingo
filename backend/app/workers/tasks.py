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
from app.services.github_service import github_service
from app.services.recommendation_service import recommendation_service
from app.workers.celery_app import celery_app

logger = logging.getLogger(__name__)


def _run_async(coro):
    """Run an async coroutine inside a synchronous Celery task."""
    loop = asyncio.get_event_loop()
    return loop.run_until_complete(coro)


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
                
                # Fetch repos and aggregate languages
                repos = await github_service.fetch_user_repos(token, user.github_username)
                languages = github_service.aggregate_languages(repos)
                
                # Sync contributions
                contribs = await github_service.fetch_contributions(token, user.github_username)
                total_commits = contribs.get("totalCommitContributions", 0)
                total_prs = contribs.get("totalPullRequestContributions", 0)
                total_reviews = contribs.get("totalPullRequestReviewContributions", 0)
                total_issues = contribs.get("totalIssueContributions", 0)
                total_all = contribs.get("contributionCalendar", {}).get("totalContributions", 0)

                # Update user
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
                
                # They are automatically cached within `generate_recommendations`
                # if not, the cache service TTL covers them.
                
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
