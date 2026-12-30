import secrets
import uuid
from datetime import datetime, timezone
from decimal import Decimal, ROUND_HALF_UP

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.catalog import Product
from app.models.delivery import DeliveryZone
from app.models.enums import OrderStatus
from app.models.order import Order, OrderItem, OrderStatusHistory
from app.schemas.order import OrderCreate


def _generate_order_number() -> str:
    """Génère une référence de commande lisible (ex: SS-20261225-8F3C)."""
    today = datetime.now(timezone.utc).strftime("%Y%m%d")
    suffix = secrets.token_hex(2).upper()
    return f"SS-{today}-{suffix}"


async def create_customer_order(
    db: AsyncSession,
    payload: OrderCreate,
) -> Order:
    """
    Valide le panier, calcule dynamiquement la livraison selon la zone choisie
    et enregistre la commande en statut `PENDING_PAYMENT` (En attente).
    """
    zone_result = await db.execute(
        select(DeliveryZone).where(
            DeliveryZone.id == payload.delivery_zone_id,
            DeliveryZone.is_active.is_(True),
        )
    )
    zone = zone_result.scalar_one_or_none()
    if zone is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Zone de livraison introuvable ou indisponible.",
        )

    # Agréger les quantités si le même tissu apparaît plusieurs fois dans le panier
    aggregated_quantities: dict[uuid.UUID, Decimal] = {}
    for item in payload.items:
        aggregated_quantities[item.product_id] = (
            aggregated_quantities.get(item.product_id, Decimal("0"))
            + item.quantity
        )

    product_ids = sorted(aggregated_quantities.keys())
    products_result = await db.execute(
        select(Product).where(
            Product.id.in_(product_ids),
            Product.is_active.is_(True),
        )
    )
    products_by_id = {p.id: p for p in products_result.scalars().all()}

    subtotal_fcfa = 0
    order_items: list[OrderItem] = []

    for product_id, qty in aggregated_quantities.items():
        product = products_by_id.get(product_id)
        if product is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Tissu {product_id} introuvable ou retiré de la vente.",
            )

        if qty < product.min_order_qty:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Quantité minimale pour « {product.name} » : "
                    f"{product.min_order_qty} {product.unit_label}."
                ),
            )

        remainder = (qty - product.min_order_qty) % product.qty_step
        if remainder != Decimal("0"):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Le métrage de « {product.name} » doit évoluer par pas de "
                    f"{product.qty_step} {product.unit_label}."
                ),
            )

        if product.stock_quantity < qty:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=(
                    f"Stock insuffisant pour « {product.name} » "
                    f"(disponible : {product.stock_quantity} {product.unit_label})."
                ),
            )

        line_total = int(
            (qty * Decimal(product.price_fcfa)).quantize(
                Decimal("1"), rounding=ROUND_HALF_UP
            )
        )
        subtotal_fcfa += line_total

        order_items.append(
            OrderItem(
                product_id=product.id,
                product_name=product.name,
                product_sku=product.sku,
                unit_label=product.unit_label,
                quantity=qty,
                unit_price_fcfa=product.price_fcfa,
                line_total_fcfa=line_total,
            )
        )

    total_fcfa = subtotal_fcfa + zone.fee_fcfa

    order = Order(
        order_number=_generate_order_number(),
        status=OrderStatus.PENDING_PAYMENT,
        customer_full_name=payload.customer_full_name.strip(),
        customer_phone=payload.customer_phone,
        customer_email=payload.customer_email,
        delivery_zone_id=zone.id,
        delivery_zone_name=zone.name,
        delivery_address=payload.delivery_address.strip(),
        delivery_notes=payload.delivery_notes,
        subtotal_fcfa=subtotal_fcfa,
        delivery_fee_fcfa=zone.fee_fcfa,
        total_fcfa=total_fcfa,
        items=order_items,
        status_history=[
            OrderStatusHistory(
                previous_status=None,
                new_status=OrderStatus.PENDING_PAYMENT,
                comment="Commande enregistrée — en attente de règlement PayDunya.",
            )
        ],
    )

    db.add(order)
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


async def confirm_order_payment_and_deduct_stock(
    db: AsyncSession,
    order_id: uuid.UUID,
    payment_reference: str,
) -> Order:
    """
    Transaction atomique & idempotente exécutée à la confirmation PayDunya :
    1. Verrouille la commande (`SELECT ... FOR UPDATE`).
    2. Décrémente une seule fois le stock des tissus commandés (`stock_deducted`).
    3. Passe la commande au statut `PAID` ("Payée") et journalise l'événement.
    """
    order_result = await db.execute(
        select(Order)
        .options(selectinload(Order.items))
        .where(Order.id == order_id)
        .with_for_update()
    )
    order = order_result.scalar_one_or_none()
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Commande associée au paiement introuvable.",
        )

    # Idempotence stricte : si un webhook IPN est rejoué par PayDunya, on ne touche plus au stock
    if order.stock_deducted:
        return order

    product_ids = sorted({item.product_id for item in order.items})
    products_result = await db.execute(
        select(Product)
        .where(Product.id.in_(product_ids))
        .order_by(Product.id)
        .with_for_update()
    )
    products_map = {p.id: p for p in products_result.scalars().all()}

    for item in order.items:
        product = products_map.get(item.product_id)
        if product is not None:
            new_stock = product.stock_quantity - item.quantity
            product.stock_quantity = max(Decimal("0.00"), new_stock)

    previous_status = order.status
    now = datetime.now(timezone.utc)
    order.stock_deducted = True
    if order.status == OrderStatus.PENDING_PAYMENT:
        order.status = OrderStatus.PAID
        order.paid_at = now
        db.add(
            OrderStatusHistory(
                order_id=order.id,
                previous_status=previous_status,
                new_status=OrderStatus.PAID,
                comment=(
                    f"Paiement PayDunya confirmé (Réf. {payment_reference}) — "
                    "stock mis à jour automatiquement."
                ),
            )
        )

    return order
