import uuid
from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field

from app.models.enums import FabricUnit, ImageAspectType


class CategoryCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=120)
    slug: str = Field(..., min_length=2, max_length=140, pattern=r"^[a-z0-9-]+$")
    description: str | None = None
    display_order: int = 0
    is_active: bool = True


class CategoryUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    description: str | None = None
    display_order: int | None = None
    is_active: bool | None = None


class CategoryOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    slug: str
    description: str | None
    display_order: int
    is_active: bool


class ProductImageCreate(BaseModel):
    image_url: str = Field(..., max_length=500)
    alt_text: str | None = Field(default=None, max_length=220)
    aspect_type: ImageAspectType = ImageAspectType.WORN_4_5
    is_primary: bool = False
    display_order: int = 0


class ProductImageOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    image_url: str
    alt_text: str | None
    aspect_type: ImageAspectType
    is_primary: bool
    display_order: int


class ProductCreate(BaseModel):
    category_id: uuid.UUID
    sku: str = Field(..., min_length=2, max_length=64)
    name: str = Field(..., min_length=2, max_length=200)
    slug: str = Field(..., min_length=2, max_length=220, pattern=r"^[a-z0-9-]+$")
    short_description: str | None = Field(default=None, max_length=320)
    description: str | None = None
    material: str | None = Field(default=None, max_length=120)
    width_cm: int | None = Field(default=None, gt=0)
    origin: str | None = Field(default=None, max_length=100)
    price_fcfa: int = Field(..., gt=0, description="Prix unitaire en FCFA")
    compare_at_fcfa: int | None = Field(default=None, gt=0)
    selling_unit: FabricUnit = FabricUnit.METER
    unit_label: str = Field(default="mètre", max_length=40)
    min_order_qty: Decimal = Field(default=Decimal("1.00"), gt=Decimal("0"))
    qty_step: Decimal = Field(default=Decimal("1.00"), gt=Decimal("0"))
    stock_quantity: Decimal = Field(default=Decimal("0.00"), ge=Decimal("0"))
    low_stock_threshold: Decimal = Field(default=Decimal("5.00"), ge=Decimal("0"))
    is_new_arrival: bool = False
    is_featured: bool = False
    is_active: bool = True
    images: list[ProductImageCreate] = Field(default_factory=list)


class ProductUpdate(BaseModel):
    category_id: uuid.UUID | None = None
    name: str | None = Field(default=None, min_length=2, max_length=200)
    short_description: str | None = Field(default=None, max_length=320)
    description: str | None = None
    material: str | None = None
    width_cm: int | None = Field(default=None, gt=0)
    origin: str | None = None
    price_fcfa: int | None = Field(default=None, gt=0)
    compare_at_fcfa: int | None = None
    selling_unit: FabricUnit | None = None
    unit_label: str | None = None
    min_order_qty: Decimal | None = Field(default=None, gt=Decimal("0"))
    qty_step: Decimal | None = Field(default=None, gt=Decimal("0"))
    stock_quantity: Decimal | None = Field(default=None, ge=Decimal("0"))
    low_stock_threshold: Decimal | None = Field(default=None, ge=Decimal("0"))
    is_new_arrival: bool | None = None
    is_featured: bool | None = None
    is_active: bool | None = None


class ProductOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    category_id: uuid.UUID
    category: CategoryOut | None = None
    sku: str
    name: str
    slug: str
    short_description: str | None
    description: str | None
    material: str | None
    width_cm: int | None
    origin: str | None
    price_fcfa: int
    compare_at_fcfa: int | None
    selling_unit: FabricUnit
    unit_label: str
    min_order_qty: Decimal
    qty_step: Decimal
    stock_quantity: Decimal
    low_stock_threshold: Decimal
    views_count: int = 0
    in_stock: bool
    is_low_stock: bool
    is_new_arrival: bool
    is_featured: bool
    is_active: bool
    images: list[ProductImageOut] = Field(default_factory=list)
    created_at: datetime
    updated_at: datetime


class CatalogListResponse(BaseModel):
    total: int
    items: list[ProductOut]
