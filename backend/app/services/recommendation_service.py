"""
Recommendation engine.

Finds open source projects where this user can realistically get a pull
request merged, and the issues in them worth picking up.

1. Profile. The user's main languages, the topics of the repos they own and
   star, and how many pull requests they've had merged in projects they don't
   own. That count sets their level, and the level sets the project size.
2. Discovery. Repo search in each main language, inside the level's star
   range, pushed in the last four months, with open "help wanted" issues.
   Starred repos and repos the user already contributed to join the pool.
3. Real open source only. An OSI license, issues turned on, not archived, not
   a fork, mirror or template, not a curated list, and not one of the projects
   whose bar for outside changes is very high (compilers, language runtimes,
   kernels) or whose review happens off GitHub.
4. Maintainers who merge outside work. Recent closed pull requests have to
   include merges from people outside the team.
5. Issues. Open, unassigned, not already claimed by an open pull request, not
   waiting on triage or a decision. Bugs, features, docs and tests all count;
   "good first issue" is one signal among several.
"""

import asyncio
import logging
import math
import random
import re
from collections import Counter
from collections.abc import Awaitable
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from typing import Any, TypeVar

from app.schemas.recommendation import RecommendationListResponse
from app.services.activity_service import parse_timestamp
from app.services.cache_service import CacheService, cache_service
from app.services.github_service import GitHubService, github_service

logger = logging.getLogger(__name__)

T = TypeVar("T")


# ── Real open source ────────────────────────────────────────

# Licenses approved by the Open Source Initiative, as GitHub reports them
# (SPDX ids). A repo without one isn't open source, whatever its README says.
OSI_LICENSES = frozenset({
    "0BSD", "AFL-3.0", "AGPL-3.0", "AGPL-3.0-only", "AGPL-3.0-or-later", "Apache-2.0",
    "Artistic-2.0", "BSD-2-Clause", "BSD-3-Clause", "BSL-1.0", "CECILL-2.1", "ECL-2.0",
    "EPL-1.0", "EPL-2.0", "EUPL-1.1", "EUPL-1.2", "GPL-2.0", "GPL-2.0-only",
    "GPL-2.0-or-later", "GPL-3.0", "GPL-3.0-only", "GPL-3.0-or-later", "ISC", "LGPL-2.1",
    "LGPL-2.1-only", "LGPL-2.1-or-later", "LGPL-3.0", "LGPL-3.0-only", "LGPL-3.0-or-later",
    "MIT", "MIT-0", "MPL-2.0", "MS-PL", "MS-RL", "NCSA", "OSL-3.0", "PostgreSQL", "UPL-1.0",
    "Unlicense", "Zlib",
})

# Projects where an outside pull request faces a very high bar: language
# compilers and runtimes, kernels, and frameworks with core teams that review
# against long design processes. The star cap already drops most of them;
# this list catches the rest, and starred repos that would sneak in.
HIGH_BAR_REPOS = frozenset({
    "angular/angular", "apple/swift", "bitcoin/bitcoin", "dart-lang/sdk", "denoland/deno",
    "django/django", "dotnet/aspnetcore", "dotnet/roslyn", "dotnet/runtime",
    "electron/electron", "elastic/elasticsearch", "ethereum/go-ethereum",
    "facebook/react", "facebook/react-native", "flutter/flutter", "freebsd/freebsd-src",
    "git/git", "godotengine/godot", "hashicorp/terraform", "home-assistant/core",
    "jetbrains/kotlin", "kubernetes/kubernetes", "microsoft/typescript", "microsoft/vscode",
    "moby/moby", "nodejs/node", "oven-sh/bun", "python/cpython", "pytorch/pytorch",
    "qemu/qemu", "rails/rails", "rust-lang/rust", "sveltejs/svelte",
    "tensorflow/tensorflow", "vercel/next.js", "vuejs/core", "ziglang/zig",
})

# Owners whose GitHub repos are mirrors, or whose review runs somewhere else
# (Gerrit, mailing lists, Phabricator), so a GitHub pull request goes nowhere.
OFF_GITHUB_REVIEW_OWNERS = frozenset({
    "apple-oss-distributions", "chromium", "gcc-mirror", "golang", "llvm", "openjdk", "torvalds",
})

# Linguist names that describe a file type, not the language a project is written in.
NON_PROJECT_LANGUAGES = frozenset({"Batchfile", "Dockerfile", "Jupyter Notebook", "Makefile"})

