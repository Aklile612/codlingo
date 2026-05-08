"""
Celery background worker configuration.
"""

from celery import Celery
from celery.schedules import crontab

from app.core.config import get_settings

settings = get_settings()

celery_app = Celery(
    "codlingo_workers",
    broker=settings.redis_url,
    backend=settings.redis_url,
    include=["app.workers.tasks"],
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",
    enable_utc=True,
    task_track_started=True,
    task_time_limit=3600,
)



celery_app.conf.beat_schedule = {
    "sync-active-users-daily": {
        "task": "app.workers.tasks.sync_active_users",
        "schedule": crontab(hour=2, minute=0),  # Every day at 02:00 UTC
    },
    "refresh-recommendations-daily": {
        "task": "app.workers.tasks.refresh_all_recommendations",
        "schedule": crontab(hour=4, minute=0),  # Every day at 04:00 UTC
    },
    "notify-streaks-daily": {
        "task": "app.workers.tasks.check_streaks_and_notify_daily",
        "schedule": crontab(hour=20, minute=0),  
    },
    "notify-weekly-weekend-challenge": {
        "task": "app.workers.tasks.send_weekly_encouragement",
        "schedule": crontab(day_of_week=5, hour=16, minute=0),  
    },
}
# codelingo-110
