from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import (
    create_access_token,
    get_current_user,
    hash_password,
    normalize_phone,
    phone_matches,
    verify_password,
)
from app.models.enums import UserRole
from app.models.user import User
from app.schemas.auth import LoginRequest, RegisterRequest, TokenResponse, UserOut

router = APIRouter(prefix="/auth", tags=["Authentification Téléphone (3 Rôles)"])


@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
async def register_user(
    payload: RegisterRequest,
    db: AsyncSession = Depends(get_db),
) -> TokenResponse:
    if payload.role not in {UserRole.CLIENT, UserRole.COURIER}:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="L'inscription directe est réservée aux clients et livreurs.",
        )

    normalized = normalize_phone(payload.phone)
    existing_users = (
        await db.execute(select(User).where(User.role == payload.role))
    ).scalars().all()
    if any(phone_matches(normalized, u.phone) for u in existing_users):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Un compte existe déjà avec ce numéro de téléphone pour cet espace.",
        )

    is_courier = payload.role == UserRole.COURIER
    new_user = User(
        first_name=payload.first_name.strip(),
        last_name=payload.last_name.strip(),
        phone=normalized,
        email=str(payload.email).lower().strip() if payload.email else None,
        hashed_password=hash_password(payload.password),
        role=payload.role,
        is_active=not is_courier,
    )
    db.add(new_user)
    await db.commit()
    await db.refresh(new_user)

    if is_courier:
        return TokenResponse(
            access_token=None,
            pending_activation=True,
            message=(
                "Votre inscription livreur est enregistrée. "
                "Un administrateur Sama Sagnsé doit activer votre compte avant votre première connexion."
            ),
            user=UserOut.model_validate(new_user),
        )

    token = create_access_token(subject=str(new_user.id), role=new_user.role)
    return TokenResponse(access_token=token, user=UserOut.model_validate(new_user))


@router.post("/login", response_model=TokenResponse)
async def login_user(
    payload: LoginRequest,
    db: AsyncSession = Depends(get_db),
) -> TokenResponse:
    stmt = select(User)
    if payload.role is not None:
        stmt = stmt.where(User.role == payload.role)
    candidates = (await db.execute(stmt)).scalars().all()
    user = next((u for u in candidates if phone_matches(payload.phone, u.phone)), None)

    if user is None or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Numéro de téléphone ou mot de passe incorrect.",
        )
    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Ce compte est en attente d'activation par l'administrateur Sama Sagnsé (ou désactivé).",
        )
    if user.role == UserRole.ADMIN:
        provided = (payload.special_admin_id or "").strip().upper()
        expected = (user.special_admin_id or "").strip().upper()
        if not provided or provided != expected:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Identifiant spécial Sama Sagnsé invalide.",
            )

    user.last_login_at = datetime.now(timezone.utc)
    await db.commit()
    await db.refresh(user)
    token = create_access_token(subject=str(user.id), role=user.role)
    return TokenResponse(access_token=token, user=UserOut.model_validate(user))


@router.get("/me", response_model=UserOut)
async def read_me(current_user: User = Depends(get_current_user)) -> User:
    return current_user
