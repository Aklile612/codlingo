"""
Codelingo Backend — Application Settings.

All configuration is loaded from environment variables with sensible defaults.
Uses pydantic-settings for validation and type coercion.
"""

from functools import lru_cache
from pathlib import Path
from urllib.parse import parse_qsl, urlencode

from cryptography.fernet import Fernet
from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import make_url
from sqlalchemy.exc import ArgumentError

# The values .env.example ships with. Development falls back to a key derived
# from SECRET_KEY when ENCRYPTION_KEY is left at its placeholder.
DEFAULT_SECRET_KEY = "change-me-to-a-random-64-char-string"
PLACEHOLDER_ENCRYPTION_KEY = "generate-a-fernet-key-and-paste-here"
MIN_SECRET_KEY_LENGTH = 32
DEFAULT_DATABASE_URL = "postgresql+asyncpg://codlingo:codlingo@localhost:5432/codlingo"


class InvalidSettings(RuntimeError):
    """
    The settings can't be used. Deliberately not a ValueError: pydantic wraps
    those in a ValidationError whose message includes every setting's value,
    secrets included, and that message ends up in deploy logs.
    """


def encryption_key_is_set(key: str) -> bool:
    return bool(key) and key != PLACEHOLDER_ENCRYPTION_KEY


def async_database_url(url: str) -> str:
    """
    Rewrite a PostgreSQL address for the asyncpg driver.

    Hosts such as EthioDeploy hand out postgres://... or postgresql://...,
    which SQLAlchemy would open with a sync driver that isn't installed.
    asyncpg also takes ssl=..., not libpq's sslmode=....
    """
    url = url.strip()
    scheme, sep, rest = url.partition("://")
    if not sep:
        return url
    if scheme in ("postgres", "postgresql"):
        scheme = "postgresql+asyncpg"
    if scheme == "postgresql+asyncpg" and "?" in rest:
        location, _, query = rest.partition("?")
        params = parse_qsl(query, keep_blank_values=True)
        has_ssl = any(key == "ssl" for key, _ in params)
        params = [
            ("ssl", value) if key == "sslmode" else (key, value)
            for key, value in params
            if not (key == "sslmode" and has_ssl)
        ]
        rest = f"{location}?{urlencode(params)}"
    return f"{scheme}://{rest}"


def database_url_has_host(url: str) -> bool:
    try:
        return bool(make_url(url).host)
    except ArgumentError:
        return False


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
    database_url: str = DEFAULT_DATABASE_URL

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

    @field_validator("database_url")
    @classmethod
    def _use_asyncpg(cls, url: str) -> str:
        return async_database_url(url)

    @model_validator(mode="after")
    def _check_secrets(self) -> "Settings":
        """
        Stop at startup instead of running with keys anyone can work out.

        Without ENCRYPTION_KEY, users' GitHub tokens are encrypted with a key
        derived from SECRET_KEY, whose default is in the repo. DEBUG logs every
        SQL statement with its parameters and serves the API docs publicly.
        The error names settings and never shows their values.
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
            if self.database_url == DEFAULT_DATABASE_URL or not database_url_has_host(self.database_url):
                problems.append("set DATABASE_URL to your PostgreSQL address (on EthioDeploy, add the PostgreSQL add-on)")
        if problems:
            raise InvalidSettings(f"Invalid settings (APP_ENV={self.app_env}): " + "; ".join(problems))
        return self

    @property
    def sync_database_url(self) -> str:
        """Return a synchronous database URL for Alembic migrations."""
        return self.database_url.replace("+asyncpg", "")


@lru_cache
def get_settings() -> Settings:
    """Singleton settings instance (cached)."""
    return Settings()
