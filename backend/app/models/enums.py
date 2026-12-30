from enum import Enum


class UserRole(str, Enum):
    """Rôles du portail Sama Sagnsé (3 espaces dédiés)."""

    CLIENT = "CLIENT"    # Je veux acheter
    COURIER = "COURIER"  # Je suis livreur
    ADMIN = "ADMIN"      # Je travaille chez Sama Sagnsé (identifiant spécial requis)


# Alias rétrocompatibilité
AdminRole = UserRole


class FabricUnit(str, Enum):
    """Unités de vente des tissus."""

    METER = "METER"
    COUPON = "COUPON"
    YARD = "YARD"
    PIECE = "PIECE"


class ImageAspectType(str, Enum):
    """Ratios visuels imposés par la charte UI Sama Sagnsé."""

    WORN_4_5 = "WORN_4_5"
    TEXTURE_1_1 = "TEXTURE_1_1"
    GALLERY = "GALLERY"


class DeliveryMethod(str, Enum):
    """Modes de réception choisis par le client."""

    PICKUP = "PICKUP"                    # Venir récupérer en boutique (0 FCFA)
    HOME_DELIVERY = "HOME_DELIVERY"      # Être livré chez soi (localisation OpenStreetMap)
    TAILOR_DELIVERY = "TAILOR_DELIVERY"  # Livraison chez mon tailleur (atelier, texte sans GPS)


class SimulatedPaymentMethod(str, Enum):
    """Moyens de paiement simulés en attente de l'intégration live."""

    WAVE = "WAVE"
    MAXIT = "MAXIT"
    CARD = "CARD"


class OrderStatus(str, Enum):
    """Cycle de vie strict en 5 états Sama Sagnsé."""

    VALIDATED = "VALIDATED"    # Validé (paiement simulé confirmé, stock déduit)
    PREPARED = "PREPARED"      # Préparé par la boutique (annulation client bloquée)
    IN_TRANSIT = "IN_TRANSIT"  # En cours d'expédition (quand le livreur commence la course)
    COMPLETED = "COMPLETED"    # Terminé
    CANCELLED = "CANCELLED"    # Annulé

    @property
    def label_fr(self) -> str:
        labels = {
            OrderStatus.VALIDATED: "Validé",
            OrderStatus.PREPARED: "Préparé par la boutique",
            OrderStatus.IN_TRANSIT: "En cours d'expédition",
            OrderStatus.COMPLETED: "Terminé",
            OrderStatus.CANCELLED: "Annulé",
        }
        return labels[self]
