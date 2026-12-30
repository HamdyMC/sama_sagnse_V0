import re
import uuid
from datetime import datetime
from decimal import Decimal

from pydantic import (
    BaseModel,
    ConfigDict,
    EmailStr,
    Field,
    computed_field,
    field_validator,
)

from app.models.enums import OrderStatus

SENEGAL_PHONE_REGEX = re.compile(
    r"^(\+?221)?[\s.-]?(7[05678]|3[03])[\s.-]?\d{3}[\s.-]?\d{2}[\s.-]?\d{2}$"
)


class OrderItemCreate(BaseModel):
    product_id: uuid.UUID
    quantity: Decimal = Field(
        ..., gt=Decimal("0"), description="Quantité ou métrage souhaité"
    )


class OrderCreate(BaseModel):
    customer_full_name: str = Field(..., min_length=2, max_length=160)
    customer_phone: str = Field(..., min_length=9, max_length=30)
    customer_email: EmailStr | None = None
    delivery_zone_id: uuid.UUID
    delivery_address: str = Field(..., min_length=5, max_length=600)
    delivery_notes: str | None = Field(default=None, max_length=500)
    items: list[OrderItemCreate] = Field(..., min_length=1)

    @field_validator("customer_phone")
    @classmethod
    def normalize_phone(cls, value: str) -> str:
        cleaned = re.sub(r"[\s.-]", "", value.strip())
        if not SENEGAL_PHONE_REGEX.match(value.strip()) and not re.match(
            r"^\+?\d{8,15}$", cleaned
        ):
            raise ValueError(
                "Numéro de téléphone invalide (ex: +221 77 123 45 67)."
            )
        if len(cleaned) == 9 and cleaned[0] in {"7", "3"}:
            return f"+221{cleaned}"
        if cleaned.startswith("221") and len(cleaned) == 12:
            return f"+{cleaned}"
        return cleaned


class OrderStatusUpdate(BaseModel):
    status: OrderStatus
    comment: str | None = Field(default=None, max_length=500)
    courier_name: str | None = Field(default=None, max_length=120)
    courier_phone: str | None = Field(default=None, max_length=30)
    delivery_tracking_note: str | None = Field(default=None, max_length=500)


class OrderItemOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    product_id: uuid.UUID
    product_name: str
    product_sku: str
    unit_label: str
    quantity: Decimal
    unit_price_fcfa: int
    line_total_fcfa: int


class OrderStatusHistoryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    previous_status: OrderStatus | None
    new_status: OrderStatus
    comment: str | None
    created_at: datetime

    @computed_field  # type: ignore[prop-decorator]
    @property
    def new_status_label(self) -> str:
        return self.new_status.label_fr


class OrderOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    order_number: str
    status: OrderStatus
    customer_full_name: str
    customer_phone: str
    customer_email: str | None
    delivery_zone_id: uuid.UUID
    delivery_zone_name: str
    delivery_address: str
    delivery_notes: str | None
    courier_name: str | None
    courier_phone: str | None
    delivery_tracking_note: str | None
    subtotal_fcfa: int
    delivery_fee_fcfa: int
    total_fcfa: int
    stock_deducted: bool
    paid_at: datetime | None
    in_preparation_at: datetime | None
    shipped_at: datetime | None
    delivered_at: datetime | None
    cancelled_at: datetime | None
    created_at: datetime
    updated_at: datetime
    items: list[OrderItemOut] = Field(default_factory=list)
    status_history: list[OrderStatusHistoryOut] = Field(default_factory=list)

    @computed_field  # type: ignore[prop-decorator]
    @property
    def status_label(self) -> str:
        return self.status.label_fr


class OrderPublicTrackingOut(BaseModel):
    """Vue publique sécurisée pour la page 'Informations & Suivi de livraison'."""

    model_config = ConfigDict(from_attributes=True)

    order_number: str
    status: OrderStatus
    customer_full_name: str
    delivery_zone_name: str
    delivery_address: str
    courier_name: str | None
    courier_phone: str | None
    delivery_tracking_note: str | None
    subtotal_fcfa: int
    delivery_fee_fcfa: int
    total_fcfa: int
    paid_at: datetime | None
    in_preparation_at: datetime | None
    shipped_at: datetime | None
    delivered_at: datetime | None
    created_at: datetime
    items: list[OrderItemOut] = Field(default_factory=list)
    status_history: list[OrderStatusHistoryOut] = Field(default_factory=list)

    @computed_field  # type: ignore[prop-decorator]
    @property
    def status_label(self) -> str:
        return self.status.label_fr