GENERIC_TOPICS = frozenset({
    "awesome", "awesome-list", "beginner-friendly", "first-timers-only", "github",
    "good-first-issue", "hacktoberfest", "help-wanted", "open-source", "opensource",
})

FALLBACK_LANGUAGES = ["Python", "JavaScript", "TypeScript"]

ACTIVE_WITHIN = timedelta(days=120)
MERGE_WINDOW = timedelta(days=120)
OUTSIDE_ASSOCIATIONS = frozenset({"CONTRIBUTOR", "FIRST_TIME_CONTRIBUTOR", "FIRST_TIMER", "NONE"})


# ── Levels ──────────────────────────────────────────────────


@dataclass(frozen=True)
class Level:
    """How big a project fits someone, from their record of merged outside PRs."""

    name: str
    min_stars: int
    max_stars: int
    # Star range where outside contributors tend to get quick, friendly review.
    sweet_low: int
    sweet_high: int
    # How well an easy, medium or hard issue suits this level (0–1).
    difficulty_fit: dict[str, float] = field(hash=False)


LEVELS: dict[str, Level] = {
    "new": Level("new", 20, 3_000, 80, 1_500, {"easy": 1.0, "medium": 0.6, "hard": 0.0}),
    "growing": Level("growing", 20, 12_000, 200, 5_000, {"easy": 0.7, "medium": 1.0, "hard": 0.4}),
    "experienced": Level(
        "experienced", 50, 30_000, 800, 15_000, {"easy": 0.4, "medium": 1.0, "hard": 0.9}
    ),
}


def level_for(merged_external_prs: int | None) -> Level:
    """0 merged PRs elsewhere is new, 1–9 growing, 10 or more experienced."""
    if not merged_external_prs:
        return LEVELS["new"]
    if merged_external_prs < 10:
        return LEVELS["growing"]
    return LEVELS["experienced"]


@dataclass
class ContributorProfile:
    username: str
    languages: list[str]
    language_weight: dict[str, float]
    has_languages: bool
    topics: Counter
    level: Level
    merged_external_prs: int | None
    contributed: set[str]
    starred: set[str]

    @property
    def login(self) -> str:
        return self.username.lower()


def build_profile(
    username: str,
    top_languages: dict[str, int] | None,
    user_repos: list[dict[str, Any]] | None = None,
    starred_repos: list[dict[str, Any]] | None = None,
    contributed_repos: list[str] | None = None,
    merged_external_prs: int | None = None,
) -> ContributorProfile:
    login = username.lower()

    # Up to three languages, dropping any the user barely writes (under a
    # tenth of their main language's code).
    ranked = sorted(
        (
            (lang, size or 0)
            for lang, size in (top_languages or {}).items()
            if lang and lang not in NON_PROJECT_LANGUAGES
        ),
        key=lambda item: item[1],
        reverse=True,
    )
    languages: list[str] = []
    weights: dict[str, float] = {}
    if ranked:
        top_size = max(ranked[0][1], 1)
        for lang, size in ranked:
            share = min(size / top_size, 1.0)
            if languages and (len(languages) == 3 or share < 0.1):
                break
            languages.append(lang)
            weights[lang] = 0.5 + 0.5 * share
    has_languages = bool(languages)
    if not has_languages:
        languages = list(FALLBACK_LANGUAGES)
        weights = {lang: 0.6 for lang in languages}

    language_topics = {lang.lower().replace(" ", "-") for lang in languages}
    topics: Counter = Counter()
    for repo in user_repos or []:
        if repo.get("fork"):
            continue
        for topic in repo.get("topics") or []:
            topics[topic] += 2
    for repo in starred_repos or []:
        for topic in repo.get("topics") or []:
            topics[topic] += 1
    for topic in list(topics):
        if topic in GENERIC_TOPICS or topic in language_topics:
            del topics[topic]

    return ContributorProfile(
        username=username,
        languages=languages,
        language_weight=weights,
        has_languages=has_languages,
        topics=topics,
        level=level_for(merged_external_prs),
        merged_external_prs=merged_external_prs,
        contributed={
            name.lower()
            for name in contributed_repos or []
            if name and not name.lower().startswith(login + "/")
        },
        starred={
            (repo.get("full_name") or "").lower()
            for repo in starred_repos or []
            if repo.get("full_name")
        },
    )


