import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field

from app.models.enums import UserRole


class RegisterRequest(BaseModel):
    first_name: str = Field(..., min_length=2, max_length=100)
    last_name: str = Field(..., min_length=2, max_length=100)
    phone: str = Field(..., min_length=9, max_length=30)
    password: str = Field(..., min_length=4, max_length=128)
    email: EmailStr | None = None
    role: UserRole = UserRole.CLIENT


class LoginRequest(BaseModel):
    phone: str = Field(..., min_length=7, max_length=30)
    password: str = Field(..., min_length=4)
    role: UserRole | None = None
    special_admin_id: str | None = Field(default=None, max_length=64)


class AdminCreateUserRequest(BaseModel):
    first_name: str = Field(..., min_length=2, max_length=100)
    last_name: str = Field(..., min_length=2, max_length=100)
    phone: str = Field(..., min_length=9, max_length=30)
    password: str = Field(..., min_length=4, max_length=128)
    email: EmailStr | None = None
    role: UserRole = UserRole.COURIER
    special_admin_id: str | None = None


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    first_name: str
    last_name: str
    full_name: str
    phone: str
    email: str | None
    role: UserRole
    special_admin_id: str | None
    is_active: bool
    last_login_at: datetime | None
    created_at: datetime


class TokenResponse(BaseModel):
    access_token: str | None = None
    token_type: str = "bearer"
    pending_activation: bool = False
    message: str | None = None
    user: UserOut
