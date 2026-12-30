import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class DeliveryZoneCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=150)
    slug: str = Field(..., min_length=2, max_length=160, pattern=r"^[a-z0-9-]+$")
    areas_covered: str = Field(..., min_length=3)
    fee_fcfa: int = Field(..., ge=0, description="Tarif de livraison en FCFA")
    estimated_delay: str = Field(default="24h à 48h", max_length=80)
    display_order: int = 0
    is_active: bool = True


class DeliveryZoneUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=150)
    areas_covered: str | None = None
    fee_fcfa: int | None = Field(default=None, ge=0)
    estimated_delay: str | None = Field(default=None, max_length=80)
    display_order: int | None = None
    is_active: bool | None = None


class DeliveryZoneOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    slug: str
    areas_covered: str
    fee_fcfa: int
    estimated_delay: str
    display_order: int
    is_active: bool
    updated_at: datetime
