import uuid
from datetime import datetime
from typing import TYPE_CHECKING, Any

from sqlalchemy import (
    Boolean,
    DateTime,
    Enum as SQLEnum,
    ForeignKey,
    Integer,
    String,
    Text,
    func,
)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base
from app.models.enums import PaymentStatus

if TYPE_CHECKING:
    from app.models.order import Order


class Payment(Base):
    """Transaction PayDunya associée à une commande Sama Sagnsé."""

    __tablename__ = "payments"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    order_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("orders.id", ondelete="RESTRICT"),
        index=True,
        nullable=False,
    )
    provider: Mapped[str] = mapped_column(
        String(40), default="PAYDUNYA", nullable=False
    )
    environment_mode: Mapped[str] = mapped_column(
        String(20), default="sandbox", nullable=False
    )
    invoice_token: Mapped[str | None] = mapped_column(
        String(120), unique=True, index=True, nullable=True
    )
    transaction_ref: Mapped[str | None] = mapped_column(
        String(120), unique=True, nullable=True
    )
    payment_method: Mapped[str | None] = mapped_column(String(60), nullable=True)
    amount_fcfa: Mapped[int] = mapped_column(Integer, nullable=False)
    currency: Mapped[str] = mapped_column(String(10), default="XOF", nullable=False)
    status: Mapped[PaymentStatus] = mapped_column(
        SQLEnum(PaymentStatus, name="payment_status"),
        default=PaymentStatus.INITIATED,
        index=True,
        nullable=False,
    )
    checkout_url: Mapped[str | None] = mapped_column(String(500), nullable=True)
    receipt_pdf_url: Mapped[str | None] = mapped_column(String(500), nullable=True)
    customer_payer_phone: Mapped[str | None] = mapped_column(String(40), nullable=True)
    ipn_hash_verified: Mapped[bool] = mapped_column(
        Boolean, default=False, nullable=False
    )
    raw_ipn_payload: Mapped[dict[str, Any] | None] = mapped_column(JSONB, nullable=True)
    error_message: Mapped[str | None] = mapped_column(Text, nullable=True)
    confirmed_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )

    order: Mapped["Order"] = relationship("Order", back_populates="payments")
