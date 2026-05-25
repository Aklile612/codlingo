import asyncio
from app.models.user import User
from app.services.recommendation_service import recommendation_service
from app.services.github_service import github_service
from sqlalchemy.future import select
from app.core.database import async_sessionmaker, engine
from app.core.security import decrypt_token

async def test_recs():
    async_session = async_sessionmaker(engine, expire_on_commit=False)
    async with async_session() as db:
        result = await db.execute(select(User))
        user = result.scalars().first()
        token = decrypt_token(user.encrypted_access_token)
        print("Fetching for", user.github_username)
        starred = await github_service.fetch_starred_repos(token)
        recs = await recommendation_service.generate_recommendations(
            token=token,
            username=user.github_username,
            top_languages=user.top_languages,
            starred_repos=starred,
        )
        print("Success! Generated", len(recs), "recs.")

if __name__ == "__main__":
    asyncio.run(test_recs())
# codelingo-46
# codelingo-163
