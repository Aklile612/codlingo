"""
GitHub Service — async wrapper around GitHub REST + GraphQL APIs.

Handles all GitHub API interactions with:
- Rate limiting awareness (respects X-RateLimit-Remaining)
- Redis caching for all read operations
- Structured logging
- Proper error handling
"""

import logging
from typing import Any

import httpx

from app.services.cache_service import CacheService, cache_service

logger = logging.getLogger(__name__)

GITHUB_API_BASE = "https://api.github.com"
GITHUB_GRAPHQL_URL = "https://api.github.com/graphql"


class GitHubService:
    """Async GitHub API client with caching and rate limit management."""

    def __init__(self, cache: CacheService | None = None) -> None:
        self.cache = cache or cache_service
        self._rate_limit_remaining: int = 5000
        self._rate_limit_reset: int = 0

    def _headers(self, token: str) -> dict[str, str]:
        return {
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github.v3+json",
            "X-GitHub-Api-Version": "2022-11-28",
        }

    def _update_rate_limit(self, headers: httpx.Headers) -> None:
        """Track rate limit from response headers."""
        remaining = headers.get("x-ratelimit-remaining")
        reset = headers.get("x-ratelimit-reset")
        if remaining is not None:
            self._rate_limit_remaining = int(remaining)
        if reset is not None:
            self._rate_limit_reset = int(reset)
        if self._rate_limit_remaining < 100:
            logger.warning(
                "GitHub API rate limit low: %d remaining (resets at %d)",
                self._rate_limit_remaining,
                self._rate_limit_reset,
            )

    # ── User Profile ────────────────────────────────────────

    async def fetch_user_profile(self, token: str) -> dict[str, Any]:
        """Fetch the authenticated user's profile."""
        cache_key = None

        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{GITHUB_API_BASE}/user",
                headers=self._headers(token),
            )
            resp.raise_for_status()
            self._update_rate_limit(resp.headers)
            data = resp.json()

        # Cache using username
        username = data.get("login", "")
        if username:
            cache_key = self.cache.key_user_profile(username)
            await self.cache.set(cache_key, data, ttl=CacheService.TTL_MEDIUM)

        return data

    async def validate_token(self, token: str) -> dict[str, Any] | None:
        """Validate a token by fetching the user profile. Returns None if invalid."""
        try:
            return await self.fetch_user_profile(token)
        except httpx.HTTPStatusError as exc:
            if exc.response.status_code == 401:
                return None
            raise

    # ── User Repos ──────────────────────────────────────────

    async def fetch_user_repos(
        self, token: str, username: str, per_page: int = 100
    ) -> list[dict[str, Any]]:
        """Fetch all public repos for a user (paginated)."""
        cache_key = self.cache.key_user_repos(username)
        cached = await self.cache.get(cache_key)
        if cached:
            return cached

        all_repos: list[dict[str, Any]] = []
        page = 1

        async with httpx.AsyncClient() as client:
            while True:
                resp = await client.get(
                    f"{GITHUB_API_BASE}/users/{username}/repos",
                    headers=self._headers(token),
                    params={
                        "per_page": per_page,
                        "page": page,
                        "sort": "updated",
                        "type": "owner",
                    },
                )
                resp.raise_for_status()
                self._update_rate_limit(resp.headers)
                repos = resp.json()

                if not repos:
                    break

                all_repos.extend(repos)
                page += 1

                if len(repos) < per_page:
                    break

        await self.cache.set(cache_key, all_repos, ttl=CacheService.TTL_MEDIUM)
        return all_repos

    # ── Starred Repos ───────────────────────────────────────

    async def fetch_starred_repos(
        self, token: str, per_page: int = 100, max_pages: int = 3
    ) -> list[dict[str, Any]]:
        """Fetch repos starred by the authenticated user."""
        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{GITHUB_API_BASE}/user",
                headers=self._headers(token),
            )
            resp.raise_for_status()
            username = resp.json().get("login", "")

        cache_key = self.cache.key_user_starred(username)
        cached = await self.cache.get(cache_key)
        if cached:
            return cached

        all_starred: list[dict[str, Any]] = []
        page = 1

        async with httpx.AsyncClient() as client:
            while page <= max_pages:
                resp = await client.get(
                    f"{GITHUB_API_BASE}/user/starred",
                    headers=self._headers(token),
                    params={"per_page": per_page, "page": page},
                )
                resp.raise_for_status()
                self._update_rate_limit(resp.headers)
                repos = resp.json()

                if not repos:
                    break

                all_starred.extend(repos)
                page += 1

                if len(repos) < per_page:
                    break

        await self.cache.set(cache_key, all_starred, ttl=CacheService.TTL_MEDIUM)
        return all_starred

    # ── Contributions (GraphQL) ─────────────────────────────

    async def fetch_contributions(self, token: str, username: str) -> dict[str, Any]:
        """Fetch contribution stats via GitHub GraphQL API."""
        cache_key = self.cache.key_user_contributions(username)
        cached = await self.cache.get(cache_key)
        if cached:
            return cached

        query = """
        query($username: String!) {
          user(login: $username) {
            contributionsCollection {
              totalCommitContributions
              totalPullRequestContributions
              totalPullRequestReviewContributions
              totalIssueContributions
              contributionCalendar {
                totalContributions
                weeks {
                  contributionDays {
                    contributionCount
                    date
                  }
                }
              }
            }
          }
        }
        """

        async with httpx.AsyncClient() as client:
            resp = await client.post(
                GITHUB_GRAPHQL_URL,
                headers={
                    "Authorization": f"Bearer {token}",
                    "Content-Type": "application/json",
                },
                json={"query": query, "variables": {"username": username}},
            )
            resp.raise_for_status()
            self._update_rate_limit(resp.headers)
            data = resp.json()

        contributions = data.get("data", {}).get("user", {}).get("contributionsCollection", {})
        await self.cache.set(cache_key, contributions, ttl=CacheService.TTL_DAY)
        return contributions

    # ── Recent Events ───────────────────────────────────────

    async def fetch_recent_events(
        self, token: str, username: str, per_page: int = 100
    ) -> list[dict[str, Any]]:
        """Fetch recent public events for a user."""
        cache_key = self.cache.key_user_events(username)
        cached = await self.cache.get(cache_key)
        if cached:
            return cached

        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{GITHUB_API_BASE}/users/{username}/events",
                headers=self._headers(token),
                params={"per_page": per_page},
            )
            resp.raise_for_status()
            self._update_rate_limit(resp.headers)
            events = resp.json()

        await self.cache.set(cache_key, events, ttl=CacheService.TTL_SHORT)
        return events

    # ── Issue Search ────────────────────────────────────────

    async def search_issues(
        self,
        token: str,
        language: str,
        labels: list[str] | None = None,
        sort: str = "created",
        order: str = "desc",
        per_page: int = 30,
    ) -> list[dict[str, Any]]:
        """
        Search for open issues matching a language and label set.

        Uses the GitHub Search API:
        https://docs.github.com/en/rest/search#search-issues-and-pull-requests
        """
        label_str = ",".join(labels) if labels else "good first issue"
        cache_key = self.cache.key_search_issues(language, label_str)
        cached = await self.cache.get(cache_key)
        if cached:
            return cached

        # Build the query string
        label_qualifiers = " ".join(f'label:"{lbl}"' for lbl in (labels or ["good first issue"]))
        q = f"language:{language} state:open {label_qualifiers} is:issue"

        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{GITHUB_API_BASE}/search/issues",
                headers=self._headers(token),
                params={
                    "q": q,
                    "sort": sort,
                    "order": order,
                    "per_page": per_page,
                },
            )
            resp.raise_for_status()
            self._update_rate_limit(resp.headers)
            data = resp.json()

        items = data.get("items", [])
        await self.cache.set(cache_key, items, ttl=CacheService.TTL_SHORT)
        return items

    async def search_repos(
        self,
        token: str,
        query: str,
        sort: str = "stars",
        order: str = "desc",
        per_page: int = 20,
    ) -> list[dict[str, Any]]:
        """Search for repositories matching a query."""
        cache_key = self.cache.key_search_repos(query)
        cached = await self.cache.get(cache_key)
        if cached:
            return cached

        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{GITHUB_API_BASE}/search/repositories",
                headers=self._headers(token),
                params={
                    "q": query,
                    "sort": sort,
                    "order": order,
                    "per_page": per_page,
                },
            )
            resp.raise_for_status()
            self._update_rate_limit(resp.headers)
            data = resp.json()

        items = data.get("items", [])
        await self.cache.set(cache_key, items, ttl=CacheService.TTL_SHORT)
        return items

    # ── Repo Issues ─────────────────────────────────────────

    async def fetch_repo_issues(
        self,
        token: str,
        repo_full_name: str,
        labels: str = "good first issue,help wanted",
        state: str = "open",
        per_page: int = 30,
    ) -> list[dict[str, Any]]:
        """Fetch open issues for a specific repo, filtered by labels."""
        cache_key = self.cache.key_repo_issues(repo_full_name)
        cached = await self.cache.get(cache_key)
        if cached:
            return cached

        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{GITHUB_API_BASE}/repos/{repo_full_name}/issues",
                headers=self._headers(token),
                params={
                    "labels": labels,
                    "state": state,
                    "per_page": per_page,
                    "sort": "created",
                    "direction": "desc",
                },
            )
            resp.raise_for_status()
            self._update_rate_limit(resp.headers)
            issues = resp.json()

        await self.cache.set(cache_key, issues, ttl=CacheService.TTL_SHORT)
        return issues

    # ── Repo Languages ──────────────────────────────────────

    async def fetch_repo_languages(
        self, token: str, repo_full_name: str
    ) -> dict[str, int]:
        """Fetch language breakdown (bytes) for a specific repo."""
        async with httpx.AsyncClient() as client:
            resp = await client.get(
                f"{GITHUB_API_BASE}/repos/{repo_full_name}/languages",
                headers=self._headers(token),
            )
            resp.raise_for_status()
            self._update_rate_limit(resp.headers)
            return resp.json()

    # ── Utility: Aggregate Top Languages ────────────────────

    def aggregate_languages(self, repos: list[dict[str, Any]]) -> dict[str, int]:
        """
        Aggregate language usage across all user repos.

        Returns a dict like {"Python": 150000, "TypeScript": 80000, ...}
        sorted descending by byte count.
        """
        totals: dict[str, int] = {}
        for repo in repos:
            lang = repo.get("language")
            if lang:
                totals[lang] = totals.get(lang, 0) + repo.get("size", 0) * 1024
        # Sort descending
        return dict(sorted(totals.items(), key=lambda x: x[1], reverse=True))

    # ── Utility: Extract PR Patterns ────────────────────────

    def extract_contribution_patterns(
        self, events: list[dict[str, Any]]
    ) -> dict[str, Any]:
        """
        Analyze recent events to extract contribution patterns.

        Returns:
        {
            "repos_contributed_to": ["owner/repo1", ...],
            "primary_actions": ["commit", "pull_request"],
            "commits_count": 42,
            "prs_count": 5,
            "reviews_count": 3,
            "issues_count": 2,
        }
        """
        repos: set[str] = set()
        counts = {"commits": 0, "prs": 0, "reviews": 0, "issues": 0}

        for event in events:
            repo_name = event.get("repo", {}).get("name", "")
            event_type = event.get("type", "")

            if repo_name:
                repos.add(repo_name)

            if event_type == "PushEvent":
                commits = event.get("payload", {}).get("commits", [])
                counts["commits"] += len(commits) if commits else 1
            elif event_type == "PullRequestEvent":
                counts["prs"] += 1
            elif event_type == "PullRequestReviewEvent":
                counts["reviews"] += 1
            elif event_type == "IssuesEvent":
                counts["issues"] += 1

        # Determine primary actions
        primary = sorted(counts.items(), key=lambda x: x[1], reverse=True)
        primary_actions = [k for k, v in primary if v > 0]

        return {
            "repos_contributed_to": list(repos),
            "primary_actions": primary_actions,
            "commits_count": counts["commits"],
            "prs_count": counts["prs"],
            "reviews_count": counts["reviews"],
            "issues_count": counts["issues"],
        }


# Singleton
github_service = GitHubService()
