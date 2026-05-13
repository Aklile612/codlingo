"""
Quests router — POST /quest/complete.
"""

from fastapi import APIRouter, Depends

from app.core.dependencies import CurrentUser, DbSession
from app.core.security import decrypt_token
from app.schemas.quest import QuestCompleteRequest, QuestCompleteResponse
from app.services.quest_service import quest_service

router = APIRouter(prefix="/quest", tags=["quests"])


@router.post("/complete", response_model=QuestCompleteResponse)
async def complete_quest(
    request: QuestCompleteRequest,
    current_user: CurrentUser,
    db: DbSession,
) -> QuestCompleteResponse:
    """
    Claim that a quest is completed and verify it.

    Checks the user's GitHub activity within the last 24 hours to confirm
    they actually met the quest requirements.
    """
    token = decrypt_token(current_user.encrypted_access_token)

    # Call external verification service
    response = await quest_service.verify_quest(
        token=token,
        username=current_user.github_username,
        quest_id=request.quest_id,
        quest_type=request.quest_type,
    )

    # If verified, award XP to the user
    if response.verified:
        current_user.xp += response.xp_earned
        
        # Level up every 100 XP
        new_level = max(1, (current_user.xp // 100) + 1)
        if new_level > current_user.level:
            current_user.level = new_level
            
        await db.commit()
        
        response.new_total_xp = current_user.xp
        response.new_level = current_user.level
    else:
        response.new_total_xp = current_user.xp
        response.new_level = current_user.level

    return response
# codelingo-25
