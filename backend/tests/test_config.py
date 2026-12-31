import pytest
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient

from app import main
from app.core.config import (
    DEFAULT_DATABASE_URL,
    DEFAULT_SECRET_KEY,
    PLACEHOLDER_ENCRYPTION_KEY,
    InvalidSettings,
    Settings,
    async_database_url,
)

SETTING_NAMES = ("APP_ENV", "DEBUG", "SECRET_KEY", "ENCRYPTION_KEY", "DATABASE_URL")


@pytest.fixture(autouse=True)
def clean_environment(monkeypatch):
    for name in SETTING_NAMES:
        monkeypatch.delenv(name, raising=False)


def settings(**values) -> Settings:
    return Settings(_env_file=None, **values)


def production(**values) -> dict:
    return {
        "app_env": "production",
        "debug": False,
        "secret_key": "k" * 48,
        "encryption_key": Fernet.generate_key().decode(),
        "database_url": "postgres://app:pw@db.internal:5432/app",
        **values,
    }


def test_development_runs_on_the_example_defaults():
    config = settings(encryption_key=PLACEHOLDER_ENCRYPTION_KEY)
    assert config.secret_key == DEFAULT_SECRET_KEY
    assert config.database_url == DEFAULT_DATABASE_URL
    assert not config.is_production


def test_production_with_real_secrets_starts():
    assert settings(**production()).is_production


def test_production_refuses_the_example_defaults():
    with pytest.raises(InvalidSettings) as error:
        settings(app_env="production", encryption_key=PLACEHOLDER_ENCRYPTION_KEY)
    message = str(error.value)
    for named in ("ENCRYPTION_KEY", "SECRET_KEY", "DEBUG=false", "DATABASE_URL"):
        assert named in message


@pytest.mark.parametrize(
    ("override", "named"),
    [
        ({"encryption_key": ""}, "ENCRYPTION_KEY"),
        ({"secret_key": DEFAULT_SECRET_KEY}, "SECRET_KEY"),
        ({"secret_key": "too-short"}, "SECRET_KEY"),
        ({"debug": True}, "DEBUG=false"),
        ({"database_url": DEFAULT_DATABASE_URL}, "DATABASE_URL"),
        ({"database_url": "postgres://"}, "DATABASE_URL"),
        ({"database_url": "not a url"}, "DATABASE_URL"),
    ],
)
def test_production_names_each_missing_setting(override, named):
    with pytest.raises(InvalidSettings, match=named):
        settings(**production(**override))


def test_the_error_never_shows_setting_values():
    secret = "s" * 31  # one character short, so SECRET_KEY is rejected
    key = Fernet.generate_key().decode()
    with pytest.raises(InvalidSettings) as error:
        settings(**production(secret_key=secret, encryption_key=key))
    shown = str(error.value) + repr(error.value)
    assert secret not in shown
    assert key[-12:] not in shown
    assert "db.internal" not in shown


def test_a_malformed_encryption_key_fails_in_any_environment():
    with pytest.raises(InvalidSettings, match="not a valid Fernet key"):
        settings(encryption_key="not-a-fernet-key")


def test_environment_variables_are_checked(monkeypatch):
    monkeypatch.setenv("APP_ENV", "production")
    monkeypatch.setenv("DEBUG", "false")
    monkeypatch.setenv("SECRET_KEY", DEFAULT_SECRET_KEY)
    with pytest.raises(InvalidSettings, match="SECRET_KEY"):
        settings()


@pytest.mark.parametrize(
    ("given", "expected"),
    [
        ("postgres://u:p@db:5432/app", "postgresql+asyncpg://u:p@db:5432/app"),
        ("postgresql://u:p@db:5432/app", "postgresql+asyncpg://u:p@db:5432/app"),
        ("postgresql+asyncpg://u:p@db/app", "postgresql+asyncpg://u:p@db/app"),
        ("postgres://u:p@db/app?sslmode=require", "postgresql+asyncpg://u:p@db/app?ssl=require"),
        ("postgres://u:p@db/app?sslmode=require&ssl=prefer", "postgresql+asyncpg://u:p@db/app?ssl=prefer"),
        ("  postgres://u:p@db/app\n", "postgresql+asyncpg://u:p@db/app"),
        ("sqlite+aiosqlite:///test.db", "sqlite+aiosqlite:///test.db"),
    ],
)
def test_database_urls_are_rewritten_for_asyncpg(given, expected):
    assert async_database_url(given) == expected
    assert settings(database_url=given).database_url == expected


def test_production_app_answers_on_root_and_hides_the_api_description(monkeypatch):
    monkeypatch.setattr(main, "settings", settings(**production()))
    client = TestClient(main.create_app())

    assert client.get("/").json()["environment"] == "production"
    assert client.get("/health").status_code == 200
    for hidden in ("/docs", "/redoc", "/openapi.json"):
        assert client.get(hidden).status_code == 404
