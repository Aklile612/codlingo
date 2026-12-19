"""
Activity service — measures what a user actually shipped on GitHub.

Quests are verified against this, so it reads from several GitHub sources:

- The events feed catches pushes, reviews and issue closes, but it can lag by
  minutes to hours and its payloads were trimmed in 2025.
- The search API is precise for pull requests, including PRs that link an
  issue ("Fixes #123"), which is how a contributor fixes someone else's issue,
  and those PRs once they are merged.
- The contribution calendar gives the per-day totals that streaks run on.

A source that fails is logged and treated as empty, except a 401: that means
the stored token is dead and the caller should ask the user to sign in again.
"""

import logging
from collections.abc import Awaitable
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta, timezone
from typing import Any, TypeVar

import httpx

from app.services.github_service import GitHubService, github_service

logger = logging.getLogger(__name__)

T = TypeVar("T")

# Real-world UTC offsets run from -12:00 to +14:00.
MIN_OFFSET_MINUTES = -12 * 60
MAX_OFFSET_MINUTES = 14 * 60

ACTIVITY_TYPES = ("commits", "prs", "reviews", "issues_fixed", "merged_fixes", "active_days")


def parse_timestamp(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except (ValueError, TypeError):
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed


def _search_date(moment: datetime) -> str:
    """Format a datetime the way GitHub search qualifiers expect."""
    return moment.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S+00:00")


# ── Time windows ────────────────────────────────────────────


@dataclass(frozen=True)
class QuestWindow:
    """A user's local day and week, with the boundaries expressed in UTC."""

    offset_minutes: int
    now: datetime
    day_start: datetime
    week_start: datetime

    @classmethod
    def for_offset(cls, offset_minutes: int, now: datetime | None = None) -> "QuestWindow":
        offset = max(MIN_OFFSET_MINUTES, min(MAX_OFFSET_MINUTES, int(offset_minutes)))
        tz = timezone(timedelta(minutes=offset))
        now_utc = (now or datetime.now(timezone.utc)).astimezone(timezone.utc)
        local_now = now_utc.astimezone(tz)
        local_midnight = local_now.replace(hour=0, minute=0, second=0, microsecond=0)
        local_monday = local_midnight - timedelta(days=local_now.weekday())
        return cls(
            offset_minutes=offset,
            now=now_utc,
            day_start=local_midnight.astimezone(timezone.utc),
            week_start=local_monday.astimezone(timezone.utc),
        )

    def _local_date(self, moment: datetime) -> date:
        return (moment.astimezone(timezone.utc) + timedelta(minutes=self.offset_minutes)).date()

    @property
    def local_today(self) -> date:
        return self._local_date(self.now)

    @property
    def local_week_start(self) -> date:
        return self._local_date(self.week_start)

    @property
    def day_ends_at(self) -> datetime:
        return self.day_start + timedelta(days=1)

    @property
    def week_ends_at(self) -> datetime:
        return self.week_start + timedelta(days=7)

    def start_of(self, period: str) -> datetime:
        return self.week_start if period == "weekly" else self.day_start

    def period_key(self, period: str) -> str:
        if period == "weekly":
            return f"week:{self.local_week_start.isoformat()}"
        return f"day:{self.local_today.isoformat()}"


# ── Streaks ─────────────────────────────────────────────────


def calendar_day_counts(contributions: dict[str, Any] | None) -> dict[str, int]:
    """Flatten a GraphQL contributionCalendar into {"YYYY-MM-DD": count}."""
    counts: dict[str, int] = {}
    calendar = (contributions or {}).get("contributionCalendar") or {}
    for week in calendar.get("weeks") or []:
        for day in week.get("contributionDays") or []:
            day_str = day.get("date")
            if day_str:
                counts[day_str] = int(day.get("contributionCount") or 0)
    return counts


def compute_streaks(day_counts: dict[str, int], today: date) -> tuple[int, int]:
    """
    Return (current_streak, longest_streak) in days.

    A streak that reached yesterday is still alive today: the user has until
    midnight to extend it, so it only resets once a whole day is missed.
    """
    active: set[date] = set()
    for day_str, count in day_counts.items():
        if count <= 0:
            continue
        try:
            active.add(date.fromisoformat(day_str))
        except ValueError:
            continue
    if not active:
        return 0, 0

    ordered = sorted(active)
    longest = run = 1
    for previous, current in zip(ordered, ordered[1:]):
        run = run + 1 if (current - previous).days == 1 else 1
        longest = max(longest, run)

    cursor = today if today in active else today - timedelta(days=1)
    current_streak = 0
    while cursor in active:
        current_streak += 1
        cursor -= timedelta(days=1)

    return current_streak, longest


# ── Snapshot ────────────────────────────────────────────────


@dataclass
class ActivitySnapshot:
    """Timestamped activity since the start of the user's local week."""

    window: QuestWindow
    commit_events: list[datetime] = field(default_factory=list)
    commit_search: list[datetime] = field(default_factory=list)
    prs: list[datetime] = field(default_factory=list)
    reviews: list[datetime] = field(default_factory=list)
    linked_prs: list[datetime] = field(default_factory=list)
    issues_closed: list[datetime] = field(default_factory=list)
    # Merge times of the user's PRs that fix an issue in someone else's repo.
    merged_fixes: list[datetime] = field(default_factory=list)
    day_counts: dict[str, int] = field(default_factory=dict)

    def count(self, activity: str, since: datetime) -> int:
        def within(items: list[datetime]) -> int:
            return sum(1 for moment in items if moment >= since)

        if activity == "commits":
            # Two views of the same pushes: take the larger, never the sum.
            return max(within(self.commit_events), within(self.commit_search))
        if activity == "prs":
            return within(self.prs)
        if activity == "reviews":
            return within(self.reviews)
        if activity == "issues_fixed":
            return within(self.linked_prs) + within(self.issues_closed)
        if activity == "merged_fixes":
            return within(self.merged_fixes)
        if activity == "active_days":
            first_day = self.window._local_date(since)
            last_day = self.window.local_today
            days = 0
            for day_str, count in self.day_counts.items():
                if count <= 0:
                    continue
                try:
                    day = date.fromisoformat(day_str)
                except ValueError:
                    continue
                if first_day <= day <= last_day:
                    days += 1
            return days
        raise ValueError(f"Unknown activity type: {activity}")

    @property
    def active_today(self) -> bool:
        if self.day_counts.get(self.window.local_today.isoformat(), 0) > 0:
            return True
        since = self.window.day_start
        return any(
            self.count(kind, since) > 0 for kind in ("commits", "prs", "reviews", "issues_fixed")
        )


class ActivityService:
    def __init__(self, github: GitHubService | None = None) -> None:
        self.github = github or github_service

    async def _safe(self, label: str, call: Awaitable[T]) -> T | None:
        try:
            return await call
        except httpx.HTTPStatusError as exc:
            if exc.response.status_code == 401:
                raise
            logger.warning("Activity source '%s' failed: HTTP %s", label, exc.response.status_code)
        except Exception as exc:  # noqa: BLE001 — one flaky source must not sink the board
            logger.warning("Activity source '%s' failed: %s", label, exc)
        return None

    async def snapshot(self, token: str, username: str, window: QuestWindow) -> ActivitySnapshot:
        snap = ActivitySnapshot(window=window)
        since = window.week_start
        since_q = _search_date(since)

        events = await self._safe(
            "events", self.github.fetch_recent_events(token, username, force_refresh=True)
        )
        for event in events or []:
            moment = parse_timestamp(event.get("created_at"))
            if moment is None or moment < since:
                continue
            kind = event.get("type")
            payload = event.get("payload") or {}
            if kind == "PushEvent":
                commits = len(payload.get("commits") or []) or int(payload.get("size") or 0) or 1
                snap.commit_events.extend([moment] * commits)
            elif kind == "PullRequestReviewEvent":
                snap.reviews.append(moment)
            elif kind == "IssuesEvent" and payload.get("action") == "closed":
                snap.issues_closed.append(moment)

        prs = await self._safe(
            "pr search",
            self.github.search_issues_raw(token, f"type:pr author:{username} created:>={since_q}"),
        )
        snap.prs = [m for m in (parse_timestamp(i.get("created_at")) for i in prs or []) if m]

        linked = await self._safe(
            "linked pr search",
            self.github.search_issues_raw(
                token, f"type:pr author:{username} linked:issue created:>={since_q}"
            ),
        )
        snap.linked_prs = [m for m in (parse_timestamp(i.get("created_at")) for i in linked or []) if m]

        # A fix counts once a maintainer merges it. "-user:" leaves out the
        # user's own repos, where merging your own PR would be too easy.
        merged = await self._safe(
            "merged fix search",
            self.github.search_issues_raw(
                token,
                f"type:pr author:{username} is:merged linked:issue -user:{username} "
                f"merged:>={since_q}",
            ),
        )
        for item in merged or []:
            moment = parse_timestamp((item.get("pull_request") or {}).get("merged_at"))
            if moment and moment >= since:
                snap.merged_fixes.append(moment)

        commits = await self._safe(
            "commit search",
            self.github.search_commits(token, f"author:{username} author-date:>={since_q}"),
        )
        for item in commits or []:
            moment = parse_timestamp(((item.get("commit") or {}).get("author") or {}).get("date"))
            if moment and moment >= since:
                snap.commit_search.append(moment)

        contributions = await self._safe(
            "contributions", self.github.fetch_contributions(token, username)
        )
        snap.day_counts = calendar_day_counts(contributions)

        return snap


activity_service = ActivityService()
