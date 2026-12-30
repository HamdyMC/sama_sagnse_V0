import secrets
from datetime import datetime, timezone
from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.config import settings
from app.core.database import get_db
from app.core.security import require_roles
from app.models.enums import AdminRole, OrderStatus, PaymentStatus
from app.models.order import Order
from app.models.payment import Payment
from app.models.user import AdminUser
from app.schemas.payment import (
    PaymentInitiateRequest,
    PaymentInitiateResponse,
    PaymentOut,
)
from app.services.order_service import confirm_order_payment_and_deduct_stock
from app.services.paydunya_service import paydunya_service

router = APIRouter(prefix="/payments", tags=["Paiements en ligne PayDunya & IPN"])


def _extract_ipn_fields(raw_data: dict[str, Any]) -> dict[str, Any]:
    """
    Normalise le payload IPN PayDunya envoyé soit en JSON imbriqué (`{"data": {...}}`),
    soit en `application/x-www-form-urlencoded` (`data[hash]`, `data[invoice][token]`, etc.).
    """
    if isinstance(raw_data.get("data"), dict):
        nested = raw_data["data"]
        return {
            "hash": nested.get("hash"),
            "status": nested.get("status"),
            "invoice_token": (nested.get("invoice") or {}).get("token"),
            "receipt_url": nested.get("receipt_url"),
            "customer_phone": (nested.get("customer") or {}).get("phone"),
            "payment_method": nested.get("payment_method"),
            "order_number": (nested.get("custom_data") or {}).get("order_number"),
        }

    return {
        "hash": raw_data.get("data[hash]"),
        "status": raw_data.get("data[status]"),
        "invoice_token": raw_data.get("data[invoice][token]"),
        "receipt_url": raw_data.get("data[receipt_url]"),
        "customer_phone": raw_data.get("data[customer][phone]"),
        "payment_method": raw_data.get("data[payment_method]"),
        "order_number": raw_data.get("data[custom_data][order_number]"),
    }


@router.post(
    "/paydunya/initiate",
    response_model=PaymentInitiateResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Initialiser une facture PayDunya (Sandbox / Live) pour une commande",
)
async def initiate_paydunya_payment(
    payload: PaymentInitiateRequest,
    db: AsyncSession = Depends(get_db),
) -> PaymentInitiateResponse:
    result = await db.execute(
        select(Order)
        .options(selectinload(Order.items))
        .where(Order.order_number == payload.order_number.strip().upper())
    )
    order = result.scalar_one_or_none()
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Commande introuvable.",
        )

    if order.status != OrderStatus.PENDING_PAYMENT:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cette commande ne peut plus être payée (statut actuel : {order.status.label_fr}).",
        )

    invoice_result = await paydunya_service.create_checkout_invoice(order)

    payment = Payment(
        order_id=order.id,
        provider="PAYDUNYA",
        environment_mode=settings.PAYDUNYA_MODE,
        invoice_token=invoice_result["invoice_token"],
        transaction_ref=f"PDY-{order.order_number}-{secrets.token_hex(2).upper()}",
        amount_fcfa=order.total_fcfa,
        currency="XOF",
        status=PaymentStatus.PENDING,
        checkout_url=invoice_result["checkout_url"],
    )
    db.add(payment)
    await db.commit()
    await db.refresh(payment)

    return PaymentInitiateResponse(
        payment_id=payment.id,
        order_number=order.order_number,
        invoice_token=invoice_result["invoice_token"],
        checkout_url=invoice_result["checkout_url"],
        amount_fcfa=payment.amount_fcfa,
        environment_mode=payment.environment_mode,
    )


