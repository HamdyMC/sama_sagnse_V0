from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.database import get_db
from app.core.security import require_roles
from app.models.catalog import Product
from app.models.enums import OrderStatus, UserRole
from app.models.order import Order
from app.models.user import User
from app.schemas.auth import UserOut

router = APIRouter(prefix="/admin", tags=["Statistiques Globales Admin"])


class UserStatusPatch(BaseModel):
    is_active: bool


@router.get("/stats", summary="Statistiques globales, CA, commandes & vues par produit")
async def get_admin_stats(
    db: AsyncSession = Depends(get_db),
    _: User = Depends(require_roles(UserRole.ADMIN)),
) -> dict:
    products = (
        await db.execute(select(Product).options(selectinload(Product.category), selectinload(Product.images)))
    ).scalars().all()
    orders = (
        await db.execute(select(Order).options(selectinload(Order.items)))
    ).scalars().all()
    users = (await db.execute(select(User))).scalars().all()

    valid_orders = [o for o in orders if o.status != OrderStatus.CANCELLED]
    revenue_fcfa = sum(o.total_fcfa for o in valid_orders)
    total_views = sum(p.views_count for p in products)

    status_counts = {s.value: 0 for s in OrderStatus}
    payment_breakdown = {"WAVE": 0, "MAXIT": 0, "CARD": 0}
    delivery_breakdown = {"HOME_DELIVERY": 0, "PICKUP": 0}
    product_sales: dict[str, dict[str, float]] = {}

    for o in orders:
        status_counts[o.status.value] += 1
        if o.status != OrderStatus.CANCELLED:
            payment_breakdown[o.payment_method.value] += 1
            delivery_breakdown[o.delivery_method.value] += 1
            for item in o.items:
                pid = str(item.product_id)
                bucket = product_sales.setdefault(pid, {"sold_qty": 0.0, "revenue_fcfa": 0})
                bucket["sold_qty"] += float(item.quantity)
                bucket["revenue_fcfa"] += item.line_total_fcfa

    product_stats = sorted(
        [
            {
                "id": str(p.id),
                "name": p.name,
                "sku": p.sku,
                "category_name": p.category.name if p.category else "—",
                "image_url": p.images[0].image_url if p.images else "",
                "price_fcfa": p.price_fcfa,
                "unit_label": p.unit_label,
                "min_order_qty": float(p.min_order_qty),
                "stock_quantity": float(p.stock_quantity),
                "views_count": p.views_count,
                "sold_qty": product_sales.get(str(p.id), {}).get("sold_qty", 0.0),
                "revenue_fcfa": int(product_sales.get(str(p.id), {}).get("revenue_fcfa", 0)),
            }
            for p in products
        ],
        key=lambda x: x["views_count"],
        reverse=True,
    )

    return {
        "revenue_fcfa": revenue_fcfa,
        "total_orders": len(orders),
        "total_views": total_views,
        "total_products": len(products),
        "low_stock_products": sum(1 for p in products if p.stock_quantity <= p.low_stock_threshold),
        "clients_count": sum(1 for u in users if u.role == UserRole.CLIENT),
        "couriers_count": sum(1 for u in users if u.role == UserRole.COURIER),
        "status_counts": status_counts,
        "payment_breakdown": payment_breakdown,
        "delivery_breakdown": delivery_breakdown,
        "product_stats": product_stats,
    }


@router.patch("/users/{user_id}/status", response_model=UserOut, summary="Activer ou désactiver un compte")
async def patch_user_status(
    user_id: UUID,
    payload: UserStatusPatch,
    db: AsyncSession = Depends(get_db),
    _: User = Depends(require_roles(UserRole.ADMIN)),
) -> User:
    target = (await db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
    if target is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Compte utilisateur introuvable.")
    target.is_active = payload.is_active
    await db.commit()
    await db.refresh(target)
    return target
