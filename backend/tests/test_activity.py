import asyncio
from datetime import date, datetime, timezone

from app.services.activity_service import (
    ActivityService,
    QuestWindow,
    calendar_day_counts,
    compute_streaks,
)
from app.services.quest_catalog import QUESTS, level_for_xp, resolve_quest
from app.services.quest_service import quest_progress


# ── Windows ─────────────────────────────────────────────────


def test_window_uses_local_calendar_for_positive_offset():
    # 22:30 UTC on Friday 18 Dec is already Saturday 01:30 in UTC+3.
    now = datetime(2026, 12, 18, 22, 30, tzinfo=timezone.utc)
    window = QuestWindow.for_offset(180, now=now)

    assert window.local_today == date(2026, 12, 19)
    assert window.day_start == datetime(2026, 12, 18, 21, 0, tzinfo=timezone.utc)
    assert window.local_week_start == date(2026, 12, 14)  # Monday
    assert window.week_start == datetime(2026, 12, 13, 21, 0, tzinfo=timezone.utc)
    assert window.period_key("daily") == "day:2026-12-19"
    assert window.period_key("weekly") == "week:2026-12-14"


def test_window_negative_offset_and_clamping():
    now = datetime(2026, 12, 19, 3, 0, tzinfo=timezone.utc)
    window = QuestWindow.for_offset(-300, now=now)  # UTC-5: still the 18th
    assert window.local_today == date(2026, 12, 18)

    clamped = QuestWindow.for_offset(99_999, now=now)
    assert clamped.offset_minutes == 14 * 60


# ── Streaks ─────────────────────────────────────────────────


def test_streak_survives_until_end_of_today():
    counts = {"2026-12-16": 2, "2026-12-17": 1, "2026-12-18": 4, "2026-12-19": 0}
    assert compute_streaks(counts, date(2026, 12, 19)) == (3, 3)


def test_streak_counts_today_and_resets_after_a_gap():
    counts = {
        "2026-12-01": 1,
        "2026-12-02": 1,
        "2026-12-03": 1,
        "2026-12-04": 1,
        "2026-12-18": 1,
        "2026-12-19": 1,
    }
    assert compute_streaks(counts, date(2026, 12, 19)) == (2, 4)
    assert compute_streaks(counts, date(2026, 12, 21)) == (0, 4)


def test_streaks_ignore_bad_dates_and_empty_calendar():
    assert compute_streaks({}, date(2026, 12, 19)) == (0, 0)
    assert compute_streaks({"not-a-date": 3}, date(2026, 12, 19)) == (0, 0)


def test_calendar_day_counts_flattens_graphql_shape():
    contributions = {
        "contributionCalendar": {
            "weeks": [
                {"contributionDays": [{"date": "2026-12-18", "contributionCount": 2}]},
                {"contributionDays": [{"date": "2026-12-19", "contributionCount": 0}]},
            ]
        }
    }
    assert calendar_day_counts(contributions) == {"2026-12-18": 2, "2026-12-19": 0}
    assert calendar_day_counts(None) == {}


# ── Snapshot ────────────────────────────────────────────────


class FakeGitHub:
    def __init__(self):
        self.queries = []

    async def fetch_recent_events(self, token, username, force_refresh=False):
        return [
            # Today (local UTC+3 day starts 2026-12-18T21:00Z)
            {"type": "PushEvent", "created_at": "2026-12-19T08:00:00Z", "payload": {"commits": [{}, {}]}},
            {"type": "PushEvent", "created_at": "2026-12-19T09:00:00Z", "payload": {}},
            {"type": "PullRequestReviewEvent", "created_at": "2026-12-19T10:00:00Z", "payload": {}},
            # Earlier this week
            {"type": "IssuesEvent", "created_at": "2026-12-15T10:00:00Z", "payload": {"action": "closed"}},
            {"type": "IssuesEvent", "created_at": "2026-12-15T11:00:00Z", "payload": {"action": "opened"}},
            # Last week: ignored
            {"type": "PushEvent", "created_at": "2026-12-10T10:00:00Z", "payload": {}},
        ]

    async def search_issues_raw(self, token, query, per_page=100):
        self.queries.append(query)
        if "is:merged" in query:
            return [
                {"pull_request": {"merged_at": "2026-12-17T15:00:00Z"}},
                {"pull_request": {"merged_at": "2026-12-11T15:00:00Z"}},  # last week
                {"pull_request": {}},
            ]
        if "linked:issue" in query:
            return [{"created_at": "2026-12-19T11:00:00Z"}]
        return [{"created_at": "2026-12-19T11:00:00Z"}, {"created_at": "2026-12-16T09:00:00Z"}]

    async def search_commits(self, token, query, per_page=100):
        raise RuntimeError("commit search down")  # one source failing must not break the board

    async def fetch_contributions(self, token, username, force_refresh=False):
        return {
            "contributionCalendar": {
                "weeks": [
                    {
                        "contributionDays": [
                            {"date": "2026-12-15", "contributionCount": 3},
                            {"date": "2026-12-16", "contributionCount": 1},
                            {"date": "2026-12-17", "contributionCount": 0},
                            {"date": "2026-12-18", "contributionCount": 2},
                            {"date": "2026-12-19", "contributionCount": 5},
                        ]
                    }
                ]
            }
        }


def test_snapshot_counts_each_quest_from_the_right_window():
    github = FakeGitHub()
    window = QuestWindow.for_offset(180, now=datetime(2026, 12, 19, 12, 0, tzinfo=timezone.utc))
    snapshot = asyncio.run(ActivityService(github).snapshot("token", "octo", window))

    progress = {quest.key: quest_progress(quest, snapshot) for quest in QUESTS}
    assert progress["daily_commit"] == 3  # 2 commits + 1 push without a commit list
    assert progress["daily_review"] == 1
    assert progress["daily_pr"] == 1
    assert progress["daily_issue"] == 1  # the linked PR
    assert progress["weekly_prs"] == 2
    assert progress["weekly_issues"] == 2  # linked PR + issue closed on the 15th
    assert progress["weekly_active_days"] == 4  # 15, 16, 18, 19
    assert progress["weekly_merged_fix"] == 1  # merged on the 17th; last week's doesn't count
    assert snapshot.active_today

    assert all("octo" in query for query in github.queries)
    merged_query = next(query for query in github.queries if "is:merged" in query)
    assert "-user:octo" in merged_query  # merging a PR into your own repo doesn't count


# ── Catalog ─────────────────────────────────────────────────


def test_catalog_keys_are_unique_and_legacy_types_resolve():
    keys = [quest.key for quest in QUESTS]
    assert len(keys) == len(set(keys))
    assert resolve_quest("daily_pr").key == "daily_pr"
    assert resolve_quest("quest_pr_2026-12-19", "pullRequest").key == "daily_pr"
    assert resolve_quest("nope") is None


def test_level_for_xp():
    assert level_for_xp(0) == 1
    assert level_for_xp(99) == 1
    assert level_for_xp(100) == 2
    assert level_for_xp(1250) == 13
