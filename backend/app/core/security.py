import re
import uuid
from collections.abc import Callable
from datetime import datetime, timedelta, timezone

import bcrypt
import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.database import get_db
from app.models.enums import UserRole
from app.models.user import User

oauth2_scheme = OAuth2PasswordBearer(
    tokenUrl=f"{settings.API_V1_STR}/auth/login",
    scheme_name="UserJWT",
)


def normalize_phone(raw: str) -> str:
    """Normalise les numéros de téléphone sénégalais (ex: '77 123 45 67' -> '+221771234567')."""
    cleaned = re.sub(r"[\s.\-()]", "", (raw or "").strip())
    if re.fullmatch(r"[73]\d{8}", cleaned):
        return f"+221{cleaned}"
    if re.fullmatch(r"221\d{9}", cleaned):
        return f"+{cleaned}"
    return cleaned


def phone_matches(p1: str, p2: str) -> bool:
    """Compare deux téléphones sur la forme normalisée ou les 9 derniers chiffres."""
    n1, n2 = normalize_phone(p1), normalize_phone(p2)
    if n1 and n2 and n1 == n2:
        return True
    d1 = re.sub(r"\D", "", p1 or "")[-9:]
    d2 = re.sub(r"\D", "", p2 or "")[-9:]
    return bool(len(d1) == 9 and d1 == d2)


def hash_password(plain_password: str) -> str:
    salt = bcrypt.gensalt(rounds=12)
    return bcrypt.hashpw(plain_password.encode("utf-8"), salt).decode("utf-8")


def verify_password(plain_password: str, hashed_password: str) -> bool:
    try:
        return bcrypt.checkpw(
            plain_password.encode("utf-8"),
            hashed_password.encode("utf-8"),
        )
    except ValueError:
        return False


def create_access_token(
    subject: str,
    role: UserRole,
    expires_delta: timedelta | None = None,
) -> str:
    now = datetime.now(timezone.utc)
    expire = now + (
        expires_delta
        if expires_delta is not None
        else timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    )
    payload = {
        "sub": subject,
        "role": role.value,
        "iat": int(now.timestamp()),
        "exp": int(expire.timestamp()),
    }
    return jwt.encode(
        payload,
        settings.JWT_SECRET_KEY,
        algorithm=settings.JWT_ALGORITHM,
    )


async def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: AsyncSession = Depends(get_db),
) -> User:
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Jeton d'authentification invalide ou expiré.",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM],
        )
        sub: str | None = payload.get("sub")
        if not sub:
            raise credentials_exception
        user_id = uuid.UUID(sub)
    except (jwt.PyJWTError, ValueError) as exc:
        raise credentials_exception from exc

    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if user is None or not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Compte introuvable ou désactivé.",
        )
    return user


def require_roles(*allowed_roles: UserRole) -> Callable[..., User]:
    async def role_checker(current_user: User = Depends(get_current_user)) -> User:
        if current_user.role not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=(
                    "Droits insuffisants. Rôles autorisés : "
                    f"{', '.join(r.value for r in allowed_roles)}."
                ),
            )
        return current_user

    return role_checker


# Alias rétrocompatibilité
get_current_admin = get_current_user
