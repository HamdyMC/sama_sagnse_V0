import os
import secrets
import uuid
from decimal import Decimal
from pathlib import Path

import aiofiles
from fastapi import (
    APIRouter,
    Depends,
    File,
    Form,
    HTTPException,
    Query,
    UploadFile,
    status,
)
from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.config import settings
from app.core.database import get_db
from app.core.security import require_roles
from app.models.catalog import Category, Product, ProductImage
from app.models.enums import AdminRole, ImageAspectType
from app.models.user import AdminUser
from app.schemas.catalog import (
    CatalogListResponse,
    CategoryCreate,
    CategoryOut,
    ProductCreate,
    ProductImageOut,
    ProductOut,
    ProductUpdate,
)

router = APIRouter(prefix="/catalog", tags=["Catalogue des Tissus & Stock"])

ALLOWED_IMAGE_TYPES = {"image/jpeg", "image/png", "image/webp"}


# ==============================================================================
# ROUTES PUBLIQUES (SITE WEB & APPLICATION MOBILE FLUTTER)
# ==============================================================================
@router.get(
    "/categories",
    response_model=list[CategoryOut],
    summary="Lister les catégories actives de tissus",
)
async def list_public_categories(
    db: AsyncSession = Depends(get_db),
) -> list[Category]:
    result = await db.execute(
        select(Category)
        .where(Category.is_active.is_(True))
        .order_by(Category.display_order.asc(), Category.name.asc())
    )
    return list(result.scalars().all())


@router.get(
    "/products",
    response_model=CatalogListResponse,
    summary="Grille catalogue des tissus (filtres catégorie, stock, recherche)",
)
async def list_public_products(
    category_slug: str | None = Query(default=None),
    in_stock_only: bool = Query(default=False),
    is_new_arrival: bool | None = Query(default=None),
    search: str | None = Query(default=None, max_length=100),
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=20, ge=1, le=60),
    db: AsyncSession = Depends(get_db),
) -> CatalogListResponse:
    stmt = (
        select(Product)
        .options(selectinload(Product.category), selectinload(Product.images))
        .where(Product.is_active.is_(True))
    )
    count_stmt = select(func.count(Product.id)).where(Product.is_active.is_(True))

    if category_slug:
        stmt = stmt.join(Product.category).where(Category.slug == category_slug)
        count_stmt = count_stmt.join(Product.category).where(
            Category.slug == category_slug
        )

    if in_stock_only:
        stmt = stmt.where(Product.stock_quantity >= Product.min_order_qty)
        count_stmt = count_stmt.where(Product.stock_quantity >= Product.min_order_qty)

    if is_new_arrival is not None:
        stmt = stmt.where(Product.is_new_arrival.is_(is_new_arrival))
        count_stmt = count_stmt.where(Product.is_new_arrival.is_(is_new_arrival))

    if search:
        pattern = f"%{search.strip()}%"
        condition = or_(
            Product.name.ilike(pattern),
            Product.short_description.ilike(pattern),
            Product.material.ilike(pattern),
        )
        stmt = stmt.where(condition)
        count_stmt = count_stmt.where(condition)

    total = (await db.execute(count_stmt)).scalar_one()
    result = await db.execute(
        stmt.order_by(Product.is_featured.desc(), Product.created_at.desc())
        .offset(skip)
        .limit(limit)
    )
    items = [ProductOut.model_validate(p) for p in result.scalars().all()]
    return CatalogListResponse(total=total, items=items)


@router.get(
    "/products/{slug}",
    response_model=ProductOut,
    summary="Fiche détail d'un tissu par son slug",
)
async def get_public_product_by_slug(
    slug: str,
    db: AsyncSession = Depends(get_db),
) -> Product:
    result = await db.execute(
        select(Product)
        .options(selectinload(Product.category), selectinload(Product.images))
        .where(Product.slug == slug, Product.is_active.is_(True))
    )
    product = result.scalar_one_or_none()
    if product is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Ce tissu est introuvable.",
        )
    return product


# ==============================================================================
# ROUTES ADMINISTRATION (CRUD PRODUITS, STOCK & UPLOAD PHOTOS 4:5 / 1:1)
# ==============================================================================
@router.post(
    "/admin/categories",
    response_model=CategoryOut,
    status_code=status.HTTP_201_CREATED,
    summary="[Admin] Créer une catégorie de tissus",
)
async def create_category(
    payload: CategoryCreate,
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER)),
) -> Category:
    existing = await db.execute(
        select(Category).where(
            or_(Category.slug == payload.slug, Category.name == payload.name)
        )
    )
    if existing.scalar_one_or_none() is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Une catégorie portant ce nom ou ce slug existe déjà.",
        )
    category = Category(**payload.model_dump())
    db.add(category)
    await db.commit()
    await db.refresh(category)
    return category


