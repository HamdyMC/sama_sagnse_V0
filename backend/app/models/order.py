import uuid
from datetime import datetime
from decimal import Decimal
from typing import TYPE_CHECKING

from sqlalchemy import (
    Boolean,
    DateTime,
    Enum as SQLEnum,
    Float,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
    func,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base
from app.models.enums import DeliveryMethod, OrderStatus, SimulatedPaymentMethod

if TYPE_CHECKING:
    from app.models.delivery import DeliveryZone


class Order(Base):
    """Commande client Sama Sagnsé (Retrait boutique ou Livraison OpenStreetMap)."""

    __tablename__ = "orders"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    order_number: Mapped[str] = mapped_column(
        String(32), unique=True, index=True, nullable=False
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="RESTRICT"),
        index=True,
        nullable=False,
    )
    status: Mapped[OrderStatus] = mapped_column(
        SQLEnum(OrderStatus, name="order_status"),
        default=OrderStatus.VALIDATED,
        index=True,
        nullable=False,
    )

    # Coordonnées client (prénom, nom, téléphone, email optionnel)
    customer_first_name: Mapped[str] = mapped_column(String(100), nullable=False)
    customer_last_name: Mapped[str] = mapped_column(String(100), nullable=False)
    customer_phone: Mapped[str] = mapped_column(String(30), index=True, nullable=False)
    customer_email: Mapped[str | None] = mapped_column(String(255), nullable=True)

    # Mode de réception & localisation OpenStreetMap
    delivery_method: Mapped[DeliveryMethod] = mapped_column(
        SQLEnum(DeliveryMethod, name="delivery_method"),
        default=DeliveryMethod.HOME_DELIVERY,
        nullable=False,
    )
    delivery_zone_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("delivery_zones.id", ondelete="SET NULL"),
        nullable=True,
    )
    delivery_zone_name: Mapped[str] = mapped_column(String(150), nullable=False)
    delivery_address: Mapped[str] = mapped_column(Text, nullable=False)
    customer_lat: Mapped[float | None] = mapped_column(Float, nullable=True)
    customer_lng: Mapped[float | None] = mapped_column(Float, nullable=True)
    delivery_notes: Mapped[str | None] = mapped_column(Text, nullable=True)

    # Livreur assigné
    courier_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        index=True,
        nullable=True,
    )
    courier_name: Mapped[str | None] = mapped_column(String(200), nullable=True)
    courier_phone: Mapped[str | None] = mapped_column(String(30), nullable=True)
    courier_lat: Mapped[float | None] = mapped_column(Float, nullable=True)
    courier_lng: Mapped[float | None] = mapped_column(Float, nullable=True)

    # Paiement simulé (Wave / Max It / Carte)
    payment_method: Mapped[SimulatedPaymentMethod] = mapped_column(
        SQLEnum(SimulatedPaymentMethod, name="simulated_payment_method"),
        default=SimulatedPaymentMethod.WAVE,
        nullable=False,
    )
    payment_status: Mapped[str] = mapped_column(
        String(40), default="SIMULATED_PAID", nullable=False
    )

    subtotal_fcfa: Mapped[int] = mapped_column(Integer, nullable=False)
    delivery_fee_fcfa: Mapped[int] = mapped_column(Integer, nullable=False)
    total_fcfa: Mapped[int] = mapped_column(Integer, nullable=False)
    stock_deducted: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)

    started_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    delivered_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    cancelled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )

    delivery_zone: Mapped["DeliveryZone | None"] = relationship("DeliveryZone")
    items: Mapped[list["OrderItem"]] = relationship(
        "OrderItem", back_populates="order", cascade="all, delete-orphan"
    )
    status_history: Mapped[list["OrderStatusHistory"]] = relationship(
        "OrderStatusHistory",
        back_populates="order",
        cascade="all, delete-orphan",
        order_by="OrderStatusHistory.created_at",
    )

    @property
    def customer_full_name(self) -> str:
        return f"{self.customer_first_name} {self.customer_last_name}".strip()


class OrderItem(Base):
    """Ligne de commande (snapshot immuable du tissu, métrage et tarif FCFA)."""

    __tablename__ = "order_items"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    order_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("orders.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    product_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("products.id", ondelete="RESTRICT"),
        index=True,
        nullable=False,
    )
    product_name: Mapped[str] = mapped_column(String(200), nullable=False)
    product_sku: Mapped[str] = mapped_column(String(64), nullable=False)
    unit_label: Mapped[str] = mapped_column(String(40), nullable=False)
    quantity: Mapped[Decimal] = mapped_column(Numeric(8, 2), nullable=False)
    unit_price_fcfa: Mapped[int] = mapped_column(Integer, nullable=False)
    line_total_fcfa: Mapped[int] = mapped_column(Integer, nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )

    order: Mapped["Order"] = relationship("Order", back_populates="items")


class OrderStatusHistory(Base):
    """Historique horodaté des transitions de statut."""

    __tablename__ = "order_status_history"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    order_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("orders.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    previous_status: Mapped[OrderStatus | None] = mapped_column(
        SQLEnum(OrderStatus, name="order_status"), nullable=True
    )
    new_status: Mapped[OrderStatus] = mapped_column(
        SQLEnum(OrderStatus, name="order_status"), nullable=False
    )
    comment: Mapped[str | None] = mapped_column(Text, nullable=True)
    changed_by_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )

    order: Mapped["Order"] = relationship("Order", back_populates="status_history")
