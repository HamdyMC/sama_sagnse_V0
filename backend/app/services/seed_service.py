import logging
from decimal import Decimal

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.catalog import Category, Product, ProductImage
from app.models.delivery import DeliveryZone
from app.models.enums import FabricUnit, ImageAspectType

logger = logging.getLogger("sama_sagnse.seed")


async def seed_initial_catalog_and_zones(session: AsyncSession) -> None:
    """
    Insère les catégories, zones de livraison au Sénégal et tissus de référence
    si la base est vide (premier déploiement).
    """
    zones_count = (
        await session.execute(select(func.count(DeliveryZone.id)))
    ).scalar_one()
    if zones_count == 0:
        zones = [
            DeliveryZone(
                name="Dakar Centre & Plateau",
                slug="dakar-centre",
                areas_covered="Plateau, Médina, Fann, Point E, Mermoz, Sacré-Cœur, Almadies, Ngor, Ouakam, Yoff",
                fee_fcfa=1500,
                estimated_delay="24h",
                display_order=1,
            ),
            DeliveryZone(
                name="Dakar Banlieue Proche",
                slug="dakar-banlieue",
                areas_covered="Parcelles Assainies, Grand Yoff, Pikine, Guédiawaye, Thiaroye, Keur Massar",
                fee_fcfa=2000,
                estimated_delay="24h à 48h",
                display_order=2,
            ),
            DeliveryZone(
                name="Rufisque & Diamniadio",
                slug="rufisque-diamniadio",
                areas_covered="Rufisque, Bargny, Diamniadio, Sangalkam",
                fee_fcfa=2500,
                estimated_delay="24h à 48h",
                display_order=3,
            ),
            DeliveryZone(
                name="Thiès & Petite Côte",
                slug="thies-petite-cote",
                areas_covered="Thiès, Mbour, Saly, Somone, Popenguine",
                fee_fcfa=3500,
                estimated_delay="48h",
                display_order=4,
            ),
            DeliveryZone(
                name="Autres Régions du Sénégal",
                slug="autres-regions-senegal",
                areas_covered="Saint-Louis, Touba, Diourbel, Kaolack, Ziguinchor, Tambacounda",
                fee_fcfa=5000,
                estimated_delay="48h à 72h",
                display_order=5,
            ),
        ]
        session.add_all(zones)
        await session.flush()

    cat_count = (await session.execute(select(func.count(Category.id)))).scalar_one()
    if cat_count > 0:
        await session.commit()
        return

    categories = {
        "bazin": Category(
            name="Bazin Riche",
            slug="bazin-riche",
            description="Bazins damassés première qualité aux reflets profonds pour cérémonies et fêtes.",
            display_order=1,
        ),
        "soie": Category(
            name="Soie & Mousseline",
            slug="soie-et-mousseline",
            description="Étoffes fluides, aériennes et lumineuses au tombé impeccable.",
            display_order=2,
        ),
        "wax": Category(
            name="Wax & Imprimés Prestige",
            slug="wax-prestige",
            description="Cotons imprimés haut de gamme vendus au coupon authentique de 6 yards.",
            display_order=3,
        ),
        "dentelle": Category(
            name="Dentelle & Guipure",
            slug="dentelle-et-guipure",
            description="Broderies fines, guipures travaillées et tulles perlés.",
            display_order=4,
        ),
        "lin": Category(
            name="Lin & Coton Naturel",
            slug="lin-et-coton",
            description="Fibres naturelles respirantes pour une élégance sobre au quotidien.",
            display_order=5,
        ),
    }
    session.add_all(categories.values())
    await session.flush()

    sample_products = [
        Product(
            category_id=categories["bazin"].id,
            sku="SS-BAZ-001",
            name="Bazin Riche Gagny Lah — Or Impérial",
            slug="bazin-riche-gagny-lah-or-imperial",
            short_description="Bazin riche 100% coton damassé grand teint, éclat satiné exceptionnel.",
            description=(
                "Véritable Bazin Riche première qualité sélectionné pour la finesse de son damassé "
                "et sa tenue majestueuse. Idéal pour grand boubou, taille basse ou ensemble cérémonie."
            ),
            material="100% Coton Damassé Grand Teint",
            width_cm=140,
            origin="Allemagne / Teinture artisanale Dakar",
            price_fcfa=7500,
            compare_at_fcfa=9000,
            selling_unit=FabricUnit.METER,
            unit_label="mètre",
            min_order_qty=Decimal("2.00"),
            qty_step=Decimal("0.50"),
            stock_quantity=Decimal("45.00"),
            low_stock_threshold=Decimal("8.00"),
            is_new_arrival=False,
            is_featured=True,
            images=[
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1584917865442-de89df76afd3?auto=format&fit=crop&w=900&q=80",
                    alt_text="Bazin Riche Or Impérial — Tombé 4:5",
                    aspect_type=ImageAspectType.WORN_4_5,
                    is_primary=True,
                    display_order=0,
                ),
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1528459801416-a9e53bbf4e17?auto=format&fit=crop&w=900&q=80",
                    alt_text="Bazin Riche Or Impérial — Texture Damassée 1:1",
                    aspect_type=ImageAspectType.TEXTURE_1_1,
                    is_primary=False,
                    display_order=1,
                ),
            ],
        ),
        Product(
            category_id=categories["soie"].id,
            sku="SS-SOI-002",
            name="Crêpe de Soie Terracotta Velours",
            slug="crepe-de-soie-terracotta-velours",
            short_description="Soie fluide au toucher velouté, nuance terracotta profonde et lumineuse.",
            description=(
                "Un crêpe de soie aérien offrant un drapé fluide et une douceur incomparable sur la peau. "
                "Sa teinte Terracotta Velours sublime toutes les carnations."
            ),
            material="Soie naturelle & Crêpe",
            width_cm=145,
            origin="Italie",
            price_fcfa=9500,
            selling_unit=FabricUnit.METER,
            unit_label="mètre",
            min_order_qty=Decimal("1.50"),
            qty_step=Decimal("0.50"),
            stock_quantity=Decimal("28.50"),
            low_stock_threshold=Decimal("6.00"),
            is_new_arrival=True,
            is_featured=True,
            images=[
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1620799140408-edc6dcb6d633?auto=format&fit=crop&w=900&q=80",
                    alt_text="Crêpe de Soie Terracotta — Tombé 4:5",
                    aspect_type=ImageAspectType.WORN_4_5,
                    is_primary=True,
                    display_order=0,
                ),
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1558769132-cb1aea458c5e?auto=format&fit=crop&w=900&q=80",
                    alt_text="Crêpe de Soie Terracotta — Zoom trame 1:1",
                    aspect_type=ImageAspectType.TEXTURE_1_1,
                    is_primary=False,
                    display_order=1,
                ),
            ],
        ),
        Product(
            category_id=categories["wax"].id,
            sku="SS-WAX-003",
            name="Wax Hollandais Prestige — Édition Saint-Louis",
            slug="wax-hollandais-prestige-saint-louis",
            short_description="Coupon complet 6 yards (5,48 m) en coton peigné haute densité.",
            description=(
                "Imprimé Wax Prestige aux motifs géométriques intemporels rehaussés de filets dorés. "
                "Vendu en coupon intégral de 6 yards pour ensemble complet ou robe longue."
            ),
            material="100% Coton Peigné Cire",
            width_cm=120,
            origin="Pays-Bas",
            price_fcfa=32000,
            compare_at_fcfa=36000,
            selling_unit=FabricUnit.COUPON,
            unit_label="coupon (6 yards)",
            min_order_qty=Decimal("1.00"),
            qty_step=Decimal("1.00"),
            stock_quantity=Decimal("14.00"),
            low_stock_threshold=Decimal("4.00"),
            is_new_arrival=True,
            is_featured=True,
            images=[
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1590735213920-68192a487bc2?auto=format&fit=crop&w=900&q=80",
                    alt_text="Wax Prestige Saint-Louis — Vue 4:5",
                    aspect_type=ImageAspectType.WORN_4_5,
                    is_primary=True,
                    display_order=0,
                ),
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1579783902614-a3fb3927b6a5?auto=format&fit=crop&w=900&q=80",
                    alt_text="Wax Prestige Saint-Louis — Zoom motif 1:1",
                    aspect_type=ImageAspectType.TEXTURE_1_1,
                    is_primary=False,
                    display_order=1,
                ),
            ],
        ),
        Product(
            category_id=categories["dentelle"].id,
            sku="SS-DEN-004",
            name="Guipure Royale Brodée Ivoire & Or",
            slug="guipure-royale-brodee-ivoire-or",
            short_description="Guipure finement ajourée aux arabesques florales pour grandes cérémonies.",
            description=(
                "Dentelle guipure de haute facture aux finitions festonnées des deux lisières. "
                "Parfaite pour les mariages, baptêmes (Ngente) et tenues d'apparat."
            ),
            material="Coton mercerisé & fil doré",
            width_cm=130,
            origin="Suisse / Autriche",
            price_fcfa=14500,
            selling_unit=FabricUnit.METER,
            unit_label="mètre",
            min_order_qty=Decimal("2.00"),
            qty_step=Decimal("0.50"),
            stock_quantity=Decimal("4.50"),
            low_stock_threshold=Decimal("5.00"),
            is_new_arrival=False,
            is_featured=True,
            images=[
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1606760227091-3dd870d97f1d?auto=format&fit=crop&w=900&q=80",
                    alt_text="Guipure Royale Ivoire — Vue 4:5",
                    aspect_type=ImageAspectType.WORN_4_5,
                    is_primary=True,
                    display_order=0,
                ),
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1582738411706-bfc8e691d1c2?auto=format&fit=crop&w=900&q=80",
                    alt_text="Guipure Royale Ivoire — Détail broderie 1:1",
                    aspect_type=ImageAspectType.TEXTURE_1_1,
                    is_primary=False,
                    display_order=1,
                ),
            ],
        ),
        Product(
            category_id=categories["lin"].id,
            sku="SS-LIN-005",
            name="Lin Lavé Pur — Sable de Gorée",
            slug="lin-lave-pur-sable-de-goree",
            short_description="Lin naturel thermorégulateur, froissé noble et fraîcheur absolue.",
            description=(
                "Tissu en lin pur pré-lavé pour un toucher souple dès la première coupe. "
                "Idéal sous le climat sénégalais pour tuniques chic, chemises et ensembles épurés."
            ),
            material="100% Lin Européen Lavé",
            width_cm=150,
            origin="France",
            price_fcfa=6500,
            selling_unit=FabricUnit.METER,
            unit_label="mètre",
            min_order_qty=Decimal("1.50"),
            qty_step=Decimal("0.50"),
            stock_quantity=Decimal("36.00"),
            low_stock_threshold=Decimal("6.00"),
            is_new_arrival=True,
            is_featured=False,
            images=[
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1594633312681-425c7b97ccd1?auto=format&fit=crop&w=900&q=80",
                    alt_text="Lin Lavé Sable de Gorée — Vue 4:5",
                    aspect_type=ImageAspectType.WORN_4_5,
                    is_primary=True,
                    display_order=0,
                ),
                ProductImage(
                    image_url="https://images.unsplash.com/photo-1524292332709-b33366a7f165?auto=format&fit=crop&w=900&q=80",
                    alt_text="Lin Lavé Sable de Gorée — Trame 1:1",
                    aspect_type=ImageAspectType.TEXTURE_1_1,
                    is_primary=False,
                    display_order=1,
                ),
            ],
        ),
    ]
    session.add_all(sample_products)
    await session.commit()
    logger.info("Catalogue initial Sama Sagnsé (%d tissus) initialisé.", len(sample_products))
