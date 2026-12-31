"""
Codelingo Backend — Application Settings.

All configuration is loaded from environment variables with sensible defaults.
Uses pydantic-settings for validation and type coercion.
"""

from functools import lru_cache
from pathlib import Path

from cryptography.fernet import Fernet
from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

# The values .env.example ships with. Development falls back to a key derived
# from SECRET_KEY when ENCRYPTION_KEY is left at its placeholder.
DEFAULT_SECRET_KEY = "change-me-to-a-random-64-char-string"
PLACEHOLDER_ENCRYPTION_KEY = "generate-a-fernet-key-and-paste-here"
MIN_SECRET_KEY_LENGTH = 32


def encryption_key_is_set(key: str) -> bool:
    return bool(key) and key != PLACEHOLDER_ENCRYPTION_KEY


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
    secret_key: str = DEFAULT_SECRET_KEY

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

    @model_validator(mode="after")
    def _check_secrets(self) -> "Settings":
        """
        Stop at startup instead of running with keys anyone can work out.

        Without ENCRYPTION_KEY, users' GitHub tokens are encrypted with a key
        derived from SECRET_KEY, whose default is in the repo. DEBUG logs every
        SQL statement with its parameters and serves the API docs publicly.
        """
        problems = []
        if encryption_key_is_set(self.encryption_key):
            try:
                Fernet(self.encryption_key.encode())
            except ValueError:
                problems.append(
                    "ENCRYPTION_KEY is not a valid Fernet key (generate one with the "
                    "command in .env.example)"
                )
        if self.is_production:
            if not encryption_key_is_set(self.encryption_key):
                problems.append("set ENCRYPTION_KEY to a Fernet key (users' GitHub tokens are encrypted with it)")
            if self.secret_key == DEFAULT_SECRET_KEY or len(self.secret_key) < MIN_SECRET_KEY_LENGTH:
                problems.append(
                    f"set SECRET_KEY to a random string of at least {MIN_SECRET_KEY_LENGTH} characters"
                )
            if self.debug:
                problems.append("set DEBUG=false (debug mode logs SQL parameters and serves /docs)")
        if problems:
            raise ValueError(f"Invalid settings (APP_ENV={self.app_env}): " + "; ".join(problems))
        return self

    @property
    def sync_database_url(self) -> str:
        """Return a synchronous database URL for Alembic migrations."""
        return self.database_url.replace("+asyncpg", "")


@lru_cache
def get_settings() -> Settings:
    """Singleton settings instance (cached)."""
    return Settings()
