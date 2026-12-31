

from contextlib import asynccontextmanager
from typing import AsyncGenerator

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import get_settings
from app.routers import auth, leaderboard, quests, recommendations, sync
from app.services.cache_service import cache_service

settings = get_settings()


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncGenerator[None, None]:
    """Startup and shutdown events."""
    # Startup
    await cache_service.connect()

    yield

    # Shutdown
    await cache_service.disconnect()


def create_app() -> FastAPI:
    """Application factory."""
    app = FastAPI(
        title="Codlingo API",
        description="Quests, XP and issue recommendations for Codlingo",
        version="1.0.0",
        lifespan=lifespan,
        docs_url="/docs" if settings.debug else None,
        redoc_url="/redoc" if settings.debug else None,
        openapi_url="/openapi.json" if settings.debug else None,
    )

    # ── CORS Middleware ─────────────────────────────────────
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],  # Adjust in production (e.g., flutter web domain)
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # ── Routers ─────────────────────────────────────────────
    app.include_router(auth.router, prefix="/api/v1")
    app.include_router(sync.router, prefix="/api/v1")
    app.include_router(recommendations.router, prefix="/api/v1")
    app.include_router(quests.router, prefix="/api/v1")
    app.include_router(leaderboard.router, prefix="/api/v1")

    # ── Health Check ────────────────────────────────────────
    # Also on "/": hosts such as EthioDeploy probe the root path by default.
    @app.get("/", include_in_schema=False)
    @app.get("/health", tags=["system"])
    async def health_check() -> dict:
        return {
            "status": "ok",
            "environment": settings.app_env,
            "version": "1.0.0",
        }

    return app


app = create_app()

if __name__ == "__main__":
    import uvicorn
    uvicorn.run("app.main:app", host="0.0.0.0", port=8000, reload=True)
