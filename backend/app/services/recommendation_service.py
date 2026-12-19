"""
Smart Recommendation Engine — the core intelligence of Codelingo.

Analyzes a user's GitHub profile (languages, repos, contributions, stars)
and produces personalized repository + issue recommendations.

Algorithm:
1. Extract user's top languages and tech stack
2. Analyze contribution history for patterns
3. Search GitHub for matching issues (good first issue, help wanted, etc.)
4. Score and rank results using weighted factors
5. Return top 5–10 recommendations with reasons
"""

import asyncio
import logging
import random
from datetime import datetime, timedelta, timezone
from typing import Any

from app.services.github_service import GitHubService, github_service
from app.services.cache_service import CacheService, cache_service

logger = logging.getLogger(__name__)


# ── Scoring Weights ─────────────────────────────────────────

WEIGHT_LANGUAGE_MATCH = 0.30
WEIGHT_LABEL_RELEVANCE = 0.25
WEIGHT_REPO_FRESHNESS = 0.15
WEIGHT_STAR_COUNT = 0.10
WEIGHT_CONTRIBUTION_PATTERN = 0.10
WEIGHT_ISSUE_RECENCY = 0.10

# Label priority mapping
LABEL_SCORES: dict[str, float] = {
    "good first issue": 1.0,
    "help wanted": 0.9,
    "beginner-friendly": 0.95,
    "beginner": 0.90,
    "easy": 0.85,
    "first-timers-only": 1.0,
    "up-for-grabs": 0.85,
    "low-hanging-fruit": 0.80,
    "documentation": 0.70,
    "bug": 0.75,
    "enhancement": 0.65,
    "feature": 0.60,
}

# Suggested actions based on labels / content
LABEL_ACTION_MAP: dict[str, str] = {
    "bug": "Fix this bug",
    "documentation": "Improve documentation",
    "enhancement": "Implement this enhancement",
    "feature": "Open a feature PR",
    "good first issue": "Fix this issue",
    "help wanted": "Contribute to this issue",
    "test": "Add tests",
    "testing": "Add tests",
}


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


def issue_identity(issue: dict[str, Any]) -> str:
    return str(issue.get("id") or issue.get("html_url") or issue.get("url") or "")


