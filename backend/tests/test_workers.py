import asyncio
import random

from sqlalchemy.ext.asyncio import async_sessionmaker

from app.core.security import encrypt_token
from app.models import Base, User
from app.schemas.recommendation import RecommendationListResponse
from app.services.cache_service import CacheService
from app.services.recommendation_service import RecommendationService
from app.workers import tasks

from tests.test_claims import _engine
from tests.test_recommendations import NOW, FakeGitHub


class FakeCache:
    def __init__(self):
        self.connected = False
        self.values: dict[str, tuple[object, int]] = {}

    async def connect(self):
        self.connected = True

    async def set(self, key, value, ttl=CacheService.TTL_MEDIUM):
        if not self.connected:
            return  # the real CacheService logs and drops writes before connect()
        self.values[key] = (value, ttl)


class PinnedClockService(RecommendationService):
    """The fake GitHub data is dated around NOW; the task itself uses the real clock."""

    async def refresh_for_user(self, *args, **kwargs):
        return await super().refresh_for_user(*args, now=NOW, **kwargs)


def test_nightly_refresh_caches_recommendations_where_the_api_reads_them(tmp_path, monkeypatch):
    engine = _engine(tmp_path / "worker.db")
    session_factory = async_sessionmaker(engine, expire_on_commit=False)

    async def setup() -> str:
        async with engine.begin() as conn:
            await conn.run_sync(Base.metadata.create_all)
        async with session_factory() as db:
            user = User(
                github_id=1,
                github_username="octo",
                encrypted_access_token=encrypt_token("t"),
                token_hash="h",
                top_languages={"Python": 100},
            )
            db.add(user)
            await db.commit()
        # The task runs on its own event loop; don't hand it this loop's connections.
        await engine.dispose()
        return user.id

    user_id = asyncio.run(setup())

    github = FakeGitHub()
    cache = FakeCache()
    monkeypatch.setattr(tasks, "async_session_factory", session_factory)
    monkeypatch.setattr(tasks, "cache_service", cache)
    monkeypatch.setattr(tasks, "github_service", github)
    monkeypatch.setattr(
        tasks,
        "recommendation_service",
        PinnedClockService(github=github, cache=cache, rng=random.Random(4)),
    )

    result = tasks.refresh_user_recommendations(user_id)
    tasks._run_async(engine.dispose())

    assert result["status"] == "success"
    assert cache.connected
    value, ttl = cache.values[CacheService.key_recommendations(user_id)]
    assert ttl == CacheService.TTL_DAY
    cached = RecommendationListResponse.model_validate(value)
    assert cached.user_id == user_id
    assert cached.generated_at == NOW
    assert cached.total == result["recommendations_built"] > 0
    assert "acme/widgets" in {rec.repo_full_name for rec in cached.recommendations}
