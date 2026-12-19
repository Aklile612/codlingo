"""
Redis caching layer — wraps all GitHub API reads with TTL-based caching.

Every expensive GitHub API call goes through this layer to respect rate limits
and provide sub-second response times for repeated requests.
"""

import json
import logging
from typing import Any

import redis.asyncio as redis

from app.core.config import get_settings

logger = logging.getLogger(__name__)

settings = get_settings()


class CacheService:
    """Async Redis cache with JSON serialization."""

    
    TTL_SHORT = 600     # 10 min — search results, issue lists
    TTL_MEDIUM = 3600     # 1 hour — user profile, repos
    TTL_LONG = 21600      # 6 hours — recommendations
    TTL_DAY = 86400       # 24 hours — contribution history

    def __init__(self) -> None:
        self._redis: redis.Redis | None = None

    async def connect(self) -> None:
        """Initialize the Redis connection pool."""
        if self._redis is None:
            self._redis = redis.from_url(
                settings.redis_url,
                encoding="utf-8",
                decode_responses=True,
            )
            logger.info("Redis cache connected at %s", settings.redis_url)

    async def disconnect(self) -> None:
        """Close the Redis connection pool."""
        if self._redis:
            await self._redis.close()
            self._redis = None
            logger.info("Redis cache disconnected")

    @property
    def redis(self) -> redis.Redis:
        if self._redis is None:
            raise RuntimeError("CacheService not connected — call connect() first")
        return self._redis


    async def get(self, key: str) -> Any | None:
        """Get a cached value, deserialized from JSON."""
        try:
            raw = await self.redis.get(key)
            if raw is not None:
                logger.debug("CACHE HIT: %s", key)
                return json.loads(raw)
            logger.debug("CACHE MISS: %s", key)
            return None
        except Exception as exc:
            logger.warning("Cache GET error for key=%s: %s", key, exc)
            return None

    async def set(self, key: str, value: Any, ttl: int = TTL_MEDIUM) -> None:
        """Cache a value as JSON with TTL."""
        try:
            await self.redis.set(key, json.dumps(value, default=str), ex=ttl)
            logger.debug("CACHE SET: %s (ttl=%ds)", key, ttl)
        except Exception as exc:
            logger.warning("Cache SET error for key=%s: %s", key, exc)

    async def delete(self, key: str) -> None:
        """Delete a cached key."""
        try:
            await self.redis.delete(key)
        except Exception as exc:
            logger.warning("Cache DELETE error for key=%s: %s", key, exc)

    async def delete_pattern(self, pattern: str) -> None:
        """Delete all keys matching a glob pattern."""
        try:
            keys = []
            async for key in self.redis.scan_iter(match=pattern):
                keys.append(key)
            if keys:
                await self.redis.delete(*keys)
                logger.debug("CACHE DELETE pattern=%s (%d keys)", pattern, len(keys))
        except Exception as exc:
            logger.warning("Cache DELETE pattern error: %s", exc)

    # ── Key Builders ────────────────────────────────────────

    @staticmethod
    def key_user_profile(username: str) -> str:
        return f"gh:profile:{username}"

    @staticmethod
    def key_user_repos(username: str) -> str:
        return f"gh:repos:{username}"

    @staticmethod
    def key_user_starred(username: str) -> str:
        return f"gh:starred:{username}"

    @staticmethod
    def key_user_contributions(username: str) -> str:
        return f"gh:contributions:{username}"

    @staticmethod
    def key_user_events(username: str) -> str:
        return f"gh:events:{username}"

    @staticmethod
    def key_search_issues(language: str, labels: str) -> str:
        return f"gh:search:issues:{language}:{labels}"

    @staticmethod
    def key_search_repos(query: str) -> str:
        return f"gh:search:repos:{query}"

    @staticmethod
    def key_repo_issues(repo_full_name: str, labels: str = "") -> str:
        return f"gh:repo:issues:{repo_full_name}:{labels}"

    @staticmethod
    def key_repo(repo_full_name: str) -> str:
        return f"gh:repo:{repo_full_name}"

    @staticmethod
    def key_repo_pulls(repo_full_name: str) -> str:
        return f"gh:repo:pulls:{repo_full_name}"

    @staticmethod
    def key_search_count(query: str) -> str:
        return f"gh:search:count:{query}"

    @staticmethod
    def key_recommendations(user_id: str) -> str:
        return f"codlingo:recommendations:{user_id}"


# Singleton instance
cache_service = CacheService()
