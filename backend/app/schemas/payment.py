import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field

from app.models.enums import PaymentStatus


class PaymentInitiateRequest(BaseModel):
    order_number: str = Field(..., min_length=5, max_length=32)


class PaymentInitiateResponse(BaseModel):
    payment_id: uuid.UUID
    order_number: str
    invoice_token: str
    checkout_url: str
    amount_fcfa: int
    currency: str = "XOF"
    environment_mode: str


class PaymentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    order_id: uuid.UUID
    provider: str
    environment_mode: str
    invoice_token: str | None
    transaction_ref: str | None
    payment_method: str | None
    amount_fcfa: int
    currency: str
    status: PaymentStatus
    checkout_url: str | None
    receipt_pdf_url: str | None
    customer_payer_phone: str | None
    ipn_hash_verified: bool
    confirmed_at: datetime | None
    created_at: datetime
    updated_at: datetime
