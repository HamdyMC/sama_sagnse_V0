import hashlib
import hmac
import secrets
from typing import Any

import httpx
from fastapi import HTTPException, status

from app.core.config import settings
from app.models.order import Order


class PayDunyaService:
    """
    Client asynchrone PayDunya (Wave, Orange Money, Free Money, Carte Bancaire).
    Basculable sans modification de code entre `sandbox` et `live` via `.env`.
    En environnement `development` + `sandbox` sans clés renseignées, bascule sur
    un jeton de simulation locale permettant de tester le tunnel de bout en bout.
    """

    def __init__(self) -> None:
        self.mode = settings.PAYDUNYA_MODE
        self.base_url = settings.paydunya_base_url
        self.master_key = settings.PAYDUNYA_MASTER_KEY
        self.private_key = settings.PAYDUNYA_PRIVATE_KEY
        self.public_key = settings.PAYDUNYA_PUBLIC_KEY
        self.token = settings.PAYDUNYA_TOKEN

    @property
    def is_local_sandbox_simulation(self) -> bool:
        placeholder_keys = {"", "your_paydunya_master_key"}
        return (
            settings.ENVIRONMENT != "production"
            and self.mode == "sandbox"
            and self.master_key.strip() in placeholder_keys
        )

    def _build_headers(self) -> dict[str, str]:
        if not all([self.master_key, self.private_key, self.token]):
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=(
                    "Clés API PayDunya non configurées. "
                    "Veuillez renseigner PAYDUNYA_MASTER_KEY, PAYDUNYA_PRIVATE_KEY et PAYDUNYA_TOKEN dans .env."
                ),
            )
        return {
            "Content-Type": "application/json",
            "PAYDUNYA-MASTER-KEY": self.master_key,
            "PAYDUNYA-PRIVATE-KEY": self.private_key,
            "PAYDUNYA-PUBLIC-KEY": self.public_key,
            "PAYDUNYA-TOKEN": self.token,
        }

    async def create_checkout_invoice(self, order: Order) -> dict[str, Any]:
        """Crée une facture PayDunya Checkout (PAR) et retourne le token + l'URL de redirection."""
        if self.is_local_sandbox_simulation:
            sim_token = f"sim_sandbox_{secrets.token_hex(8)}"
            sim_url = (
                f"{settings.FRONTEND_BASE_URL}/paiement/sandbox"
                f"?token={sim_token}&order={order.order_number}"
            )
            return {
                "invoice_token": sim_token,
                "checkout_url": sim_url,
                "raw": {"simulated": True, "token": sim_token},
            }

        items_payload: dict[str, dict[str, Any]] = {}
        for idx, item in enumerate(order.items):
            items_payload[f"item_{idx}"] = {
                "name": f"{item.product_name} ({item.quantity} {item.unit_label})",
                "quantity": 1,
                "unit_price": item.line_total_fcfa,
                "total_price": item.line_total_fcfa,
                "description": f"Réf. {item.product_sku}",
            }

        if order.delivery_fee_fcfa > 0:
            items_payload["delivery_fee"] = {
                "name": f"Livraison — {order.delivery_zone_name}",
                "quantity": 1,
                "unit_price": order.delivery_fee_fcfa,
                "total_price": order.delivery_fee_fcfa,
                "description": order.delivery_address[:120],
            }

        return_url = (
            f"{settings.PAYDUNYA_RETURN_URL}"
            f"?order={order.order_number}"
        )

        payload: dict[str, Any] = {
            "invoice": {
                "items": items_payload,
                "total_amount": order.total_fcfa,
                "description": (
                    f"Commande Sama Sagnsé {order.order_number} — "
                    f"{order.customer_full_name}"
                ),
            },
            "store": {
                "name": settings.PAYDUNYA_STORE_NAME,
                "tagline": settings.PAYDUNYA_STORE_TAGLINE,
                "phone": settings.PAYDUNYA_STORE_PHONE,
                "postal_address": settings.PAYDUNYA_STORE_POSTAL_ADDRESS,
                "website_url": settings.PAYDUNYA_STORE_WEBSITE_URL,
                "logo_url": settings.PAYDUNYA_STORE_LOGO_URL,
            },
            "actions": {
                "cancel_url": settings.PAYDUNYA_CANCEL_URL,
                "return_url": return_url,
                "callback_url": settings.PAYDUNYA_CALLBACK_IPN_URL,
            },
            "custom_data": {
                "order_id": str(order.id),
                "order_number": order.order_number,
                "customer_phone": order.customer_phone,
            },
        }

        async with httpx.AsyncClient(timeout=20.0) as client:
            response = await client.post(
                f"{self.base_url}/checkout-invoice/create",
                json=payload,
                headers=self._build_headers(),
            )

        if response.status_code >= 400:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Erreur passerelle PayDunya (HTTP {response.status_code}).",
            )

        data: dict[str, Any] = response.json()
        if str(data.get("response_code")) != "00":
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=data.get(
                    "response_text",
                    "Impossible d'initialiser la facture PayDunya.",
                ),
            )

        return {
            "invoice_token": data["token"],
            "checkout_url": data["response_text"],
            "raw": data,
        }

    def verify_ipn_hash(self, received_hash: str | None) -> bool:
        """
        Vérifie l'authenticité du Webhook IPN PayDunya.
        Conformément à la spécification PayDunya, `data[hash]` correspond au
        condensat SHA-512 de la clé principale (`PAYDUNYA_MASTER_KEY`).
        """
        if not received_hash or not self.master_key:
            return False
        expected_hash = hashlib.sha512(
            self.master_key.encode("utf-8")
        ).hexdigest()
        return hmac.compare_digest(
            expected_hash.lower(),
            received_hash.strip().lower(),
        )

    async def confirm_invoice(self, invoice_token: str) -> dict[str, Any]:
        """
        Double vérification serveur-à-serveur de l'état réel de la facture PayDunya.
        Protège contre toute falsification de payload IPN.
        """
        if self.is_local_sandbox_simulation and invoice_token.startswith("sim_sandbox_"):
            return {"status": "pending", "simulated": True}

        async with httpx.AsyncClient(timeout=15.0) as client:
            response = await client.get(
                f"{self.base_url}/checkout-invoice/confirm/{invoice_token}",
                headers=self._build_headers(),
            )

        if response.status_code >= 400:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=f"Impossible de vérifier la facture PayDunya ({response.status_code}).",
            )
        return response.json()


paydunya_service = PayDunyaService()