# ── Repo filter and fit ─────────────────────────────────────


def repo_rejection(repo: dict[str, Any], profile: ContributorProfile, now: datetime) -> str | None:
    """Why a repo can't be recommended, or None when it can."""
    full_name = (repo.get("full_name") or "").lower()
    if "/" not in full_name:
        return "no name"
    owner, name = full_name.split("/", 1)
    if owner == profile.login:
        return "your own repo"
    if repo.get("private"):
        return "private"
    if repo.get("archived") or repo.get("disabled"):
        return "archived"
    if repo.get("fork"):
        return "fork"
    if repo.get("mirror_url"):
        return "mirror"
    if repo.get("is_template"):
        return "template"
    if repo.get("has_issues") is False:
        return "issues turned off"
    if ((repo.get("license") or {}).get("spdx_id") or "") not in OSI_LICENSES:
        return "no open source license"
    if full_name in HIGH_BAR_REPOS or owner in OFF_GITHUB_REVIEW_OWNERS:
        return "high bar for outside changes"
    topics = set(repo.get("topics") or [])
    if name.startswith("awesome") or {"awesome", "awesome-list"} & topics:
        return "curated list"
    stars = int(repo.get("stargazers_count") or 0)
    if stars < profile.level.min_stars:
        return "too small to judge"
    if stars > profile.level.max_stars:
        return "too big for your level"
    pushed = parse_timestamp(repo.get("pushed_at"))
    if pushed is None or now - pushed > ACTIVE_WITHIN:
        return "inactive"
    if int(repo.get("open_issues_count") or 0) == 0:
        return "no open issues"
    return None


def star_fit(stars: int, level: Level) -> float:
    """1 inside the level's sweet spot, falling off on a log scale either side."""
    if level.sweet_low <= stars <= level.sweet_high:
        return 1.0
    if stars < level.sweet_low:
        gap = math.log10(level.sweet_low) - math.log10(max(stars, 1))
        return max(0.0, 1 - gap / 1.5)
    gap = math.log10(stars) - math.log10(level.sweet_high)
    return max(0.0, 1 - gap)


def repo_fit(repo: dict[str, Any], profile: ContributorProfile, now: datetime) -> float:
    """How well a repo suits the user, before looking at its pull requests (0–1)."""
    full_name = (repo.get("full_name") or "").lower()
    owner = full_name.split("/", 1)[0]

    if full_name in profile.contributed:
        interest = 1.0
    elif full_name in profile.starred:
        interest = 0.8
    elif any(name.startswith(owner + "/") for name in profile.contributed):
        interest = 0.4
    else:
        interest = 0.0

    language = profile.language_weight.get(repo.get("language") or "", 0.0)
    if language == 0.0 and interest > 0:
        language = 0.3  # starred or contributed to, in a language they don't write much

    shared = [t for t in repo.get("topics") or [] if t in profile.topics]
    topic = min(1.0, len(shared) / 2)

    pushed = parse_timestamp(repo.get("pushed_at"))
    days = (now - pushed).days if pushed else 999
    activity = 1.0 if days <= 7 else 0.8 if days <= 30 else 0.55 if days <= 60 else 0.3

    stars = star_fit(int(repo.get("stargazers_count") or 0), profile.level)
    return 0.35 * language + 0.15 * topic + 0.15 * stars + 0.20 * activity + 0.15 * interest


# ── Maintainer check ────────────────────────────────────────

_ISSUE_REF = re.compile(r"(?<![\w/])#(\d+)\b")


@dataclass
class PullStats:
    outside_merged: int = 0
    outside_unmerged: int = 0
    closed: int = 0
    # Issue numbers that an open pull request already mentions.
    claimed: set[int] = field(default_factory=set)


def _is_bot(user: dict[str, Any] | None) -> bool:
    user = user or {}
    return user.get("type") == "Bot" or str(user.get("login") or "").endswith("[bot]")


def referenced_issues(pull: dict[str, Any], repo_full_name: str) -> set[int]:
    text = f"{pull.get('title') or ''}\n{pull.get('body') or ''}"
    numbers = {int(n) for n in _ISSUE_REF.findall(text)}
    escaped = re.escape(repo_full_name)
    for pattern in (rf"{escaped}#(\d+)", rf"github\.com/{escaped}/issues/(\d+)"):
        numbers |= {int(n) for n in re.findall(pattern, text, flags=re.IGNORECASE)}
    numbers.discard(pull.get("number"))
    return numbers


