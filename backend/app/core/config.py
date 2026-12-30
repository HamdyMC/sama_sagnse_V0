from functools import lru_cache
from typing import Literal

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Configuration centralisée Sama Sagnsé (12-Factor App via .env)."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore",
    )

    # --- Application ---
    PROJECT_NAME: str = "Sama Sagnsé API"
    PROJECT_VERSION: str = "1.0.0"
    ENVIRONMENT: Literal["development", "staging", "production"] = "development"
    API_V1_STR: str = "/api/v1"
    FRONTEND_BASE_URL: str = "http://localhost:5173"
    BACKEND_PUBLIC_URL: str = "http://localhost:8000"
    CORS_ORIGINS: list[str] = ["http://localhost:5173", "http://localhost:3000"]

    # --- Base de données PostgreSQL ---
    DATABASE_URL: str = (
        "postgresql+asyncpg://samasagnse:ChangeMe_StrongPassword_2026!@localhost:5432/samasagnse_db"
    )

    # --- Authentification JWT / Portail 3 Rôles ---
    JWT_SECRET_KEY: str = "CHANGE_ME_IN_PRODUCTION_WITH_32_BYTES_HEX_SECRET"
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 1440
    ADMIN_SPECIAL_ID: str = "SAMA-ADMIN-2026"
    FIRST_ADMIN_FIRST_NAME: str = "Aminata"
    FIRST_ADMIN_LAST_NAME: str = "Sow"
    FIRST_ADMIN_PHONE: str = "+221770000000"
    FIRST_ADMIN_PASSWORD: str = "admin1234"
    FIRST_SUPERADMIN_EMAIL: str = "admin@samasagnse.sn"

    # --- Médias / Photos Tissus ---
    UPLOAD_DIR: str = "./uploads"
    MAX_UPLOAD_SIZE_MB: int = 8

    # --- Intégration PayDunya (Sandbox / Production) ---
    PAYDUNYA_MODE: Literal["sandbox", "live"] = "sandbox"
    PAYDUNYA_MASTER_KEY: str = ""
    PAYDUNYA_PRIVATE_KEY: str = ""
    PAYDUNYA_PUBLIC_KEY: str = ""
    PAYDUNYA_TOKEN: str = ""
    PAYDUNYA_STORE_NAME: str = "Sama Sagnsé"
    PAYDUNYA_STORE_TAGLINE: str = "L'élégance du tissu au Sénégal"
    PAYDUNYA_STORE_PHONE: str = "+221770000000"
    PAYDUNYA_STORE_POSTAL_ADDRESS: str = "Dakar, Sénégal"
    PAYDUNYA_STORE_WEBSITE_URL: str = "https://samasagnse.sn"
    PAYDUNYA_STORE_LOGO_URL: str = "https://samasagnse.sn/logo-entrelacs-s.svg"
    PAYDUNYA_CALLBACK_IPN_URL: str = "http://localhost:8000/api/v1/payments/paydunya/ipn"
    PAYDUNYA_RETURN_URL: str = "http://localhost:5173/suivi"
    PAYDUNYA_CANCEL_URL: str = "http://localhost:5173/panier?payment=cancelled"

    @property
    def paydunya_base_url(self) -> str:
        if self.PAYDUNYA_MODE == "live":
            return "https://app.paydunya.com/api/v1"
        return "https://app.paydunya.com/sandbox-api/v1"

    @field_validator("CORS_ORIGINS", mode="before")
    @classmethod
    def parse_cors_origins(cls, value: str | list[str]) -> list[str]:
        if isinstance(value, str) and not value.startswith("["):
            return [origin.strip() for origin in value.split(",") if origin.strip()]
        return value  # type: ignore[return-value]


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
