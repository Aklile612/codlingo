"""
Codelingo Backend — Application Settings.

All configuration is loaded from environment variables with sensible defaults.
Uses pydantic-settings for validation and type coercion.
"""

from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Central application configuration."""

    model_config = SettingsConfigDict(
        env_file=str(Path(__file__).resolve().parent.parent.parent / ".env"),
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    # ── Application ─────────────────────────────────────────
    app_name: str = "codlingo-backend"
    app_env: str = "development"
    debug: bool = True
    secret_key: str = "change-me-to-a-random-64-char-string"

    # ── Database ────────────────────────────────────────────
    database_url: str = "postgresql+asyncpg://codlingo:codlingo@localhost:5432/codlingo"

    # ── Redis ───────────────────────────────────────────────
    redis_url: str = "redis://localhost:6379/0"

    # ── GitHub OAuth ────────────────────────────────────────
    github_client_id: str = ""
    github_client_secret: str = ""

    # ── Encryption ──────────────────────────────────────────
    encryption_key: str = ""

    # ── Rate Limiting ───────────────────────────────────────
    github_api_rate_limit_buffer: int = 100

    # ── Recommendation Engine ───────────────────────────────
    recommendation_cache_ttl_hours: int = 6
    max_recommendations: int = 10

    @property
    def is_production(self) -> bool:
        return self.app_env == "production"

    @property
    def sync_database_url(self) -> str:
        """Return a synchronous database URL for Alembic migrations."""
        return self.database_url.replace("+asyncpg", "")


@lru_cache
def get_settings() -> Settings:
    """Singleton settings instance (cached)."""
    return Settings()
# codelingo-144