def pull_stats(pulls: list[dict[str, Any]], repo_full_name: str, now: datetime) -> PullStats:
    stats = PullStats()
    for pull in pulls:
        if not isinstance(pull, dict):
            continue
        if pull.get("state") == "open":
            stats.claimed |= referenced_issues(pull, repo_full_name)
            continue
        closed_at = parse_timestamp(pull.get("closed_at"))
        if closed_at is None or now - closed_at > MERGE_WINDOW or _is_bot(pull.get("user")):
            continue
        stats.closed += 1
        if pull.get("author_association") in OUTSIDE_ASSOCIATIONS:
            if pull.get("merged_at"):
                stats.outside_merged += 1
            else:
                stats.outside_unmerged += 1
    return stats


def welcome_score(stats: PullStats) -> float | None:
    """How readily maintainers merge outside work (0–1), or None to drop the repo.

    A repo that closed three or more outside pull requests in the window
    without merging any of them is a dead end for a newcomer.
    """
    if stats.closed < 3:
        return 0.3  # too little history to tell
    if stats.outside_merged == 0:
        return None if stats.outside_unmerged >= 3 else 0.1
    return min(1.0, 0.35 + 0.15 * stats.outside_merged)


# ── Issues ──────────────────────────────────────────────────

_LABEL_PREFIX = re.compile(r"^(?:type|kind|status|area|state|priority|t|s|k|p)\s*[:/]\s*")

WELCOME_LABELS = (
    "good first issue", "good second issue", "help wanted", "beginner", "easy", "first timers",
    "up for grabs", "contributions welcome", "pr welcome", "prs welcome", "accepting prs",
    "pull requests welcome", "low hanging fruit", "starter",
)
CONFIRMED_LABELS = (
    "confirmed", "accepted", "approved", "triaged", "ready", "verified", "reproduced", "roadmap",
)
BLOCKED_LABELS_EXACT = frozenset({
    "blocked", "discussion", "duplicate", "invalid", "on hold", "pending", "proposal",
    "question", "rfc", "stale", "support", "triage", "upstream", "wip", "wontfix",
})
BLOCKED_LABEL_PARTS = (
    "awaiting", "do not", "in progress", "needs decision", "needs design", "needs discussion",
    "needs feedback", "needs info", "needs more info", "needs repro", "needs triage",
    "not planned", "on hold", "unconfirmed", "under consideration", "untriaged",
    "waiting for", "won't fix", "wont fix",
)

KIND_LABEL_TOKENS: list[tuple[str, frozenset[str]]] = [
    ("docs", frozenset({"doc", "docs", "documentation", "readme", "typo", "typos"})),
    ("bug", frozenset({"bug", "bugs", "defect", "crash", "regression", "broken"})),
    ("feature", frozenset({"enhancement", "enhancements", "feature", "features", "improvement"})),
    ("tests", frozenset({"test", "tests", "testing", "coverage"})),
    ("cleanup", frozenset({"refactor", "refactoring", "cleanup", "chore", "maintenance", "debt"})),
]
KIND_TITLE_PATTERNS: list[tuple[str, re.Pattern[str]]] = [
    ("docs", re.compile(r"\b(docs?|documentation|readme|typos?)\b")),
    (
        "bug",
        re.compile(
            r"^\[?bug\]?\b|\b(crash(es|ing)?|errors?|fails?|failing|broken|exception|regression"
            r"|doesn't work|does not work|incorrect|wrong)\b"
        ),
    ),
    (
        "feature",
        re.compile(r"^\[?(feat(ure)?|enhancement)\]?\b|\b(add support|support for|option to|ability to|allow)\b"),
    ),
    ("tests", re.compile(r"\b(tests?|coverage)\b")),
    ("cleanup", re.compile(r"\b(refactor\w*|clean ?up|deprecat\w*|remove unused)\b")),
]

KIND_ACTIONS = {
    "bug": "Fix this bug",
    "feature": "Build this feature",
    "docs": "Improve the docs",
    "tests": "Add the missing tests",
    "cleanup": "Clean up this code",
    "task": "Take this on",
}

MIN_ISSUE_SCORE = 0.35
ISSUES_PER_REPO = 3


