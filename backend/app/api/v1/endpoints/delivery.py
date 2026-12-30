import uuid

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import require_roles
from app.models.delivery import DeliveryZone
from app.models.enums import AdminRole
from app.models.user import AdminUser
from app.schemas.delivery import (
    DeliveryZoneCreate,
    DeliveryZoneOut,
    DeliveryZoneUpdate,
)

router = APIRouter(prefix="/delivery", tags=["Zones & Tarifs de Livraison"])


@router.get(
    "/zones",
    response_model=list[DeliveryZoneOut],
    summary="Lister les zones et tarifs de livraison actifs (calcul dynamique panier)",
)
async def list_active_delivery_zones(
    db: AsyncSession = Depends(get_db),
) -> list[DeliveryZone]:
    result = await db.execute(
        select(DeliveryZone)
        .where(DeliveryZone.is_active.is_(True))
        .order_by(DeliveryZone.display_order.asc(), DeliveryZone.fee_fcfa.asc())
    )
    return list(result.scalars().all())


@router.get(
    "/admin/zones",
    response_model=list[DeliveryZoneOut],
    summary="[Admin] Lister toutes les zones de livraison",
)
async def list_all_delivery_zones(
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(
        require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER, AdminRole.LOGISTICS)
    ),
) -> list[DeliveryZone]:
    result = await db.execute(
        select(DeliveryZone).order_by(DeliveryZone.display_order.asc())
    )
    return list(result.scalars().all())


@router.post(
    "/admin/zones",
    response_model=DeliveryZoneOut,
    status_code=status.HTTP_201_CREATED,
    summary="[Admin] Créer une zone de livraison",
)
async def create_delivery_zone(
    payload: DeliveryZoneCreate,
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER)),
) -> DeliveryZone:
    existing = await db.execute(
        select(DeliveryZone).where(
            or_(
                DeliveryZone.slug == payload.slug,
                DeliveryZone.name == payload.name,
            )
        )
    )
    if existing.scalar_one_or_none() is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Une zone de livraison avec ce nom ou ce slug existe déjà.",
        )

    zone = DeliveryZone(**payload.model_dump())
    db.add(zone)
    await db.commit()
    await db.refresh(zone)
    return zone


@router.patch(
    "/admin/zones/{zone_id}",
    response_model=DeliveryZoneOut,
    summary="[Admin] Mettre à jour le tarif ou le délai d'une zone de livraison",
)
async def update_delivery_zone(
    zone_id: uuid.UUID,
    payload: DeliveryZoneUpdate,
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(
        require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER, AdminRole.LOGISTICS)
    ),
) -> DeliveryZone:
    result = await db.execute(select(DeliveryZone).where(DeliveryZone.id == zone_id))
    zone = result.scalar_one_or_none()
    if zone is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Zone de livraison introuvable.",
        )

    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(zone, field, value)

    await db.commit()
    await db.refresh(zone)
    return zone
