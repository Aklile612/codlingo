import asyncio
from app.models.user import User
from app.services.firebase_service import send_to_device, init_firebase
from sqlalchemy.future import select
from app.core.database import async_sessionmaker, engine

async def test_push():
    init_firebase()
    async_session = async_sessionmaker(engine, expire_on_commit=False)
    async with async_session() as db:
        result = await db.execute(select(User))
        user = result.scalars().first()
        if not user or not user.fcm_device_token:
            print("No user or FCM token found in database.")
            return
        
        print(f"Found token for {user.github_username}: {user.fcm_device_token[:15]}...")
        msg_id = send_to_device(
            token=user.fcm_device_token,
            title="Codelingo Reminder 🎯",
            body="You haven't opened a Pull Request today! Keep your streak alive!",
            data={"click_action": "FLUTTER_NOTIFICATION_CLICK"}
        )
        if msg_id:
            print(f"Successfully sent! Message ID: {msg_id}")
        else:
            print("Failed to send notification.")

if __name__ == "__main__":
    asyncio.run(test_push())
# codelingo-154