def normalize_label(name: str) -> str:
    """'Status: Needs-Triage' → 'needs triage', '🐛 bug' → 'bug'."""
    text = re.sub(r"[^\w\s:/'+-]", " ", name.lower()).strip()
    text = _LABEL_PREFIX.sub("", text)
    text = re.sub(r"[-_]+", " ", text)
    return re.sub(r"\s+", " ", text).strip()


def is_blocking_label(label: str) -> bool:
    return label in BLOCKED_LABELS_EXACT or any(part in label for part in BLOCKED_LABEL_PARTS)


def issue_kind(labels: list[str], title: str) -> str:
    """bug, feature, docs, tests, cleanup or task: from labels first, then the title."""
    tokens = {token for label in labels for token in label.split()}
    for kind, words in KIND_LABEL_TOKENS:
        if tokens & words:
            return kind
    lowered = title.lower()
    for kind, pattern in KIND_TITLE_PATTERNS:
        if pattern.search(lowered):
            return kind
    return "task"


def issue_difficulty(labels: list[str], body: str, comments: int, kind: str) -> tuple[str, float]:
    score = 0.5
    if any(word in label for label in labels for word in ("good first issue", "easy", "beginner", "first timers", "starter", "low hanging fruit")):
        score -= 0.3
    if any(word in label for label in labels for word in ("hard", "complex", "advanced", "difficult", "expert")):
        score += 0.3
    score += {"docs": -0.2, "feature": 0.1, "bug": 0.05}.get(kind, 0.0)
    if comments > 10:
        score += 0.2
    elif comments > 5:
        score += 0.1
    if len(body) > 3000:
        score += 0.15
    elif len(body) > 1500:
        score += 0.05
    score = max(0.0, min(1.0, score))
    level = "easy" if score < 0.35 else "medium" if score < 0.65 else "hard"
    return level, round(score, 3)


def is_actionable_issue(issue: dict[str, Any]) -> bool:
    """
    True if a newcomer could pick this up today.

    The repo issues endpoint also returns pull requests, and an issue that is
    assigned or locked is someone else's (or nobody's) to work on.
    """
    if "pull_request" in issue:
        return False
    if (issue.get("state") or "open") != "open":
        return False
    if issue.get("locked"):
        return False
    if issue.get("assignee") or issue.get("assignees"):
        return False
    return True


def _ago(moment: datetime, now: datetime) -> str:
    days = max(0, (now - moment).days)
    if days == 0:
        return "today"
    if days == 1:
        return "yesterday"
    if days < 14:
        return f"{days} days ago"
    if days < 60:
        return f"{days // 7} weeks ago"
    return f"{days // 30} months ago"


@dataclass
class IssueCandidate:
    issue: dict[str, Any]
    labels: list[str]
    kind: str
    difficulty: str
    difficulty_score: float
    score: float
    why: str

    @property
    def action(self) -> str:
        return KIND_ACTIONS[self.kind]

    def to_response(self) -> dict[str, Any]:
        return {
            "issue_number": int(self.issue.get("number") or 0),
            "title": self.issue.get("title") or "",
            "url": self.issue.get("html_url") or "",
            "body_preview": (self.issue.get("body") or "")[:200],
            "labels": self.labels,
            "kind": self.kind,
            "why": self.why,
            "difficulty": self.difficulty,
            "difficulty_score": self.difficulty_score,
            "comment_count": int(self.issue.get("comments") or 0),
            "suggested_action": self.action,
        }


