import asyncio
import random
from datetime import datetime, timedelta, timezone

import pytest

from app.routers.leaderboard import period_bounds
from app.schemas.recommendation import RecommendedRepoResponse
from app.services.recommendation_service import (
    LEVELS,
    IssueCandidate,
    PullStats,
    RecommendationService,
    build_profile,
    evaluate_issue,
    is_actionable_issue,
    issue_kind,
    level_for,
    normalize_label,
    pick_issues,
    referenced_issues,
    repo_rejection,
    welcome_score,
)

NOW = datetime(2026, 12, 19, 12, 0, tzinfo=timezone.utc)
LONG_BODY = "Steps to reproduce: run the export with an empty project and it raises. " * 4


def _ts(days_ago: float) -> str:
    return (NOW - timedelta(days=days_ago)).strftime("%Y-%m-%dT%H:%M:%SZ")


def _repo(full_name, stars=800, language="Python", license="MIT", pushed=3, **extra):
    repo = {
        "full_name": full_name,
        "html_url": f"https://github.com/{full_name}",
        "description": f"{full_name} does things",
        "language": language,
        "stargazers_count": stars,
        "forks_count": 40,
        "open_issues_count": 25,
        "topics": ["cli"],
        "license": {"spdx_id": license} if license else None,
        "archived": False,
        "fork": False,
        "has_issues": True,
        "pushed_at": _ts(pushed),
    }
    repo.update(extra)
    return repo


def _issue(number, repo, labels=(), body=LONG_BODY, updated=5, created=20, comments=2, **extra):
    issue = {
        "id": number,
        "number": number,
        "title": f"Export fails for issue {number}",
        "html_url": f"https://github.com/{repo}/issues/{number}",
        "labels": [{"name": label} for label in labels],
        "state": "open",
        "user": {"login": "reporter", "type": "User"},
        "created_at": _ts(created),
        "updated_at": _ts(updated),
        "comments": comments,
        "body": body,
    }
    issue.update(extra)
    return issue


def _pull(number, association="CONTRIBUTOR", merged=True, state="closed", closed=10, body="", login="dev"):
    return {
        "number": number,
        "title": f"Pull {number}",
        "body": body,
        "state": state,
        "author_association": association,
        "user": {"login": login, "type": "Bot" if login.endswith("[bot]") else "User"},
        "closed_at": None if state == "open" else _ts(closed),
        "merged_at": _ts(closed) if merged and state == "closed" else None,
    }


def _profile(merged=3, **kwargs):
    return build_profile("Octo", {"Python": 100}, merged_external_prs=merged, **kwargs)


# ── Pure helpers ────────────────────────────────────────────


def test_is_actionable_issue_filters_prs_assigned_and_locked():
    assert is_actionable_issue(_issue(1, "a/b"))
    assert not is_actionable_issue(_issue(2, "a/b", pull_request={"url": "x"}))
    assert not is_actionable_issue(_issue(3, "a/b", assignee={"login": "someone"}))
    assert not is_actionable_issue(_issue(4, "a/b", assignees=[{"login": "someone"}]))
    assert not is_actionable_issue(_issue(5, "a/b", locked=True))
    assert not is_actionable_issue(_issue(6, "a/b", state="closed"))


def test_level_follows_merged_prs_in_other_peoples_projects():
    assert level_for(None).name == "new"
    assert level_for(0).name == "new"
    assert level_for(3).name == "growing"
    assert level_for(12).name == "experienced"
    assert LEVELS["new"].max_stars < LEVELS["growing"].max_stars < LEVELS["experienced"].max_stars


