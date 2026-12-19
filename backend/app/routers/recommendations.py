"""
Recommendations router — GET /recommendations.
"""

from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status

from app.core.config import get_settings
from app.core.dependencies import CurrentUser, DbSession
from app.core.security import decrypt_token
from app.schemas.recommendation import DeepRepoRecommendationResponse, RecommendationListResponse
from app.services.cache_service import CacheService, cache_service
from app.services.github_service import github_service
from app.services.recommendation_service import recommendation_service

router = APIRouter(prefix="/recommendations", tags=["recommendations"])


@router.get("", response_model=RecommendationListResponse)
async def get_recommendations(
    current_user: CurrentUser,
    db: DbSession,
    force_refresh: bool = False,
) -> RecommendationListResponse:
    """
    Get personalized open-source recommendations (repos and issues).
    Generates them on the fly if needed.
    """
    token = decrypt_token(current_user.encrypted_access_token)
    username = current_user.github_username

    # Check Redis cache first (24-hour TTL)
    cache_key = cache_service.key_recommendations(current_user.id)
    if not force_refresh:
        cached = await cache_service.get(cache_key)
        if cached:
            return RecommendationListResponse.model_validate(cached)

    # The user's own repos give their topics, and their languages if we
    # don't have them yet.
    try:
        repos = await github_service.fetch_user_repos(token, username)
    except Exception:
        repos = None
    if not current_user.top_languages:
        if repos is None:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Could not reach GitHub API to fetch user profile",
            )
        current_user.top_languages = github_service.aggregate_languages(repos)
        await db.commit()

    # Stars only add candidates, so losing them shouldn't fail the whole request.
    try:
        starred = await github_service.fetch_starred_repos(token)
    except Exception:
        starred = []
    recs, profile = await recommendation_service.recommend(
        token=token,
        username=username,
        top_languages=current_user.top_languages,
        user_repos=repos or [],
        starred_repos=starred,
        max_results=get_settings().max_recommendations,
    )

    now = datetime.now(timezone.utc)
    response = RecommendationListResponse(
        user_id=current_user.id,
        github_username=username,
        total=len(recs),
        generated_at=now,
        expires_at=now + timedelta(hours=24),
        contributor_level=profile.level.name,
        recommendations=recs,
    )

    # Cache for 24 hours
    await cache_service.set(cache_key, response.model_dump(mode="json"), ttl=CacheService.TTL_DAY)

    return response


@router.get("/{owner}/{repo}", response_model=DeepRepoRecommendationResponse)
async def get_deep_repo_recommendation(
    owner: str,
    repo: str,
    current_user: CurrentUser,
    db: DbSession,
) -> DeepRepoRecommendationResponse:
    """
    Get deep, detailed suggestions for a specific repository.
    Includes PR opportunities and documentation improvements.
    """
    token = decrypt_token(current_user.encrypted_access_token)
    repo_full_name = f"{owner}/{repo}"

    try:
        response = await recommendation_service.generate_deep_recommendations(
            token=token,
            repo_full_name=repo_full_name,
            top_languages=current_user.top_languages,
        )
        return DeepRepoRecommendationResponse.model_validate(response)
    except Exception as exc:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to analyze repository: {exc}",
        )
