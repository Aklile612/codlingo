"""
Sync router — POST /sync/profile.
"""

from datetime import datetime, timezone

from fastapi import APIRouter, Depends

from app.core.dependencies import CurrentUser, DbSession
from app.core.security import decrypt_token
from app.schemas.sync import SyncProfileResponse
from app.services.github_service import github_service
from app.workers.tasks import sync_user_github_data

router = APIRouter(prefix="/sync", tags=["sync"])


@router.post("/profile", response_model=SyncProfileResponse)
async def sync_profile(
    current_user: CurrentUser,
    db: DbSession,
    background: bool = True,
) -> SyncProfileResponse:
    """
    Sync the user's GitHub data (repos, contributions, languages).

    By default, this offloads the heavy work to a Celery background task
    and returns immediately to avoid blocking the mobile app.
    """
    token = decrypt_token(current_user.encrypted_access_token)

    if background:
        # Fire and forget Celery task
        sync_user_github_data.delay(current_user.id)
        
        return SyncProfileResponse(
            user_id=current_user.id,
            github_username=current_user.github_username,
            top_languages=current_user.top_languages,
            synced_at=current_user.last_synced_at or datetime.now(timezone.utc),
            message="Profile sync scheduled in background",
        )

    # Manual synchronous execution (for testing)
    repos = await github_service.fetch_user_repos(token, current_user.github_username)
    languages = github_service.aggregate_languages(repos)

    current_user.top_languages = languages
    current_user.last_synced_at = datetime.now(timezone.utc)
    
    await db.commit()

    return SyncProfileResponse(
        user_id=current_user.id,
        github_username=current_user.github_username,
        repos_synced=len(repos),
        top_languages=languages,
        synced_at=current_user.last_synced_at,
        message="Profile sync complete",
    )


# ── Device Token Registration ──────────────────────────────

from pydantic import BaseModel  # noqa: E402


class DeviceTokenRequest(BaseModel):
    fcm_token: str


class DeviceTokenResponse(BaseModel):
    status: str
    message: str


@router.post("/device-token", response_model=DeviceTokenResponse)
async def register_device_token(
    payload: DeviceTokenRequest,
    current_user: CurrentUser,
    db: DbSession,
) -> DeviceTokenResponse:
    """
    Store the user's FCM device token so the backend can send push
    notifications (streak reminders, new quests, etc.).
    """
    current_user.fcm_device_token = payload.fcm_token
    await db.commit()

    return DeviceTokenResponse(
        status="ok",
        message="Device token registered",
    )


@router.delete("/device-token", response_model=DeviceTokenResponse)
async def unregister_device_token(
    current_user: CurrentUser,
    db: DbSession,
) -> DeviceTokenResponse:
    """Forget the device token, which turns off push notifications for this user."""
    current_user.fcm_device_token = None
    await db.commit()

    return DeviceTokenResponse(
        status="ok",
        message="Push notifications turned off",
    )
