import asyncio
from datetime import datetime, timezone

from app.routers.leaderboard import period_bounds
from app.schemas.recommendation import RecommendedRepoResponse
from app.services.recommendation_service import (
    RecommendationService,
    is_actionable_issue,
)


def _issue(number, repo, labels=("good first issue",), **extra):
    now = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    issue = {
        "id": number,
        "number": number,
        "title": f"Issue {number}",
        "html_url": f"https://github.com/{repo}/issues/{number}",
        "repository_url": f"https://api.github.com/repos/{repo}",
        "labels": [{"name": label} for label in labels],
        "state": "open",
        "created_at": now,
        "updated_at": now,
        "comments": 0,
        "body": "",
    }
    issue.update(extra)
    return issue


def test_is_actionable_issue_filters_prs_assigned_and_locked():
    assert is_actionable_issue(_issue(1, "a/b"))
    assert not is_actionable_issue(_issue(2, "a/b", pull_request={"url": "x"}))
    assert not is_actionable_issue(_issue(3, "a/b", assignee={"login": "someone"}))
    assert not is_actionable_issue(_issue(4, "a/b", assignees=[{"login": "someone"}]))
    assert not is_actionable_issue(_issue(5, "a/b", locked=True))
    assert not is_actionable_issue(_issue(6, "a/b", state="closed"))


class FakeGitHub:
    def __init__(self):
        shared = _issue(10, "acme/widgets")
        self.by_label = {
            # The same issue carries both labels, so both searches return it.
            "good first issue": [shared, _issue(11, "acme/widgets"), _issue(12, "octo/own-repo")],
            "help wanted": [shared, _issue(13, "acme/widgets", assignee={"login": "x"})],
            "beginner-friendly": [],
        }

    async def fetch_recent_events(self, token, username, force_refresh=False):
        return [{"type": "PushEvent", "repo": {"name": "acme/other"}, "payload": {}}]

    def extract_contribution_patterns(self, events):
        return {"repos_contributed_to": ["acme/other"]}

    async def search_issues(self, token, language, labels=None, per_page=30, **kwargs):
        return self.by_label[labels[0]]

    async def fetch_repo_issues(self, token, repo_full_name, labels="", **kwargs):
        return []

    async def fetch_repo(self, token, repo_full_name):
        return {
            "full_name": repo_full_name,
            "html_url": f"https://github.com/{repo_full_name}",
            "stargazers_count": 10,
        }


def test_recommendations_dedupe_filter_and_validate():
    service = RecommendationService(github=FakeGitHub(), cache=None)
    recs = asyncio.run(
        service.generate_recommendations(
            token="t",
            username="Octo",
            top_languages={"Python": 100},
        )
    )

    repos = {rec["repo_full_name"]: rec for rec in recs}
    assert "octo/own-repo" not in repos  # the user's own repo, matched case-insensitively
    numbers = [issue["issue_number"] for issue in repos["acme/widgets"]["issues"]]
    assert sorted(numbers) == [10, 11]  # 10 appears once; assigned 13 is dropped

    for rec in recs:
        assert 0.0 <= rec["match_score"] <= 1.0
        RecommendedRepoResponse.model_validate(rec)  # would raise if the score broke le=1.0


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