@router.get(
    "/admin/products",
    response_model=CatalogListResponse,
    summary="[Admin] Lister tous les tissus (actifs, brouillons et ruptures)",
)
async def list_admin_products(
    low_stock_only: bool = Query(default=False),
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=50, ge=1, le=100),
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(
        require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER, AdminRole.LOGISTICS)
    ),
) -> CatalogListResponse:
    stmt = select(Product).options(
        selectinload(Product.category), selectinload(Product.images)
    )
    count_stmt = select(func.count(Product.id))

    if low_stock_only:
        cond = Product.stock_quantity <= Product.low_stock_threshold
        stmt = stmt.where(cond)
        count_stmt = count_stmt.where(cond)

    total = (await db.execute(count_stmt)).scalar_one()
    result = await db.execute(
        stmt.order_by(Product.updated_at.desc()).offset(skip).limit(limit)
    )
    items = [ProductOut.model_validate(p) for p in result.scalars().all()]
    return CatalogListResponse(total=total, items=items)


@router.post(
    "/admin/products",
    response_model=ProductOut,
    status_code=status.HTTP_201_CREATED,
    summary="[Admin] Ajouter un nouveau tissu au catalogue",
)
async def create_product(
    payload: ProductCreate,
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER)),
) -> Product:
    existing = await db.execute(
        select(Product).where(
            or_(Product.slug == payload.slug, Product.sku == payload.sku)
        )
    )
    if existing.scalar_one_or_none() is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Un tissu avec ce SKU ou ce slug existe déjà.",
        )

    product_data = payload.model_dump(exclude={"images"})
    images = [ProductImage(**img.model_dump()) for img in payload.images]
    product = Product(**product_data, images=images)
    db.add(product)
    await db.commit()

    refreshed = await db.execute(
        select(Product)
        .options(selectinload(Product.category), selectinload(Product.images))
        .where(Product.id == product.id)
    )
    return refreshed.scalar_one()


@router.patch(
    "/admin/products/{product_id}",
    response_model=ProductOut,
    summary="[Admin] Modifier un tissu ou réapprovisionner son stock",
)
async def update_product(
    product_id: uuid.UUID,
    payload: ProductUpdate,
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER)),
) -> Product:
    result = await db.execute(
        select(Product)
        .options(selectinload(Product.category), selectinload(Product.images))
        .where(Product.id == product_id)
    )
    product = result.scalar_one_or_none()
    if product is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Tissu introuvable."
        )

    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(product, field, value)

    await db.commit()
    await db.refresh(product)
    return product


@router.delete(
    "/admin/products/{product_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="[Admin] Archiver/désactiver un tissu",
)
async def archive_product(
    product_id: uuid.UUID,
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER)),
) -> None:
    result = await db.execute(select(Product).where(Product.id == product_id))
    product = result.scalar_one_or_none()
    if product is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Tissu introuvable."
        )
    product.is_active = False
    product.stock_quantity = Decimal("0.00")
    await db.commit()


@router.post(
    "/admin/products/{product_id}/images",
    response_model=ProductImageOut,
    status_code=status.HTTP_201_CREATED,
    summary="[Admin] Uploader une photo de tissu (Ratio 4:5 porté ou Zoom 1:1 texture)",
)
async def upload_product_image(
    product_id: uuid.UUID,
    file: UploadFile = File(...),
    aspect_type: ImageAspectType = Form(default=ImageAspectType.WORN_4_5),
    is_primary: bool = Form(default=False),
    alt_text: str | None = Form(default=None),
    display_order: int = Form(default=0),
    db: AsyncSession = Depends(get_db),
    _: AdminUser = Depends(require_roles(AdminRole.SUPER_ADMIN, AdminRole.MANAGER)),
) -> ProductImage:
    if file.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail="Format d'image non supporté (JPEG, PNG ou WebP uniquement).",
        )

    result = await db.execute(select(Product).where(Product.id == product_id))
    product = result.scalar_one_or_none()
    if product is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Tissu introuvable."
        )

    content = await file.read()
    max_bytes = settings.MAX_UPLOAD_SIZE_MB * 1024 * 1024
    if len(content) > max_bytes:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"L'image dépasse la limite autorisée ({settings.MAX_UPLOAD_SIZE_MB} Mo).",
        )

    ext = Path(file.filename or "image.jpg").suffix.lower() or ".jpg"
    filename = f"{product.slug}-{secrets.token_hex(6)}{ext}"
    products_dir = Path(settings.UPLOAD_DIR) / "products"
    os.makedirs(products_dir, exist_ok=True)
    file_path = products_dir / filename

    async with aiofiles.open(file_path, "wb") as out_file:
        await out_file.write(content)

    image = ProductImage(
        product_id=product.id,
        image_url=f"/uploads/products/{filename}",
        alt_text=alt_text or product.name,
        aspect_type=aspect_type,
        is_primary=is_primary,
        display_order=display_order,
    )
    db.add(image)
    await db.commit()
    await db.refresh(image)
    return image
