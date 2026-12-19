"""
Quest catalog — the single source of truth for what each quest asks and pays.

The app renders whatever the board endpoint returns, so changing XP or targets
here changes them everywhere without an app release.
"""

from dataclasses import dataclass

XP_PER_LEVEL = 100


@dataclass(frozen=True)
class QuestDefinition:
    key: str
    period: str  # "daily" | "weekly"
    activity: str  # see activity_service.ACTIVITY_TYPES
    kind: str  # the app's QuestType: commit, pullRequest, codeReview, issueFix, mergedFix, activeDays
    title: str
    description: str
    xp: int
    target: int
    difficulty: str  # "easy" | "medium" | "hard"


QUESTS: tuple[QuestDefinition, ...] = (
    QuestDefinition(
        key="daily_commit",
        period="daily",
        activity="commits",
        kind="commit",
        title="Push a commit",
        description="Any commit to any repo. Small is fine.",
        xp=10,
        target=1,
        difficulty="easy",
    ),
    QuestDefinition(
        key="daily_review",
        period="daily",
        activity="reviews",
        kind="codeReview",
        title="Review a pull request",
        description="Leave a review on someone else's PR.",
        xp=20,
        target=1,
        difficulty="medium",
    ),
    QuestDefinition(
        key="daily_pr",
        period="daily",
        activity="prs",
        kind="pullRequest",
        title="Open a pull request",
        description="Open a PR in any repo, yours or someone else's.",
        xp=30,
        target=1,
        difficulty="medium",
    ),
    QuestDefinition(
        key="daily_issue",
        period="daily",
        activity="issues_fixed",
        kind="issueFix",
        title="Fix an issue",
        description='Open a PR whose description says "Fixes #123", or close an issue.',
        xp=40,
        target=1,
        difficulty="hard",
    ),
    QuestDefinition(
        key="weekly_active_days",
        period="weekly",
        activity="active_days",
        kind="activeDays",
        title="Ship on 5 days",
        description="Contribute on five different days this week.",
        xp=100,
        target=5,
        difficulty="medium",
    ),
    QuestDefinition(
        key="weekly_prs",
        period="weekly",
        activity="prs",
        kind="pullRequest",
        title="Open 3 pull requests",
        description="Three PRs before the week resets on Monday.",
        xp=120,
        target=3,
        difficulty="hard",
    ),
    QuestDefinition(
        key="weekly_issues",
        period="weekly",
        activity="issues_fixed",
        kind="issueFix",
        title="Fix 2 issues",
        description="Two issue fixes before the week resets on Monday.",
        xp=150,
        target=2,
        difficulty="hard",
    ),
    QuestDefinition(
        key="weekly_merged_fix",
        period="weekly",
        activity="merged_fixes",
        kind="mergedFix",
        title="Get a fix merged",
        description="Your fix for an issue in someone else's project gets merged.",
        xp=200,
        target=1,
        difficulty="hard",
    ),
)

QUESTS_BY_KEY: dict[str, QuestDefinition] = {quest.key: quest for quest in QUESTS}

# Older app builds sent the activity type instead of a quest key.
LEGACY_TYPE_TO_KEY: dict[str, str] = {
    "commit": "daily_commit",
    "pullRequest": "daily_pr",
    "codeReview": "daily_review",
    "issueFix": "daily_issue",
}


def resolve_quest(quest_id: str, quest_type: str | None = None) -> QuestDefinition | None:
    if quest_id in QUESTS_BY_KEY:
        return QUESTS_BY_KEY[quest_id]
    if quest_type and quest_type in LEGACY_TYPE_TO_KEY:
        return QUESTS_BY_KEY[LEGACY_TYPE_TO_KEY[quest_type]]
    return None


def level_for_xp(xp: int) -> int:
    return max(1, xp // XP_PER_LEVEL + 1)
