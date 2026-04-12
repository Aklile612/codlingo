"""
Authentication router — POST /auth/github.
"""

import hashlib
from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select

from app.core.dependencies import DbSession
from app.core.security import encrypt_token
from app.models.user import User
from app.schemas.auth import AuthResponse, GitHubAuthRequest, UserResponse
from app.services.github_service import github_service

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/github", response_model=AuthResponse)
async def login_with_github(
    request: GitHubAuthRequest, db: DbSession
) -> AuthResponse:
    """
    Authenticate a user using a GitHub access token.
    Validates the token, creates or updates the user profile,
    and stores the token securely encrypted.
    """
    # 1. Validate token with GitHub
    profile = await github_service.validate_token(request.access_token)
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

    # 2. Check if user exists
    stmt = select(User).where(User.github_id == github_id)
    result = await db.execute(stmt)
    user = result.scalar_one_or_none()

    # 3. Create or update user
    encrypted_token = encrypt_token(request.access_token)
    token_hash = hashlib.sha256(request.access_token.encode()).hexdigest()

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
        # Update mutable fields
        user.github_username = github_username
        user.display_name = profile.get("name") or user.display_name
        user.avatar_url = profile.get("avatar_url") or user.avatar_url
        user.email = profile.get("email") or user.email
        user.bio = profile.get("bio") or user.bio
        user.public_repos_count = profile.get("public_repos") or user.public_repos_count
        user.followers_count = profile.get("followers") or user.followers_count
        user.encrypted_access_token = encrypted_token
        user.token_hash = token_hash

    await db.commit()
    await db.refresh(user)

    return AuthResponse(
        user=UserResponse.model_validate(user),
        message="Authentication successful",
    )
# codelingo-12
# codelingo-31