class RecommendationService:
    """
    Orchestrates the full recommendation pipeline:
    profile analysis → search → scoring → ranking → presentation.
    """

    def __init__(
        self,
        github: GitHubService | None = None,
        cache: CacheService | None = None,
    ) -> None:
        self.github = github or github_service
        self.cache = cache or cache_service

    # ── Main Entry Point ────────────────────────────────────

    async def generate_recommendations(
        self,
        token: str,
        username: str,
        top_languages: dict[str, int],
        user_repos: list[dict[str, Any]] | None = None,
        starred_repos: list[dict[str, Any]] | None = None,
        max_results: int = 10,
    ) -> list[dict[str, Any]]:
        """
        Generate personalized recommendations for a user.

        Returns a list of scored repo + issue recommendations.
        """
        logger.info("Generating recommendations for user=%s", username)

        # 1. Determine the user's top languages (extract up to 10 for variety pool)
        sorted_langs = sorted(top_languages.items(), key=lambda x: x[1], reverse=True)
        available_langs = [lang for lang, _ in sorted_langs[:10]]

        # Pick 3 random languages heavily favoring the overall pool but maintaining entropy
        if len(available_langs) > 3:
            top_langs = random.sample(available_langs, 3)
        else:
            top_langs = available_langs

        if not top_langs:
            top_langs = ["Python", "JavaScript", "TypeScript"]
            logger.info("No languages found for user=%s; falling back to defaults", username)

        # 2. Fetch contribution patterns
        events = await self.github.fetch_recent_events(token, username)
        patterns = self.github.extract_contribution_patterns(events)

        # 3. Search for issues across top languages
        all_candidates: list[dict[str, Any]] = []

        for lang in top_langs[:3]:  # Focus on top 3 languages
            # Search for beginner-friendly issues
            for label_set in [
                ["good first issue"],
                ["help wanted"],
                ["beginner-friendly"],
            ]:
                try:
                    issues = await self.github.search_issues(
                        token=token,
                        language=lang,
                        labels=label_set,
                        per_page=15,
                    )
                    for issue in issues:
                        all_candidates.append({
                            "issue": issue,
                            "source": "language_search",
                            "matched_language": lang,
                            "matched_labels": label_set,
                        })
                except Exception as exc:
                    logger.warning("Issue search failed for %s/%s: %s", lang, label_set, exc)

        # 4. Find issues in starred repos. GitHub ANDs comma-separated labels,
        #    so each beginner label is fetched on its own.
        if starred_repos:
            async def starred_issues(repo: dict[str, Any], label: str) -> list[dict[str, Any]]:
                repo_name = repo.get("full_name", "")
                try:
                    issues = await self.github.fetch_repo_issues(
                        token=token,
                        repo_full_name=repo_name,
                        labels=label,
                    )
                except Exception as exc:
                    logger.debug("Starred repo issues fetch failed for %s: %s", repo_name, exc)
                    return []
                return [
                    {
                        "issue": issue,
                        "source": "starred_repo",
                        "matched_language": repo.get("language"),
                        "matched_labels": [label],
                        "repo_full_name": repo_name,
                    }
                    for issue in issues
                ]

            starred_batches = await asyncio.gather(
                *(
                    starred_issues(repo, label)
                    for repo in starred_repos[:8]
                    if repo.get("full_name")
                    for label in ("good first issue", "help wanted")
                )
            )
            for batch in starred_batches:
                all_candidates.extend(batch)

        # 5. Score all candidates
        scored = []
        seen_issues: set[str] = set()
        user_repo_names = {r.get("full_name", "") for r in (user_repos or [])}
        own_prefix = f"{username.lower()}/"

        for candidate in all_candidates:
            issue = candidate["issue"]
            repo_url = issue.get("repository_url", "")
            repo_full_name = self._extract_repo_name(repo_url) or candidate.get("repo_full_name", "")

            if not repo_full_name or not is_actionable_issue(issue):
                continue

            # The same issue often matches several label searches.
            identity = issue_identity(issue)
            if not identity or identity in seen_issues:
                continue
            seen_issues.add(identity)

            # Skip the user's own repos: the point is to contribute elsewhere.
            if repo_full_name in user_repo_names or repo_full_name.lower().startswith(own_prefix):
                continue

            score = self._score_candidate(
                issue=issue,
                candidate=candidate,
                top_langs=top_langs,
                patterns=patterns,
            )

            # Apply a random jitter factor (1.0 to 1.3) to dynamically shuffle identically-scored repos
            score *= random.uniform(1.0, 1.3)

            scored.append({
                "issue": issue,
                "repo_full_name": repo_full_name,
                "score": score,
                "source": candidate["source"],
                "matched_language": candidate["matched_language"],
            })

        # 6. Rank and deduplicate — group by repo, pick best issue per repo
        scored.sort(key=lambda x: x["score"], reverse=True)

        grouped: dict[str, dict[str, Any]] = {}
        for item in scored:
            repo = item["repo_full_name"]
            if repo not in grouped:
                grouped[repo] = {
                    "repo_full_name": repo,
                    "score": item["score"],
                    "matched_language": item["matched_language"],
                    "issues": [],
                }
            if len(grouped[repo]["issues"]) < 3:  # Max 3 issues per repo
                grouped[repo]["issues"].append(item["issue"])
            # Update score to max
            grouped[repo]["score"] = max(grouped[repo]["score"], item["score"])

        # 7. Build final recommendations
        ranked_repos = sorted(grouped.values(), key=lambda x: x["score"], reverse=True)
        
        # Inject final list randomization to completely eliminate rigid ranking repetition
        top_pool = ranked_repos[:15]
        random.shuffle(top_pool)
        
        recommendations = []

        for repo_data in top_pool[:max_results]:
            repo_full_name = repo_data["repo_full_name"]

            # Fetch repo metadata if needed
            repo_info = await self._fetch_repo_info(token, repo_full_name)

            # Build match reason
            match_reason = self._build_match_reason(
                repo_data, top_langs, patterns
            )

            # Build issue list
            issue_list = []
            for issue in repo_data["issues"]:
                labels = [lbl.get("name", "") for lbl in issue.get("labels", [])]
                difficulty = self._score_difficulty(issue)
                action = self._suggest_action(labels, issue)

                issue_list.append({
                    "issue_number": issue.get("number", 0),
                    "title": issue.get("title", ""),
                    "url": issue.get("html_url", ""),
                    "body_preview": (issue.get("body") or "")[:200],
                    "labels": labels,
                    "difficulty": difficulty["level"],
                    "difficulty_score": difficulty["score"],
                    "comment_count": issue.get("comments", 0),
                    "suggested_action": action,
                })

            recommendations.append({
                "repo_full_name": repo_full_name,
                "repo_description": repo_info.get("description", "") or "",
                "repo_url": repo_info.get("html_url", f"https://github.com/{repo_full_name}"),
                "repo_language": repo_info.get("language"),
                "repo_stars": repo_info.get("stargazers_count", 0),
                "repo_forks": repo_info.get("forks_count", 0),
                "repo_topics": repo_info.get("topics", []),
                # Jitter can push a strong match past 1.0; the schema caps it there.
                "match_score": round(min(repo_data["score"], 1.0), 3),
                "match_reason": match_reason,
                "suggested_action": issue_list[0]["suggested_action"] if issue_list else "Explore this repo",
                "issues": issue_list,
            })

        logger.info(
            "Generated %d recommendations for user=%s from %d candidates",
            len(recommendations),
            username,
            len(all_candidates),
        )

        return recommendations

    # ── Deep Repo Recommendations ───────────────────────────

    async def generate_deep_recommendations(
        self,
        token: str,
        repo_full_name: str,
        top_languages: dict[str, int],
    ) -> dict[str, Any]:
        """
        Generate deep suggestions for a single repo.
        Finds all actionable issues, PR opportunities, and doc improvements.
        """
        repo_info = await self._fetch_repo_info(token, repo_full_name)
        top_langs = list(top_languages.keys())[:5]

        # Fetch issues with various label filters
        all_issues: list[dict[str, Any]] = []

        for labels in [
            "good first issue",
            "help wanted",
            "bug",
            "enhancement",
            "documentation",
        ]:
            try:
                issues = await self.github.fetch_repo_issues(
                    token=token,
                    repo_full_name=repo_full_name,
                    labels=labels,
                    per_page=15,
                )
                all_issues.extend(issues)
            except Exception:
                pass

        # Also fetch unlabeled recent issues
        try:
            issues = await self.github.fetch_repo_issues(
                token=token,
                repo_full_name=repo_full_name,
                labels="",
                per_page=10,
            )
            all_issues.extend(issues)
        except Exception:
            pass

        # Deduplicate by issue number
        seen_numbers: set[int] = set()
        unique_issues: list[dict[str, Any]] = []
        for issue in all_issues:
            if not is_actionable_issue(issue):
                continue
            num = issue.get("number", 0)
            if num not in seen_numbers:
                seen_numbers.add(num)
                unique_issues.append(issue)

        # Score and build issue responses
        issue_list = []
        for issue in unique_issues:
            labels = [lbl.get("name", "") for lbl in issue.get("labels", [])]
            difficulty = self._score_difficulty(issue)
            action = self._suggest_action(labels, issue)

            issue_list.append({
                "issue_number": issue.get("number", 0),
                "title": issue.get("title", ""),
                "url": issue.get("html_url", ""),
                "body_preview": (issue.get("body") or "")[:200],
                "labels": labels,
                "difficulty": difficulty["level"],
                "difficulty_score": difficulty["score"],
                "comment_count": issue.get("comments", 0),
                "suggested_action": action,
            })

        # Sort by difficulty (easiest first)
        issue_list.sort(key=lambda x: x["difficulty_score"])

        # Generate PR opportunities and doc improvements
        pr_opportunities = self._suggest_pr_opportunities(repo_info, unique_issues)
        doc_improvements = self._suggest_doc_improvements(repo_info, unique_issues)

        repo_lang = repo_info.get("language", "")
        match_reason = (
            f"Matches your {repo_lang} experience"
            if repo_lang and repo_lang in top_langs
            else f"Popular {repo_lang} project with open issues"
        )

        return {
            "repo_full_name": repo_full_name,
            "repo_description": repo_info.get("description", "") or "",
            "repo_url": repo_info.get("html_url", ""),
            "repo_language": repo_lang,
            "repo_stars": repo_info.get("stargazers_count", 0),
            "match_reason": match_reason,
            "issues": issue_list,
            "pr_opportunities": pr_opportunities,
            "doc_improvements": doc_improvements,
        }

    # ── Scoring Helpers ─────────────────────────────────────

    def _score_candidate(
        self,
        issue: dict[str, Any],
        candidate: dict[str, Any],
        top_langs: list[str],
        patterns: dict[str, Any],
    ) -> float:
        """Score a single issue candidate using weighted factors."""
        score = 0.0

        # 1. Language match
        matched_lang = candidate.get("matched_language", "")
        if matched_lang and matched_lang in top_langs:
            lang_rank = top_langs.index(matched_lang)
            lang_score = 1.0 - (lang_rank * 0.15)
            score += WEIGHT_LANGUAGE_MATCH * max(lang_score, 0.3)
        else:
            score += WEIGHT_LANGUAGE_MATCH * 0.1

        # 2. Label relevance
        labels = [lbl.get("name", "").lower() for lbl in issue.get("labels", [])]
        label_score = max(
            (LABEL_SCORES.get(lbl, 0.3) for lbl in labels),
            default=0.2,
        )
        score += WEIGHT_LABEL_RELEVANCE * label_score

        # 3. Repo freshness — prefer repos with recent activity
        updated_at = issue.get("updated_at", "")
        if updated_at:
            try:
                updated = datetime.fromisoformat(updated_at.replace("Z", "+00:00"))
                days_old = (datetime.now(timezone.utc) - updated).days
                freshness = max(1.0 - (days_old / 90), 0.1)
                score += WEIGHT_REPO_FRESHNESS * freshness
            except (ValueError, TypeError):
                score += WEIGHT_REPO_FRESHNESS * 0.5

        # 4. Star count — quality signal (logarithmic)
        repo_url = issue.get("repository_url", "")
        # Stars not directly available from search, use a moderate default
        score += WEIGHT_STAR_COUNT * 0.5

        # 5. Contribution pattern — boost if repo matches user's activity patterns
        repos_contributed = patterns.get("repos_contributed_to", [])
        repo_name = self._extract_repo_name(repo_url) or ""
        owner = repo_name.split("/")[0] if "/" in repo_name else ""
        pattern_score = 0.3

        for contributed_repo in repos_contributed:
            contributed_owner = contributed_repo.split("/")[0] if "/" in contributed_repo else ""
            if contributed_owner == owner:
                pattern_score = 0.8
                break
        score += WEIGHT_CONTRIBUTION_PATTERN * pattern_score

        # 6. Issue recency
        created_at = issue.get("created_at", "")
        if created_at:
            try:
                created = datetime.fromisoformat(created_at.replace("Z", "+00:00"))
                days_old = (datetime.now(timezone.utc) - created).days
                recency = max(1.0 - (days_old / 60), 0.1)
                score += WEIGHT_ISSUE_RECENCY * recency
            except (ValueError, TypeError):
                score += WEIGHT_ISSUE_RECENCY * 0.5

        return round(score, 4)

    def _score_difficulty(self, issue: dict[str, Any]) -> dict[str, Any]:
        """
        Score the difficulty of an issue based on heuristics.

        Factors:
        - Label analysis (good first issue → easy)
        - Comment count (more comments → potentially harder)
        - Body length (longer body → more complex)
        """
        labels = [lbl.get("name", "").lower() for lbl in issue.get("labels", [])]
        body = issue.get("body") or ""
        comments = issue.get("comments", 0)

        difficulty_score = 0.0

        # Label signals
        easy_labels = {"good first issue", "easy", "beginner", "beginner-friendly", "first-timers-only"}
        hard_labels = {"complex", "hard", "advanced", "performance", "security"}

        if easy_labels & set(labels):
            difficulty_score -= 0.3
        if hard_labels & set(labels):
            difficulty_score += 0.3
        if "documentation" in labels:
            difficulty_score -= 0.2
        if "bug" in labels:
            difficulty_score += 0.1

        # Comment count → complexity proxy
        if comments > 10:
            difficulty_score += 0.2
        elif comments > 5:
            difficulty_score += 0.1

        # Body length → complexity proxy
        if len(body) > 2000:
            difficulty_score += 0.2
        elif len(body) > 1000:
            difficulty_score += 0.1

        # Normalize to 0–1
        difficulty_score = max(0.0, min(1.0, difficulty_score + 0.5))

        # Map to level
        if difficulty_score < 0.35:
            level = "easy"
        elif difficulty_score < 0.65:
            level = "medium"
        else:
            level = "hard"

        return {"level": level, "score": round(difficulty_score, 3)}

    # ── Action Suggestions ──────────────────────────────────

    def _suggest_action(self, labels: list[str], issue: dict[str, Any]) -> str:
        """Suggest a specific action based on labels and issue content."""
        labels_lower = [lbl.lower() for lbl in labels]

        for label, action in LABEL_ACTION_MAP.items():
            if label in labels_lower:
                return action

        body = (issue.get("body") or "").lower()
        title = (issue.get("title") or "").lower()

        if "doc" in title or "documentation" in body:
            return "Improve documentation"
        if "test" in title or "add test" in body:
            return "Add tests"
        if "refactor" in title:
            return "Refactor code"

        return "Fix this issue"

    def _suggest_pr_opportunities(
        self, repo_info: dict, issues: list[dict]
    ) -> list[str]:
        """Suggest PR opportunities beyond specific issues."""
        opportunities = []

        if not repo_info.get("has_wiki"):
            opportunities.append("Add a wiki or improve project documentation")

        # Check for common improvement areas based on topics
        topics = repo_info.get("topics", [])
        if not any(t in topics for t in ["ci", "ci-cd", "github-actions"]):
            opportunities.append("Set up CI/CD with GitHub Actions")

        # General opportunities
        if repo_info.get("open_issues_count", 0) > 20:
            opportunities.append("Help triage open issues")

        has_bug_issues = any(
            "bug" in [lbl.get("name", "").lower() for lbl in issue.get("labels", [])]
            for issue in issues
        )
        if has_bug_issues:
            opportunities.append("Fix open bugs and improve stability")

        return opportunities[:5]

    def _suggest_doc_improvements(
        self, repo_info: dict, issues: list[dict]
    ) -> list[str]:
        """Suggest documentation improvements."""
        suggestions = []

        doc_issues = [
            issue for issue in issues
            if any(
                "doc" in lbl.get("name", "").lower()
                for lbl in issue.get("labels", [])
            )
        ]

        for issue in doc_issues[:3]:
            suggestions.append(f"Fix: {issue.get('title', 'Documentation issue')}")

        if not doc_issues:
            suggestions.append("Review and improve README.md")
            suggestions.append("Add or improve API documentation")

        return suggestions[:5]

    # ── Match Reason Builder ────────────────────────────────

    def _build_match_reason(
        self,
        repo_data: dict[str, Any],
        top_langs: list[str],
        patterns: dict[str, Any],
    ) -> str:
        """Build a human-readable explanation of why this repo was recommended."""
        reasons = []
        lang = repo_data.get("matched_language", "")

        if lang and lang in top_langs:
            rank = top_langs.index(lang) + 1
            if rank == 1:
                reasons.append(f"Matches your primary language ({lang})")
            else:
                reasons.append(f"Uses {lang}, one of your top languages")

        # Check if they contributed to repos by the same owner
        repo_name = repo_data.get("repo_full_name", "")
        owner = repo_name.split("/")[0] if "/" in repo_name else ""
        contributed_repos = patterns.get("repos_contributed_to", [])
        for cr in contributed_repos:
            if cr.startswith(owner + "/"):
                reasons.append(f"You've contributed to other {owner} projects")
                break

        if not reasons:
            if lang:
                reasons.append(f"Active {lang} project with beginner-friendly issues")
            else:
                reasons.append("Has beginner-friendly issues matching your profile")

        return "; ".join(reasons)

    # ── Utility Helpers ─────────────────────────────────────

    def _extract_repo_name(self, repo_url: str) -> str:
        """Extract 'owner/repo' from a GitHub API URL."""
        # https://api.github.com/repos/owner/repo → owner/repo
        if "/repos/" in repo_url:
            return repo_url.split("/repos/")[-1]
        return ""

    async def _fetch_repo_info(
        self, token: str, repo_full_name: str
    ) -> dict[str, Any]:
        """Fetch basic repo metadata."""
        try:
            return await self.github.fetch_repo(token, repo_full_name)
        except Exception as exc:
            logger.debug("Repo info fetch failed for %s: %s", repo_full_name, exc)
        return {"full_name": repo_full_name}


# Singleton
recommendation_service = RecommendationService()