def evaluate_issue(
    issue: dict[str, Any], level: Level, claimed: set[int], now: datetime
) -> IssueCandidate | None:
    """Score an open issue for this level, or None when it isn't worth offering."""
    if not isinstance(issue, dict) or not is_actionable_issue(issue):
        return None
    if issue.get("number") in claimed or _is_bot(issue.get("user")):
        return None
    title = (issue.get("title") or "").strip()
    comments = int(issue.get("comments") or 0)
    if len(title) < 8 or comments > 30:
        return None
    updated = parse_timestamp(issue.get("updated_at"))
    created = parse_timestamp(issue.get("created_at"))
    if updated is None or now - updated > timedelta(days=365):
        return None
    if created is not None and now - created > timedelta(days=3 * 365):
        return None

    names = [
        str(label.get("name") if isinstance(label, dict) else label)
        for label in issue.get("labels") or []
    ]
    normalized = [normalize_label(name) for name in names]
    if any(is_blocking_label(label) for label in normalized):
        return None
    welcome = next(
        (names[i] for i, label in enumerate(normalized) if any(w in label for w in WELCOME_LABELS)),
        None,
    )
    confirmed = next(
        (names[i] for i, label in enumerate(normalized) if any(w in label for w in CONFIRMED_LABELS)),
        None,
    )
    body = issue.get("body") or ""
    if len(body.strip()) < 30 and not (welcome or confirmed):
        return None  # nothing to go on

    kind = issue_kind(normalized, title)
    difficulty, difficulty_score = issue_difficulty(normalized, body, comments, kind)

    score = 0.30 if welcome else 0.22 if confirmed else 0.10 if names else 0.0
    length = len(body)
    score += 0.20 if 200 <= length <= 4000 else 0.12 if length > 4000 else 0.08 if length >= 80 else 0.0
    days = (now - updated).days
    score += 0.20 if days <= 30 else 0.14 if days <= 90 else 0.06 if days <= 180 else 0.0
    score += 0.15 if 1 <= comments <= 8 else 0.08 if comments == 0 else 0.04 if comments <= 20 else 0.0
    score += 0.15 * level.difficulty_fit[difficulty]

    if welcome:
        why = f'Maintainers labeled it "{welcome}".'
    elif confirmed:
        why = f'Maintainers marked it "{confirmed}".'
    else:
        why = f"Last active {_ago(updated, now)}."

    return IssueCandidate(
        issue=issue,
        labels=names,
        kind=kind,
        difficulty=difficulty,
        difficulty_score=difficulty_score,
        score=round(min(1.0, score), 3),
        why=why,
    )


def pick_issues(candidates: list[IssueCandidate], limit: int = ISSUES_PER_REPO) -> list[IssueCandidate]:
    """The best issues, nudged toward a mix of kinds so a repo isn't three typo fixes."""
    pool = list(candidates)
    chosen: list[IssueCandidate] = []
    kinds: Counter = Counter()
    while pool and len(chosen) < limit:
        best = max(pool, key=lambda c: c.score - 0.12 * kinds[c.kind])
        pool.remove(best)
        chosen.append(best)
        kinds[best.kind] += 1
    return chosen


def build_match_reason(repo: dict[str, Any], profile: ContributorProfile, stats: PullStats) -> str:
    parts: list[str] = []
    language = repo.get("language")
    full_name = (repo.get("full_name") or "").lower()

    if language and profile.has_languages:
        if language == profile.languages[0]:
            parts.append(f"Written in {language}, your main language.")
        elif language in profile.language_weight:
            parts.append(f"Written in {language}, which you also use.")

    if full_name in profile.contributed:
        parts.append("You've contributed here before.")
    elif full_name in profile.starred:
        parts.append("You starred it.")
    else:
        shared = [t for t in repo.get("topics") or [] if t in profile.topics][:2]
        if shared:
            parts.append(f"Tagged {' and '.join(shared)}, like projects you build or star.")

    merged = stats.outside_merged
    if merged == 1:
        parts.append("The project merged a pull request from an outside contributor in the last four months.")
    elif merged > 1:
        parts.append(f"The project merged {merged} pull requests from outside contributors in the last four months.")

    return " ".join(parts) or "Active open source project with unassigned issues."


# ── Service ─────────────────────────────────────────────────


