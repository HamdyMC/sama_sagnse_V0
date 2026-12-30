from fastapi import APIRouter

from app.api.v1.endpoints import admin_stats, auth, catalog, courier, delivery

api_router = APIRouter()
api_router.include_router(auth.router)
api_router.include_router(catalog.router)
api_router.include_router(delivery.router)
api_router.include_router(courier.router)
api_router.include_router(admin_stats.router)
