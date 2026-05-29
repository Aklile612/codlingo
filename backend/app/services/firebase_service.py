"""
Firebase Cloud Messaging service — sends push notifications to user devices.

Uses the Firebase Admin SDK with a service account key stored at
backend/firebase-adminsdk.json (mounted into the Docker container).
"""

import logging
from pathlib import Path

import firebase_admin
from firebase_admin import credentials, messaging

logger = logging.getLogger(__name__)

# ── SDK Initialization ──────────────────────────────────────
# Locate the service account key relative to the project root.
_CRED_PATH = Path(__file__).resolve().parent.parent.parent / "firebase-adminsdk.json"

_firebase_app: firebase_admin.App | None = None


def init_firebase() -> None:
    """Initialize the Firebase Admin SDK (idempotent — safe to call multiple times)."""
    global _firebase_app
    if _firebase_app is not None:
        return
    if not _CRED_PATH.exists():
        logger.warning("Firebase credentials not found at %s — push notifications disabled", _CRED_PATH)
        return
    cred = credentials.Certificate(str(_CRED_PATH))
    _firebase_app = firebase_admin.initialize_app(cred)
    logger.info("Firebase Admin SDK initialized (%s)", _CRED_PATH.name)


def is_initialized() -> bool:
    return _firebase_app is not None


# ── Send Helpers ────────────────────────────────────────────

def send_to_device(token: str, title: str, body: str, data: dict[str, str] | None = None) -> str | None:
    """
    Send a push notification to a single device.

    Returns the FCM message ID on success, or None on failure.
    """
    if not is_initialized():
        logger.warning("Firebase not initialized — skipping push to %s…%s", token[:8], token[-4:])
        return None

    message = messaging.Message(
        notification=messaging.Notification(title=title, body=body),
        data=data or {},
        token=token,
        android=messaging.AndroidConfig(
            priority="high",
            notification=messaging.AndroidNotification(
                icon="launcher_icon",
                color="#39FF14",       # Codelingo neon green
                sound="default",
                channel_id="codelingo_quests",
            ),
        ),
    )

    try:
        msg_id = messaging.send(message)
        logger.info("Push sent → %s (msg=%s)", token[:12], msg_id)
        return msg_id
    except messaging.UnregisteredError:
        logger.warning("FCM token expired/unregistered: %s…%s", token[:8], token[-4:])
        return None
    except Exception as exc:
        logger.error("FCM send failed: %s", exc)
        return None


def send_to_many(tokens: list[str], title: str, body: str, data: dict[str, str] | None = None) -> int:
    """
    Send a push notification to multiple devices.

    Returns the number of successfully sent messages.
    """
    if not is_initialized() or not tokens:
        return 0

    message = messaging.MulticastMessage(
        notification=messaging.Notification(title=title, body=body),
        data=data or {},
        tokens=tokens,
        android=messaging.AndroidConfig(
            priority="high",
            notification=messaging.AndroidNotification(
                icon="launcher_icon",
                color="#39FF14",
                sound="default",
                channel_id="codelingo_quests",
            ),
        ),
    )

    try:
        response = messaging.send_each_for_multicast(message)
        logger.info("Multicast push: %d/%d succeeded", response.success_count, len(tokens))
        return response.success_count
    except Exception as exc:
        logger.error("FCM multicast failed: %s", exc)
        return 0
# codelingo-173