def test_profile_keeps_real_languages_and_drops_ones_barely_used():
    profile = build_profile(
        "octo",
        {"Jupyter Notebook": 900, "Python": 500, "Go": 200, "Shell": 10},
        user_repos=[{"topics": ["cli", "python", "hacktoberfest"]}],
        starred_repos=[{"full_name": "Acme/Widgets", "topics": ["cli", "parser"]}],
    )
    assert profile.languages == ["Python", "Go"]  # notebooks aren't a project language; Shell is 2%
    assert profile.language_weight["Python"] == 1.0
    assert profile.topics["cli"] == 3 and "python" not in profile.topics
    assert "hacktoberfest" not in profile.topics
    assert "acme/widgets" in profile.starred


def test_repo_rejection_keeps_only_real_open_source_that_fits():
    profile = _profile(merged=0)  # new: 20..3000 stars
    assert repo_rejection(_repo("acme/widgets"), profile, NOW) is None
    cases = {
        "no open source license": _repo("a/no-license", license=None),
        "archived": _repo("a/old", archived=True),
        "fork": _repo("a/copy", fork=True),
        "mirror": _repo("a/mirror", mirror_url="git://elsewhere"),
        "issues turned off": _repo("a/quiet", has_issues=False),
        "high bar for outside changes": _repo("golang/tools", stars=900, license="BSD-3-Clause"),
        "curated list": _repo("someone/awesome-python"),
        "too big for your level": _repo("big/framework", stars=40_000),
        "too small to judge": _repo("tiny/thing", stars=4),
        "inactive": _repo("slow/thing", pushed=400),
        "your own repo": _repo("octo/mine"),
    }
    for expected, repo in cases.items():
        assert repo_rejection(repo, profile, NOW) == expected, repo["full_name"]
    proprietary = _repo("a/source-available", license="NOASSERTION")
    assert repo_rejection(proprietary, profile, NOW) == "no open source license"
    typescript = _repo("microsoft/TypeScript", stars=2_000, license="Apache-2.0")
    assert repo_rejection(typescript, profile, NOW) == "high bar for outside changes"


def test_labels_normalize_and_set_the_kind():
    assert normalize_label("Status: Needs-Triage") == "needs triage"
    assert normalize_label("🐛 Bug") == "bug"
    assert normalize_label("kind/feature") == "feature"
    assert issue_kind(["bug"], "Anything") == "bug"
    assert issue_kind(["documentation", "bug"], "Typo") == "docs"
    assert issue_kind(["enhancement"], "Anything") == "feature"
    assert issue_kind([], "Crash when the config file is empty") == "bug"
    assert issue_kind([], "Add support for TOML config") == "feature"
    assert issue_kind([], "Rename the internal module") == "task"


def test_referenced_issues_finds_every_mention_form():
    pull = {
        "number": 99,
        "title": "Handle empty export",
        "body": "Fixes #12, also acme/widgets#40 and https://github.com/acme/widgets/issues/41. Not #99.",
    }
    assert referenced_issues(pull, "acme/widgets") == {12, 40, 41}


def test_welcome_score_needs_outside_merges():
    assert welcome_score(PullStats(closed=2)) == 0.3  # too little history
    assert welcome_score(PullStats(closed=6, outside_unmerged=4)) is None
    assert welcome_score(PullStats(closed=6, outside_unmerged=1)) == 0.1
    assert welcome_score(PullStats(closed=6, outside_merged=1)) == pytest.approx(0.5)
    assert welcome_score(PullStats(closed=9, outside_merged=6)) == 1.0


def test_evaluate_issue_skips_triage_claimed_bot_and_stale_issues():
    level = LEVELS["growing"]
    assert evaluate_issue(_issue(1, "a/b", ["bug"]), level, set(), NOW) is not None
    assert evaluate_issue(_issue(2, "a/b", ["question"]), level, set(), NOW) is None
    assert evaluate_issue(_issue(3, "a/b", ["Status: Needs Triage"]), level, set(), NOW) is None
    assert evaluate_issue(_issue(4, "a/b", ["bug"]), level, {4}, NOW) is None
    bot = _issue(5, "a/b", user={"login": "renovate[bot]", "type": "Bot"})
    assert evaluate_issue(bot, level, set(), NOW) is None
    assert evaluate_issue(_issue(6, "a/b", ["bug"], updated=400), level, set(), NOW) is None
    assert evaluate_issue(_issue(7, "a/b", body="see title"), level, set(), NOW) is None
    # A short body is fine once a maintainer has labeled the issue for outside help.
    labeled = evaluate_issue(_issue(8, "a/b", ["help wanted"], body="see title"), level, set(), NOW)
    assert labeled is not None and labeled.why == 'Maintainers labeled it "help wanted".'


