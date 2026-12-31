"""
Security utilities — Fernet encryption for GitHub tokens at rest.

NEVER store access tokens in plaintext. This module wraps all
encrypt / decrypt operations behind a clean interface.
"""

from cryptography.fernet import Fernet, InvalidToken

from app.core.config import encryption_key_is_set, get_settings


def _get_fernet() -> Fernet:
    """Return a Fernet instance using the configured encryption key."""
    settings = get_settings()
    key = settings.encryption_key
    if not encryption_key_is_set(key):
        # Development only: Settings refuses to load in production without a key.
        # Derive a deterministic key from secret_key.
        import hashlib
        import base64
        digest = hashlib.sha256(settings.secret_key.encode()).digest()
        key = base64.urlsafe_b64encode(digest).decode()
    return Fernet(key.encode() if isinstance(key, str) else key)


def encrypt_token(plaintext: str) -> str:
    """Encrypt a plaintext token → ciphertext string."""
    fernet = _get_fernet()
    return fernet.encrypt(plaintext.encode()).decode()


def decrypt_token(ciphertext: str) -> str:
    """Decrypt a ciphertext string → plaintext token."""
    fernet = _get_fernet()
    try:
        return fernet.decrypt(ciphertext.encode()).decode()
    except InvalidToken as exc:
        raise ValueError("Failed to decrypt token — key mismatch or corrupted data") from exc
