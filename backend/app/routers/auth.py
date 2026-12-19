"""
Authentication router.

    POST /auth/github/exchange   OAuth code -> token, done server-side so the
                                 client secret never ships in the app
    POST /auth/github            sign in with a token the app already holds
"""

import hashlib

import httpx
from fastapi import APIRouter, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.dependencies import DbSession
from app.core.security import encrypt_token
from app.models.user import User
from app.schemas.auth import (
    AuthResponse,
    GitHubAuthRequest,
    GitHubCodeExchangeRequest,
    UserResponse,
)
from app.services.github_service import (
    GitHubOAuthError,
    GitHubOAuthNotConfigured,
    github_service,
)

router = APIRouter(prefix="/auth", tags=["auth"])


async def _upsert_user(db: AsyncSession, access_token: str) -> User:
    """Validate a GitHub token, then create or refresh the matching user."""
    profile = await github_service.validate_token(access_token)
    if not profile:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired GitHub access token",
        )

    github_id = profile.get("id")
    github_username = profile.get("login")
    if not github_id or not github_username:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Incomplete GitHub profile data",
        )

    result = await db.execute(select(User).where(User.github_id == github_id))
    user = result.scalar_one_or_none()

    encrypted_token = encrypt_token(access_token)
    token_hash = hashlib.sha256(access_token.encode()).hexdigest()

    if not user:
        user = User(
            github_id=github_id,
            github_username=github_username,
            display_name=profile.get("name") or github_username,
            avatar_url=profile.get("avatar_url") or "",
            email=profile.get("email") or "",
            bio=profile.get("bio") or "",
            location=profile.get("location") or "",
            company=profile.get("company") or "",
            blog=profile.get("blog") or "",
            public_repos_count=profile.get("public_repos") or 0,
            followers_count=profile.get("followers") or 0,
            following_count=profile.get("following") or 0,
            encrypted_access_token=encrypted_token,
            token_hash=token_hash,
        )
        db.add(user)
    else:
        user.github_username = github_username
        user.display_name = profile.get("name") or user.display_name
        user.avatar_url = profile.get("avatar_url") or user.avatar_url
        user.email = profile.get("email") or user.email
        user.bio = profile.get("bio") or user.bio
        user.public_repos_count = profile.get("public_repos") or user.public_repos_count
        user.followers_count = profile.get("followers") or user.followers_count
        user.encrypted_access_token = encrypted_token
        user.token_hash = token_hash
        user.is_active = True

    await db.commit()
    await db.refresh(user)
    return user


@router.post("/github/exchange", response_model=AuthResponse)
async def exchange_github_code(
    request: GitHubCodeExchangeRequest, db: DbSession
) -> AuthResponse:
    """Finish the GitHub OAuth flow: swap the redirect's code for a token and sign in."""
    try:
        access_token = await github_service.exchange_code_for_token(
            request.code, request.redirect_uri
        )
    except GitHubOAuthNotConfigured as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc)) from exc
    except GitHubOAuthError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except httpx.HTTPError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Couldn't reach GitHub to finish sign-in. Try again.",
        ) from exc

    user = await _upsert_user(db, access_token)
    return AuthResponse(
        user=UserResponse.model_validate(user),
        message="Authentication successful",
        access_token=access_token,
    )


@router.post("/github", response_model=AuthResponse)
async def login_with_github(
    request: GitHubAuthRequest, db: DbSession
) -> AuthResponse:
    """
    Authenticate with a GitHub access token the app already holds.
    Validates the token, creates or updates the user, and stores it encrypted.
    """
    user = await _upsert_user(db, request.access_token)
    return AuthResponse(
        user=UserResponse.model_validate(user),
        message="Authentication successful",
    )