def test_pick_issues_mixes_kinds():
    def candidate(number, kind, score):
        return IssueCandidate({"number": number}, [], kind, "easy", 0.2, score, "")

    chosen = pick_issues(
        [candidate(1, "docs", 0.9), candidate(2, "docs", 0.8), candidate(3, "bug", 0.85), candidate(4, "feature", 0.75)]
    )
    assert [c.issue["number"] for c in chosen] == [1, 3, 4]


# ── Whole pipeline ──────────────────────────────────────────


class FakeGitHub:
    def __init__(self):
        self.searches: list[str] = []
        self.count_queries: list[str] = []
        self.repos = {
            "acme/widgets": _repo("acme/widgets", topics=["cli", "parser"]),
            "golang/go": _repo("golang/go", stars=125_000, language="Go", license="BSD-3-Clause"),
            "microsoft/typescript": _repo("microsoft/TypeScript", stars=101_000, license="Apache-2.0"),
            "nolicense/thing": _repo("nolicense/thing", license=None),
            "old/archived": _repo("old/archived", archived=True),
            "closed/shop": _repo("closed/shop", stars=900),
            "octo/mine": _repo("octo/mine"),
            "someone/awesome-python": _repo("someone/awesome-python"),
        }
        self.pulls = {
            "acme/widgets": [
                _pull(1), _pull(2, "FIRST_TIME_CONTRIBUTOR"), _pull(3, "NONE"),
                _pull(4, "MEMBER"),
                _pull(5, "NONE", login="dependabot[bot]"),
                _pull(6, "CONTRIBUTOR", state="open", body="Fixes #12"),
            ],
            "closed/shop": [_pull(n, "NONE", merged=False) for n in range(1, 5)],
            "acme/other": [_pull(1), _pull(2)],
        }
        self.issues = {
            "acme/widgets": [
                _issue(10, "acme/widgets", ["bug"]),
                _issue(11, "acme/widgets", ["enhancement", "help wanted"]),
                _issue(12, "acme/widgets", ["good first issue"]),  # an open PR already fixes it
                _issue(13, "acme/widgets", ["question"]),
                _issue(14, "acme/widgets", ["bug"], assignee={"login": "x"}),
                _issue(15, "acme/widgets", ["status: needs-triage"]),
                _issue(16, "acme/widgets", ["documentation"]),
                _issue(17, "acme/widgets", pull_request={"url": "x"}),
                _issue(18, "acme/widgets", user={"login": "renovate[bot]", "type": "Bot"}),
            ],
            "closed/shop": [_issue(1, "closed/shop", ["bug"])],
            "acme/other": [_issue(1, "acme/other", ["Type: Bug"])],
        }

    async def fetch_recent_events(self, token, username, force_refresh=False):
        return [{"type": "PushEvent", "repo": {"name": "acme/other"}, "payload": {}}]

    def extract_contribution_patterns(self, events):
        return {"repos_contributed_to": ["acme/other", "octo/mine"]}

    async def count_search_issues(self, token, query):
        self.count_queries.append(query)
        return 3

    async def search_repos(self, token, query, sort="stars", order="desc", per_page=20):
        self.searches.append(query)
        return list(self.repos.values())

    async def fetch_repo(self, token, repo_full_name):
        return _repo(repo_full_name, language="Go", stars=400)

    async def fetch_repo_pulls(self, token, repo_full_name, per_page=60):
        return self.pulls.get(repo_full_name.lower(), [])

    async def fetch_repo_issues(self, token, repo_full_name, labels="", per_page=30, sort="created", **kwargs):
        return self.issues.get(repo_full_name.lower(), [])

    async def fetch_starred_repos(self, token):
        return []

    async def fetch_user_repos(self, token, username, force_refresh=False):
        return [self.repos["octo/mine"]]


