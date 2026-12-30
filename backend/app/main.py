import logging
import os
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy import select

from app.api.v1.router import api_router
from app.core.config import settings
from app.core.database import AsyncSessionLocal
from app.core.security import hash_password
from app.models.enums import AdminRole
from app.models.user import AdminUser
from app.services.seed_service import seed_initial_catalog_and_zones

logger = logging.getLogger("sama_sagnse")


async def _bootstrap_initial_data() -> None:
    """Crée le SUPER_ADMIN initial et le catalogue de départ si la base est vide."""
    try:
        async with AsyncSessionLocal() as session:
            result = await session.execute(
                select(AdminUser).where(
                    AdminUser.email == settings.FIRST_SUPERADMIN_EMAIL.lower()
                )
            )
            if result.scalar_one_or_none() is None:
                superadmin = AdminUser(
                    email=settings.FIRST_SUPERADMIN_EMAIL.lower(),
                    hashed_password=hash_password(settings.FIRST_SUPERADMIN_PASSWORD),
                    full_name=settings.FIRST_SUPERADMIN_FULLNAME,
                    role=AdminRole.SUPER_ADMIN,
                    is_active=True,
                )
                session.add(superadmin)
                await session.commit()
                logger.info(
                    "Compte SUPER_ADMIN initialisé : %s",
                    settings.FIRST_SUPERADMIN_EMAIL,
                )
            await seed_initial_catalog_and_zones(session)
    except Exception as exc:  # pragma: no cover
        logger.warning(
            "Initialisation base différée (PostgreSQL non joignable au démarrage) : %s",
            exc,
        )


@asynccontextmanager
async def lifespan(_: FastAPI) -> AsyncIterator[None]:
    os.makedirs(os.path.join(settings.UPLOAD_DIR, "products"), exist_ok=True)
    await _bootstrap_initial_data()
    yield


app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.PROJECT_VERSION,
    description=(
        "API REST E-Commerce **Sama Sagnsé** au Sénégal.\n\n"
        "### Périmètre MVP\n"
        "- Catalogue des tissus, gestion des métrages & stocks en FCFA\n"
        "- Panier, calcul dynamique des frais de livraison par zone au Sénégal\n"
        "- Paiement en ligne **PayDunya** (Sandbox / Production + Webhook IPN SHA-512)\n"
        "- Suivi public des commandes & Back-Office Administration protégé par JWT / RBAC"
    ),
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

os.makedirs(settings.UPLOAD_DIR, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=settings.UPLOAD_DIR), name="uploads")

app.include_router(api_router, prefix=settings.API_V1_STR)


@app.get("/health", tags=["Système"], summary="Healthcheck Docker / Nginx")
async def healthcheck() -> dict[str, str]:
    return {
        "status": "healthy",
        "brand": "Sama Sagnsé",
        "environment": settings.ENVIRONMENT,
        "paydunya_mode": settings.PAYDUNYA_MODE,
    }