class RecommendationService:
    """Profile → discovery → filter → maintainer check → issues."""

    def __init__(
        self,
        github: GitHubService | None = None,
        cache: CacheService | None = None,
        rng: random.Random | None = None,
    ) -> None:
        self.github = github or github_service
        self.cache = cache or cache_service
        self.rng = rng or random.Random()

    async def _safe(self, what: str, call: Awaitable[T]) -> T | None:
        try:
            return await call
        except Exception as exc:
            logger.warning("Recommendations: %s failed: %s", what, exc)
            return None

    async def refresh_for_user(
        self,
        user_id: str,
        token: str,
        username: str,
        top_languages: dict[str, int],
        user_repos: list[dict[str, Any]] | None,
        max_results: int,
        now: datetime | None = None,
    ) -> RecommendationListResponse:
        """
        Build a user's recommendation list and cache it for a day under the key
        GET /recommendations reads, so the API and the nightly job share it.
        """
        now = now or datetime.now(timezone.utc)
        # Stars only add candidates, so losing them shouldn't fail the whole run.
        starred = await self._safe("starred repos", self.github.fetch_starred_repos(token))
        recommendations, profile = await self.recommend(
            token, username, top_languages, user_repos, starred or [], max_results, now
        )
        response = RecommendationListResponse(
            user_id=user_id,
            github_username=username,
            total=len(recommendations),
            generated_at=now,
            expires_at=now + timedelta(seconds=CacheService.TTL_DAY),
            contributor_level=profile.level.name,
            recommendations=recommendations,
        )
        await self.cache.set(
            CacheService.key_recommendations(user_id),
            response.model_dump(mode="json"),
            ttl=CacheService.TTL_DAY,
        )
        return response

    async def recommend(
        self,
        token: str,
        username: str,
        top_languages: dict[str, int],
        user_repos: list[dict[str, Any]] | None = None,
        starred_repos: list[dict[str, Any]] | None = None,
        max_results: int = 10,
        now: datetime | None = None,
    ) -> tuple[list[dict[str, Any]], ContributorProfile]:
        """Recommended repos with their issues, best first, and the profile behind them."""
        now = now or datetime.now(timezone.utc)

        events = await self._safe("events", self.github.fetch_recent_events(token, username))
        patterns = self.github.extract_contribution_patterns(events or [])
        merged = await self._safe(
            "merged PR count",
            self.github.count_search_issues(
                token, f"type:pr author:{username} is:merged -user:{username}"
            ),
        )
        profile = build_profile(
            username,
            top_languages,
            user_repos,
            starred_repos,
            patterns.get("repos_contributed_to", []),
            merged,
        )

        pool = await self._discover(token, profile, starred_repos or [], now)

        ranked: list[tuple[float, float, dict[str, Any]]] = []
        for repo in pool.values():
            reason = repo_rejection(repo, profile, now)
            if reason:
                logger.debug("Skipping %s: %s", repo.get("full_name"), reason)
                continue
            fit = repo_fit(repo, profile, now)
            if fit < 0.3:
                continue  # not in their languages and no sign they care about it
            # A little jitter so a refresh can surface other repos from the pool.
            ranked.append((fit * self.rng.uniform(1.0, 1.15), fit, repo))
        ranked.sort(key=lambda item: item[0], reverse=True)
        shortlist = ranked[: max_results + 4]

        gate = asyncio.Semaphore(4)

        async def inspect(fit: float, repo: dict[str, Any]) -> dict[str, Any] | None:
            async with gate:
                return await self._inspect_repo(token, repo, fit, profile, now)

        results = await asyncio.gather(*(inspect(fit, repo) for _, fit, repo in shortlist))
        recommendations = [rec for rec in results if rec]
        recommendations.sort(key=lambda rec: rec["match_score"], reverse=True)
        return recommendations[:max_results], profile

    async def _discover(
        self,
        token: str,
        profile: ContributorProfile,
        starred_repos: list[dict[str, Any]],
        now: datetime,
    ) -> dict[str, dict[str, Any]]:
        level = profile.level
        since = (now - ACTIVE_WITHIN).date().isoformat()
        base = (
            f"stars:{level.min_stars}..{level.max_stars} pushed:>={since} "
            "archived:false fork:false mirror:false is:public"
        )
        queries = [f'language:"{lang}" {base} help-wanted-issues:>0' for lang in profile.languages]
        if level.name == "new":
            queries.append(f'language:"{profile.languages[0]}" {base} good-first-issues:>0')
        top_topic = profile.topics.most_common(1)
        if top_topic:
            queries.append(f"topic:{top_topic[0][0]} {base} help-wanted-issues:>0")

        pool: dict[str, dict[str, Any]] = {}
        # One search at a time: GitHub asks clients not to run searches in parallel.
        for query in queries:
            items = await self._safe(
                "repo search", self.github.search_repos(token, query, sort="updated", per_page=30)
            )
            for repo in items or []:
                key = (repo.get("full_name") or "").lower()
                if key:
                    pool.setdefault(key, repo)

        for repo in starred_repos:
            key = (repo.get("full_name") or "").lower()
            if key:
                pool.setdefault(key, repo)

        for name in sorted(profile.contributed - set(pool))[:5]:
            repo = await self._safe(f"repo {name}", self.github.fetch_repo(token, name))
            if repo:
                pool[name] = repo
        return pool

    async def _inspect_repo(
        self,
        token: str,
        repo: dict[str, Any],
        fit: float,
        profile: ContributorProfile,
        now: datetime,
    ) -> dict[str, Any] | None:
        name = repo["full_name"]
        pulls = await self._safe(f"pulls for {name}", self.github.fetch_repo_pulls(token, name))
        stats = pull_stats(pulls or [], name, now)
        welcome = welcome_score(stats) if pulls is not None else 0.3
        if welcome is None:
            logger.debug("Skipping %s: outside pull requests get closed unmerged", name)
            return None

        issues = await self._safe(
            f"issues for {name}",
            self.github.fetch_repo_issues(token, name, labels="", per_page=50, sort="updated"),
        )
        candidates = [
            candidate
            for candidate in (
                evaluate_issue(issue, profile.level, stats.claimed, now) for issue in issues or []
            )
            if candidate and candidate.score >= MIN_ISSUE_SCORE
        ]
        if not candidates:
            return None
        chosen = pick_issues(candidates)

        repo_score = 0.8 * fit + 0.2 * welcome
        match_score = round(min(1.0, 0.75 * repo_score + 0.25 * chosen[0].score), 3)
        return {
            "repo_full_name": name,
            "repo_description": repo.get("description") or "",
            "repo_url": repo.get("html_url") or f"https://github.com/{name}",
            "repo_language": repo.get("language"),
            "repo_stars": int(repo.get("stargazers_count") or 0),
            "repo_forks": int(repo.get("forks_count") or 0),
            "repo_topics": list(repo.get("topics") or []),
            "repo_license": (repo.get("license") or {}).get("spdx_id"),
            "outside_merged_prs": stats.outside_merged,
            "match_score": match_score,
            "match_reason": build_match_reason(repo, profile, stats),
            "suggested_action": chosen[0].action,
            "issues": [candidate.to_response() for candidate in chosen],
        }

    # ── One repo in depth ───────────────────────────────────

    async def generate_deep_recommendations(
        self,
        token: str,
        repo_full_name: str,
        top_languages: dict[str, int],
    ) -> dict[str, Any]:
        """Every issue worth taking in one repo, with its feature and docs work pulled out."""
        now = datetime.now(timezone.utc)
        repo_info = await self._fetch_repo_info(token, repo_full_name)
        pulls = await self._safe(
            f"pulls for {repo_full_name}", self.github.fetch_repo_pulls(token, repo_full_name)
        )
        stats = pull_stats(pulls or [], repo_full_name, now)
        issues = await self._safe(
            f"issues for {repo_full_name}",
            self.github.fetch_repo_issues(
                token, repo_full_name, labels="", per_page=50, sort="updated"
            ),
        )

        candidates = [
            candidate
            for candidate in (
                evaluate_issue(issue, LEVELS["growing"], stats.claimed, now) for issue in issues or []
            )
            if candidate
        ]
        candidates.sort(key=lambda candidate: candidate.score, reverse=True)

        language = repo_info.get("language") or ""
        if language and language in list(top_languages)[:5]:
            match_reason = f"Matches your {language} experience"
        elif language:
            match_reason = f"{language} project with open issues"
        else:
            match_reason = "Project with open issues"

        return {
            "repo_full_name": repo_full_name,
            "repo_description": repo_info.get("description", "") or "",
            "repo_url": repo_info.get("html_url", "") or f"https://github.com/{repo_full_name}",
            "repo_language": language or None,
            "repo_stars": repo_info.get("stargazers_count", 0),
            "match_reason": match_reason,
            "issues": [candidate.to_response() for candidate in candidates[:15]],
            "pr_opportunities": [
                c.issue.get("title", "") for c in candidates if c.kind == "feature"
            ][:5],
            "doc_improvements": [c.issue.get("title", "") for c in candidates if c.kind == "docs"][:5],
        }

    async def _fetch_repo_info(self, token: str, repo_full_name: str) -> dict[str, Any]:
        """Fetch basic repo metadata."""
        try:
            return await self.github.fetch_repo(token, repo_full_name)
        except Exception as exc:
            logger.debug("Repo info fetch failed for %s: %s", repo_full_name, exc)
        return {"full_name": repo_full_name}


# Singleton
recommendation_service = RecommendationService()