def test_recommendations_keep_real_open_source_and_varied_issues():
    github = FakeGitHub()
    service = RecommendationService(github=github, cache=None, rng=random.Random(4))
    recs, profile = asyncio.run(
        service.recommend(
            token="t",
            username="Octo",
            top_languages={"Python": 100, "Go": 60, "Jupyter Notebook": 500},
            now=NOW,
        )
    )

    assert profile.level.name == "growing"
    assert github.count_queries == ["type:pr author:Octo is:merged -user:Octo"]
    assert all("stars:20..12000" in q and "archived:false" in q for q in github.searches)
    assert any('language:"Python"' in q and "help-wanted-issues:>0" in q for q in github.searches)
    assert not any("Jupyter" in q for q in github.searches)

    repos = {rec["repo_full_name"]: rec for rec in recs}
    # golang/go and TypeScript are too big, the rest aren't real open source,
    # closed/shop closes outside PRs unmerged, octo/mine is the user's own.
    assert set(repos) == {"acme/widgets", "acme/other"}

    widgets = repos["acme/widgets"]
    assert [i["issue_number"] for i in widgets["issues"]] == [11, 10, 16]
    assert {i["kind"] for i in widgets["issues"]} == {"bug", "feature", "docs"}
    assert widgets["issues"][0]["suggested_action"] == "Build this feature"
    assert widgets["outside_merged_prs"] == 3
    assert widgets["repo_license"] == "MIT"
    assert "your main language" in widgets["match_reason"]
    assert "merged 3 pull requests from outside contributors" in widgets["match_reason"]
    assert "You've contributed here before." in repos["acme/other"]["match_reason"]

    for rec in recs:
        assert 0.0 <= rec["match_score"] <= 1.0
        RecommendedRepoResponse.model_validate(rec)


def test_new_contributors_get_smaller_projects_and_starter_search():
    github = FakeGitHub()

    async def none_merged(token, query):
        return 0

    github.count_search_issues = none_merged
    service = RecommendationService(github=github, cache=None, rng=random.Random(1))
    recs, profile = asyncio.run(
        service.recommend(token="t", username="octo", top_languages={"Python": 1}, now=NOW)
    )
    assert profile.level.name == "new"
    assert all("stars:20..3000" in q for q in github.searches)
    assert any("good-first-issues:>0" in q for q in github.searches)
    assert "acme/widgets" in {rec["repo_full_name"] for rec in recs}


def test_period_bounds():
    now = datetime(2026, 12, 19, 15, 0, tzinfo=timezone.utc)  # a Saturday
    start, end = period_bounds("weekly", now)
    assert start == datetime(2026, 12, 14, tzinfo=timezone.utc)
    assert end == datetime(2026, 12, 21, tzinfo=timezone.utc)

    start, end = period_bounds("monthly", now)
    assert start == datetime(2026, 12, 1, tzinfo=timezone.utc)
    assert end == datetime(2027, 1, 1, tzinfo=timezone.utc)


def test_leaderboard_query_compiles_for_postgres():
    from sqlalchemy.dialects import postgresql

    from app.routers.leaderboard import ranked_leaderboard_query

    start = datetime(2026, 12, 14, tzinfo=timezone.utc)
    sql = str(ranked_leaderboard_query(start, 50, "me").compile(dialect=postgresql.dialect()))
    assert "row_number() OVER (ORDER BY coalesce(sum(quest_claims.xp_awarded)" in sql
    assert "LEFT OUTER JOIN quest_claims" in sql
    assert "GROUP BY users.id" in sql
