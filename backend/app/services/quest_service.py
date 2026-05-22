"""
Quest Verification Service.

When a user claims they completed a quest on the mobile app, this service
verifies the claim against real GitHub data (events, PRs, issues) within the
last 24 hours.
"""

import logging
from datetime import datetime, timezone

from app.schemas.quest import QuestActivitySummary, QuestCompleteResponse
from app.services.github_service import GitHubService, github_service

logger = logging.getLogger(__name__)


class QuestService:
    def __init__(self, github: GitHubService | None = None) -> None:
        self.github = github or github_service

    async def verify_quest(
        self,
        token: str,
        username: str,
        quest_id: str,
        quest_type: str,
    ) -> QuestCompleteResponse:
        """
        Verify if a quest was actually completed today by checking GitHub events.

        Returns a QuestCompleteResponse with verification status, XP earned,
        and an activity summary.
        """
        logger.info("Verifying quest '%s' for user=%s", quest_type, username)

        # 1. Fetch recent events (bypass cache or use very short TTL for real-time verification)
        events = await self.github.fetch_recent_events(token, username, per_page=100)

        # 2. Filter for events happening today (UTC bounding roughly aligns with app logic)
        now_utc = datetime.now(timezone.utc)
        today_events = []

        for event in events:
            created_at = event.get("created_at")
            if not created_at:
                continue

            try:
                dt = datetime.fromisoformat(created_at.replace("Z", "+00:00"))
                # Allow events up to 24 hours old to account for timezone differences
                if (now_utc - dt).total_seconds() <= 86400:
                    today_events.append(event)
            except (ValueError, TypeError):
                continue

        # 3. Analyze events mapped to quest types
        commits_today = 0
        prs_today = 0
        reviews_today = 0
        issues_closed_today = 0

        for event in today_events:
            ev_type = event.get("type")
            payload = event.get("payload", {})

            if ev_type == "PushEvent":
                commits_today += len(payload.get("commits", [])) or 1
            elif ev_type == "PullRequestEvent" and payload.get("action") == "opened":
                prs_today += 1
            elif ev_type == "PullRequestReviewEvent":
                reviews_today += 1
            elif ev_type == "IssuesEvent" and payload.get("action") == "closed":
                issues_closed_today += 1

        # 4. Verify specific quest type
        verified = False
        xp_earned = 0
        message = "Could not verify quest completion."

        if quest_type == "commit" and commits_today > 0:
            verified = True
            xp_earned = 10
            message = "Awesome! We verified your commit(s) today."
        elif quest_type == "pullRequest" and prs_today > 0:
            verified = True
            xp_earned = 25
            message = "Great work opening a Pull Request!"
        elif quest_type == "codeReview" and reviews_today > 0:
            verified = True
            xp_earned = 20
            message = "Thanks for helping review code."
        elif quest_type == "issueFix" and issues_closed_today > 0:
            verified = True
            xp_earned = 15
            message = "Nice job closing an issue!"

        # 5. Build response
        summary = QuestActivitySummary(
            commits_today=commits_today,
            prs_today=prs_today,
            reviews_today=reviews_today,
            issues_closed_today=issues_closed_today,
        )

        return QuestCompleteResponse(
            quest_id=quest_id,
            verified=verified,
            xp_earned=xp_earned,
            message=message,
            activity_summary=summary,
        )


quest_service = QuestService()
