import asyncio
from datetime import datetime, timezone

from sqlalchemy import event
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from app.models import Base, User
from app.services.activity_service import ActivityService, QuestWindow
from app.services.quest_service import QuestService

from tests.test_activity import FakeGitHub

NOW = datetime(2026, 12, 19, 12, 0, tzinfo=timezone.utc)


def _engine(path):
    engine = create_async_engine(f"sqlite+aiosqlite:///{path}")

    # pysqlite/aiosqlite need this for SAVEPOINT (begin_nested) to behave.
    @event.listens_for(engine.sync_engine, "connect")
    def _connect(dbapi_connection, _record):
        dbapi_connection.isolation_level = None

    @event.listens_for(engine.sync_engine, "begin")
    def _begin(conn):
        conn.exec_driver_sql("BEGIN")

    return engine


def test_claims_pay_once_per_period(tmp_path):
    async def scenario():
        engine = _engine(tmp_path / "claims.db")
        async with engine.begin() as conn:
            await conn.run_sync(Base.metadata.create_all)
        session_factory = async_sessionmaker(engine, expire_on_commit=False)

        service = QuestService(ActivityService(FakeGitHub()))
        window = QuestWindow.for_offset(180, now=NOW)

        async with session_factory() as db:
            user = User(github_id=1, github_username="octo", encrypted_access_token="x", token_hash="h")
            db.add(user)
            await db.commit()

            first = await service.claim(db, user, "token", window)
            await db.commit()
            second = await service.claim(db, user, "token", window)
            await db.commit()
            board = await service.build_board(db, user, "token", window)
            lifetime = await service.xp_since(db, user.id, datetime(2000, 1, 1, tzinfo=timezone.utc))

        await engine.dispose()
        return first, second, board, lifetime

    first, second, board, lifetime = asyncio.run(scenario())

    paid = {r.key: r.xp_earned for r in first.results if r.status == "claimed"}
    assert paid == {
        "daily_commit": 10,
        "daily_review": 20,
        "daily_pr": 30,
        "daily_issue": 40,
        "weekly_issues": 150,
        "weekly_merged_fix": 200,
    }
    unfinished = {r.key for r in first.results if r.status == "not_done"}
    assert unfinished == {"weekly_active_days", "weekly_prs"}
    assert first.xp_earned == 450
    assert first.total_xp == 450
    assert first.level == 5
    assert first.leveled_up

    assert second.xp_earned == 0
    assert second.total_xp == 450
    assert {r.status for r in second.results} == {"already_claimed", "not_done"}

    claimed_on_board = {q.key for q in board.quests if q.claimed}
    assert claimed_on_board == set(paid)
    assert board.total_xp == 450
    assert board.current_streak == 2  # 18th and 19th; the 17th was empty
    assert lifetime == 450