@router.post(
    "/paydunya/ipn",
    status_code=status.HTTP_200_OK,
    summary="Webhook IPN officiel PayDunya (vérification SHA-512 + mise à jour stock)",
)
async def paydunya_ipn_webhook(
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> dict[str, str]:
    content_type = request.headers.get("content-type", "")
    if "application/json" in content_type:
        raw_payload: dict[str, Any] = await request.json()
    else:
        form_data = await request.form()
        raw_payload = dict(form_data)

    extracted = _extract_ipn_fields(raw_payload)

    # 1. Vérification cryptographique du hash SHA-512 de la MASTER_KEY PayDunya
    if not paydunya_service.verify_ipn_hash(extracted.get("hash")):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Signature IPN PayDunya invalide.",
        )

    invoice_token: str | None = extracted.get("invoice_token")
    if not invoice_token:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Token de facture PayDunya manquant dans le payload IPN.",
        )

    payment_result = await db.execute(
        select(Payment)
        .where(Payment.invoice_token == invoice_token)
        .with_for_update()
    )
    payment = payment_result.scalar_one_or_none()
    if payment is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Transaction PayDunya inconnue.",
        )

    # 2. Double vérification serveur-à-serveur auprès de l'API PayDunya
    confirmed_data = await paydunya_service.confirm_invoice(invoice_token)
    remote_status = str(confirmed_data.get("status", "")).lower()

    payment.ipn_hash_verified = True
    payment.raw_ipn_payload = raw_payload
    payment.receipt_pdf_url = (
        confirmed_data.get("receipt_url") or extracted.get("receipt_url")
    )
    customer_info = confirmed_data.get("customer") or {}
    payment.customer_payer_phone = (
        customer_info.get("phone") or extracted.get("customer_phone")
    )
    payment.payment_method = (
        confirmed_data.get("payment_method") or extracted.get("payment_method")
    )

    if remote_status == "completed":
        payment.status = PaymentStatus.COMPLETED
        payment.confirmed_at = payment.confirmed_at or datetime.now(timezone.utc)
        await confirm_order_payment_and_deduct_stock(
            db=db,
            order_id=payment.order_id,
            payment_reference=payment.transaction_ref or invoice_token,
        )
    elif remote_status == "cancelled":
        payment.status = PaymentStatus.CANCELLED
    elif remote_status in {"failed", "error"}:
        payment.status = PaymentStatus.FAILED

    await db.commit()
    return {"status": "ok", "payment_status": payment.status.value}


@router.get(
    "/paydunya/verify/{invoice_token}",
    response_model=PaymentOut,
    summary="Vérifier le statut d'une transaction au retour du client depuis PayDunya",
)
async def verify_payment_on_return(
    invoice_token: str,
    db: AsyncSession = Depends(get_db),
) -> Payment:
    result = await db.execute(
        select(Payment).where(Payment.invoice_token == invoice_token)
    )
    payment = result.scalar_one_or_none()
    if payment is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Transaction introuvable.",
        )

    if payment.status != PaymentStatus.COMPLETED:
        confirmed_data = await paydunya_service.confirm_invoice(invoice_token)
        if str(confirmed_data.get("status", "")).lower() == "completed":
            payment.status = PaymentStatus.COMPLETED
            payment.confirmed_at = datetime.now(timezone.utc)
            payment.receipt_pdf_url = confirmed_data.get("receipt_url")
            await confirm_order_payment_and_deduct_stock(
                db=db,
                order_id=payment.order_id,
                payment_reference=payment.transaction_ref or invoice_token,
            )
            await db.commit()
            await db.refresh(payment)

    return payment


@router.post(
    "/paydunya/sandbox-complete/{invoice_token}",
    response_model=PaymentOut,
    summary="[Sandbox Dev] Simuler la confirmation IPN PayDunya en développement local",
)
async def simulate_sandbox_payment_completion(
    invoice_token: str,
    payment_method: str = Query(default="wave-senegal"),
    db: AsyncSession = Depends(get_db),
) -> Payment:
    if settings.ENVIRONMENT == "production" or settings.PAYDUNYA_MODE == "live":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Simulation désactivée en mode Production / Live.",
        )

    result = await db.execute(
        select(Payment)
        .where(Payment.invoice_token == invoice_token)
        .with_for_update()
    )
    payment = result.scalar_one_or_none()
    if payment is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Transaction Sandbox introuvable.",
        )

    payment.status = PaymentStatus.COMPLETED
    payment.payment_method = payment_method
    payment.ipn_hash_verified = True
    payment.confirmed_at = payment.confirmed_at or datetime.now(timezone.utc)
    await confirm_order_payment_and_deduct_stock(
        db=db,
        order_id=payment.order_id,
        payment_reference=payment.transaction_ref or invoice_token,
    )
    await db.commit()
    await db.refresh(payment)
    return payment


@router.get(
    "/admin",
    response_model=list[PaymentOut],
    summary="[Admin] Historique et statut des transactions PayDunya",
)
async def list_admin_payments(
    status_filter: PaymentStatus | None = Query(default=None, alias="status"),
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=50, ge=1, le=100),
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER)),
) -> list[Payment]:
    stmt = select(Payment)
    if status_filter is not None:
        stmt = stmt.where(Payment.status == status_filter)
    result = await db.execute(
        stmt.order_by(Payment.created_at.desc()).offset(skip).limit(limit)
    )
    return list(result.scalars().all())
