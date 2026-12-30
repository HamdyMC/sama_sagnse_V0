import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.database import get_db
from app.core.security import require_roles
from app.models.enums import DeliveryMethod, OrderStatus, UserRole
from app.models.order import Order, OrderStatusHistory
from app.models.user import User

router = APIRouter(prefix="/courier", tags=["Espace Livreur (Courses OpenStreetMap)"])


@router.get("/orders", summary="Lister les courses disponibles et assignées au livreur")
async def list_courier_orders(
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(require_roles(UserRole.COURIER, UserRole.ADMIN)),
) -> list[dict]:
    result = await db.execute(
        select(Order)
        .options(selectinload(Order.items), selectinload(Order.status_history))
        .where(Order.delivery_method == DeliveryMethod.HOME_DELIVERY)
        .order_by(Order.created_at.desc())
    )
    orders = result.scalars().all()
    filtered = [
        o
        for o in orders
        if (o.status == OrderStatus.VALIDATED and (o.courier_id is None or o.courier_id == current_user.id))
        or o.courier_id == current_user.id
    ]
    return [
        {
            "id": str(o.id),
            "order_number": o.order_number,
            "status": o.status.value,
            "status_label": o.status.label_fr,
            "customer_full_name": o.customer_full_name,
            "customer_phone": o.customer_phone,
            "delivery_zone_name": o.delivery_zone_name,
            "delivery_address": o.delivery_address,
            "customer_lat": o.customer_lat,
            "customer_lng": o.customer_lng,
            "courier_lat": o.courier_lat,
            "courier_lng": o.courier_lng,
            "total_fcfa": o.total_fcfa,
            "created_at": o.created_at.isoformat(),
        }
        for o in filtered
    ]


@router.post("/orders/{order_id}/start", summary="Démarrer la course (passe en En cours d'expédition)")
async def start_delivery(
    order_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(require_roles(UserRole.COURIER)),
) -> dict:
    result = await db.execute(select(Order).where(Order.id == order_id))
    order = result.scalar_one_or_none()
    if order is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course introuvable.")
    if order.status != OrderStatus.VALIDATED:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Course déjà démarrée ou clôturée.")

    now = datetime.now(timezone.utc)
    order.status = OrderStatus.IN_TRANSIT
    order.courier_id = current_user.id
    order.courier_name = current_user.full_name
    order.courier_phone = current_user.phone
    order.started_at = now
    db.add(
        OrderStatusHistory(
            order_id=order.id,
            previous_status=OrderStatus.VALIDATED,
            new_status=OrderStatus.IN_TRANSIT,
            comment=f"Course démarrée par {current_user.full_name} ({current_user.phone}).",
            changed_by_id=current_user.id,
        )
    )
    await db.commit()
    return {"id": str(order.id), "status": order.status.value, "status_label": order.status.label_fr}


@router.post("/orders/{order_id}/complete", summary="Marquer la livraison comme Terminée")
async def complete_delivery(
    order_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(require_roles(UserRole.COURIER, UserRole.ADMIN)),
) -> dict:
    result = await db.execute(select(Order).where(Order.id == order_id))
    order = result.scalar_one_or_none()
    if order is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course introuvable.")
    if order.status != OrderStatus.IN_TRANSIT:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="La course doit être en cours d'expédition.")

    now = datetime.now(timezone.utc)
    order.status = OrderStatus.COMPLETED
    order.delivered_at = now
    db.add(
        OrderStatusHistory(
            order_id=order.id,
            previous_status=OrderStatus.IN_TRANSIT,
            new_status=OrderStatus.COMPLETED,
            comment=f"Livraison remise au client par {current_user.full_name}.",
            changed_by_id=current_user.id,
        )
    )
    await db.commit()
    return {"id": str(order.id), "status": order.status.value, "status_label": order.status.label_fr}
