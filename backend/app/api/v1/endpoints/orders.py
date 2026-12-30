import re
import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.database import get_db
from app.core.security import require_roles
from app.models.enums import AdminRole, OrderStatus
from app.models.order import Order, OrderStatusHistory
from app.models.user import AdminUser
from app.schemas.order import (
    OrderCreate,
    OrderOut,
    OrderPublicTrackingOut,
    OrderStatusUpdate,
)
from app.services.order_service import create_customer_order

router = APIRouter(prefix="/orders", tags=["Commandes & Suivi de Livraison"])


# ==============================================================================
# ROUTES CLIENT (CRÉATION DE COMMANDE & SUIVI DE LIVRAISON DÉDIÉ)
# ==============================================================================
@router.post(
    "",
    response_model=OrderOut,
    status_code=status.HTTP_201_CREATED,
    summary="Valider le panier et créer une commande client",
)
async def create_order_endpoint(
    payload: OrderCreate,
    db: AsyncSession = Depends(get_db),
) -> Order:
    return await create_customer_order(db=db, payload=payload)


@router.get(
    "/track/{order_number}",
    response_model=OrderPublicTrackingOut,
    summary="Suivi public de commande et livraison (référence + téléphone client)",
)
async def track_order_public(
    order_number: str,
    phone: str = Query(..., min_length=7, description="Numéro de téléphone de la commande"),
    db: AsyncSession = Depends(get_db),
) -> Order:
    result = await db.execute(
        select(Order)
        .options(
            selectinload(Order.items),
            selectinload(Order.status_history),
        )
        .where(Order.order_number == order_number.strip().upper())
    )
    order = result.scalar_one_or_none()
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Aucune commande trouvée pour cette référence.",
        )

    # Vérification des 9 derniers chiffres du téléphone sénégalais pour confidentialité
    input_digits = re.sub(r"\D", "", phone)[-9:]
    order_digits = re.sub(r"\D", "", order.customer_phone)[-9:]
    if not input_digits or input_digits != order_digits:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Le numéro de téléphone ne correspond pas à cette commande.",
        )

    return order


# ==============================================================================
# ROUTES ADMINISTRATION (GESTION DES COMMANDES & AVANCEMENT DES LIVRAISONS)
# ==============================================================================
@router.get(
    "/admin",
    response_model=list[OrderOut],
    summary="[Admin] Tableau filtrable des commandes et livraisons",
)
async def list_admin_orders(
    status_filter: OrderStatus | None = Query(default=None, alias="status"),
    search: str | None = Query(default=None, max_length=100),
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=50, ge=1, le=100),
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(
        require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER, AdminRole.LOGISTICS)
    ),
) -> list[Order]:
    stmt = select(Order).options(
        selectinload(Order.items),
        selectinload(Order.status_history),
    )

    if status_filter is not None:
        stmt = stmt.where(Order.status == status_filter)

    if search:
        pattern = f"%{search.strip()}%"
        stmt = stmt.where(
            or_(
                Order.order_number.ilike(pattern),
                Order.customer_full_name.ilike(pattern),
                Order.customer_phone.ilike(pattern),
            )
        )

    result = await db.execute(
        stmt.order_by(Order.created_at.desc()).offset(skip).limit(limit)
    )
    return list(result.scalars().all())


@router.get(
    "/admin/{order_id}",
    response_model=OrderOut,
    summary="[Admin] Détail complet d'une commande",
)
async def get_admin_order_detail(
    order_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(
        require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER, AdminRole.LOGISTICS)
    ),
) -> Order:
    result = await db.execute(
        select(Order)
        .options(
            selectinload(Order.items),
            selectinload(Order.status_history),
        )
        .where(Order.id == order_id)
    )
    order = result.scalar_one_or_none()
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Commande introuvable."
        )
    return order


@router.patch(
    "/admin/{order_id}/status",
    response_model=OrderOut,
    summary="[Admin] Mettre à jour le statut de commande et le suivi de livraison",
)
async def update_order_status(
    order_id: uuid.UUID,
    payload: OrderStatusUpdate,
    db: AsyncSession = Depends(get_db),
    current_admin: AdminUser = Depends(
        require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER, AdminRole.LOGISTICS)
    ),
) -> Order:
    result = await db.execute(
        select(Order)
        .options(
            selectinload(Order.items),
            selectinload(Order.status_history),
        )
        .where(Order.id == order_id)
    )
    order = result.scalar_one_or_none()
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Commande introuvable."
        )

    previous_status = order.status
    now = datetime.now(timezone.utc)
    order.status = payload.status

    if payload.courier_name is not None:
        order.courier_name = payload.courier_name
    if payload.courier_phone is not None:
        order.courier_phone = payload.courier_phone
    if payload.delivery_tracking_note is not None:
        order.delivery_tracking_note = payload.delivery_tracking_note

    if payload.status == OrderStatus.PAID and order.paid_at is None:
        order.paid_at = now
    elif payload.status == OrderStatus.IN_PREPARATION and order.in_preparation_at is None:
        order.in_preparation_at = now
    elif payload.status == OrderStatus.SHIPPING and order.shipped_at is None:
        order.shipped_at = now
    elif payload.status == OrderStatus.DELIVERED and order.delivered_at is None:
        order.delivered_at = now
    elif payload.status == OrderStatus.CANCELLED and order.cancelled_at is None:
        order.cancelled_at = now

    if previous_status != payload.status or payload.comment:
        db.add(
            OrderStatusHistory(
                order_id=order.id,
                previous_status=previous_status,
                new_status=payload.status,
                comment=payload.comment
                or f"Statut passé à « {payload.status.label_fr} ».",
                changed_by_id=current_admin.id,
            )
        )

    await db.commit()
    refreshed = await db.execute(
        select(Order)
        .options(
            selectinload(Order.items),
            selectinload(Order.status_history),
        )
        .where(Order.id == order.id)
    )
    return refreshed.scalar_one()
