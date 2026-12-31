import pytest
from cryptography.fernet import Fernet
from pydantic import ValidationError

from app.core.config import DEFAULT_SECRET_KEY, PLACEHOLDER_ENCRYPTION_KEY, Settings

SETTING_NAMES = ("APP_ENV", "DEBUG", "SECRET_KEY", "ENCRYPTION_KEY")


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
        **values,
    }


def test_development_runs_on_the_example_defaults():
    config = settings(encryption_key=PLACEHOLDER_ENCRYPTION_KEY)
    assert config.secret_key == DEFAULT_SECRET_KEY
    assert not config.is_production


def test_production_with_real_secrets_starts():
    assert settings(**production()).is_production


def test_production_refuses_the_example_defaults():
    with pytest.raises(ValidationError) as error:
        settings(app_env="production", encryption_key=PLACEHOLDER_ENCRYPTION_KEY)
    message = str(error.value)
    assert "ENCRYPTION_KEY" in message
    assert "SECRET_KEY" in message
    assert "DEBUG=false" in message


@pytest.mark.parametrize(
    ("override", "named"),
    [
        ({"encryption_key": ""}, "ENCRYPTION_KEY"),
        ({"secret_key": DEFAULT_SECRET_KEY}, "SECRET_KEY"),
        ({"secret_key": "too-short"}, "SECRET_KEY"),
        ({"debug": True}, "DEBUG=false"),
    ],
)
def test_production_names_each_missing_secret(override, named):
    with pytest.raises(ValidationError, match=named):
        settings(**production(**override))


def test_a_malformed_encryption_key_fails_in_any_environment():
    with pytest.raises(ValidationError, match="not a valid Fernet key"):
        settings(encryption_key="not-a-fernet-key")


def test_environment_variables_are_checked(monkeypatch):
    monkeypatch.setenv("APP_ENV", "production")
    monkeypatch.setenv("DEBUG", "false")
    monkeypatch.setenv("SECRET_KEY", DEFAULT_SECRET_KEY)
    with pytest.raises(ValidationError, match="SECRET_KEY"):
        settings()
