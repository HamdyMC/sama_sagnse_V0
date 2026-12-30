-- =============================================================================
-- SAMA SAGNSÉ — Schéma PostgreSQL 16 (Version 2 : Portail 3 Rôles, Auth Téléphone,
-- Géolocalisation OpenStreetMap, Livreur, Paiement Simulé & Stats Vues Produits)
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

DO $$ BEGIN
    CREATE TYPE user_role AS ENUM ('CLIENT', 'COURIER', 'ADMIN');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE fabric_unit AS ENUM ('METER', 'COUPON', 'YARD', 'PIECE');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE image_aspect_type AS ENUM ('WORN_4_5', 'TEXTURE_1_1', 'GALLERY');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE delivery_method AS ENUM ('PICKUP', 'HOME_DELIVERY');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE simulated_payment_method AS ENUM ('WAVE', 'MAXIT', 'CARD');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE order_status AS ENUM (
        'VALIDATED',    -- Validé (paiement simulé accepté, stock déduit)
        'IN_TRANSIT',   -- En cours d'expédition (course démarrée par le livreur)
        'COMPLETED',    -- Terminé (livré ou retiré en boutique)
        'CANCELLED'     -- Annulé (stock restauré)
    );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- -----------------------------------------------------------------------------
-- 1. UTILISATEURS (CLIENT, COURIER, ADMIN) — Login par téléphone, email optionnel
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    first_name        VARCHAR(100) NOT NULL,
    last_name         VARCHAR(100) NOT NULL,
    phone             VARCHAR(30) NOT NULL,
    email             VARCHAR(255),
    hashed_password   VARCHAR(255) NOT NULL,
    role              user_role NOT NULL DEFAULT 'CLIENT',
    special_admin_id  VARCHAR(64), -- Obligatoire pour les comptes ADMIN (ex: SAMA-ADMIN-2026)
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    last_login_at     TIMESTAMPTZ,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (phone, role)
);

CREATE INDEX IF NOT EXISTS idx_users_phone_role ON users(phone, role);
CREATE TRIGGER trg_users_updated_at BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- -----------------------------------------------------------------------------
-- 2. CATÉGORIES & PRODUITS (avec métrage min, stock max et compteur de vues)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS categories (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name          VARCHAR(120) NOT NULL UNIQUE,
    slug          VARCHAR(140) NOT NULL UNIQUE,
    description   TEXT,
    display_order INTEGER NOT NULL DEFAULT 0,
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS products (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id         UUID NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
    sku                 VARCHAR(64) NOT NULL UNIQUE,
    name                VARCHAR(200) NOT NULL,
    slug                VARCHAR(220) NOT NULL UNIQUE,
    short_description   VARCHAR(320),
    description         TEXT,
    material            VARCHAR(120),
    width_cm            INTEGER CHECK (width_cm IS NULL OR width_cm > 0),
    origin              VARCHAR(100),
    price_fcfa          INTEGER NOT NULL CHECK (price_fcfa > 0),
    compare_at_fcfa     INTEGER CHECK (compare_at_fcfa IS NULL OR compare_at_fcfa >= price_fcfa),
    selling_unit        fabric_unit NOT NULL DEFAULT 'METER',
    unit_label          VARCHAR(40) NOT NULL DEFAULT 'mètre',
    min_order_qty       NUMERIC(8, 2) NOT NULL DEFAULT 1.00 CHECK (min_order_qty > 0),
    qty_step            NUMERIC(8, 2) NOT NULL DEFAULT 0.50 CHECK (qty_step > 0),
    stock_quantity      NUMERIC(10, 2) NOT NULL DEFAULT 0.00 CHECK (stock_quantity >= 0),
    low_stock_threshold NUMERIC(10, 2) NOT NULL DEFAULT 5.00 CHECK (low_stock_threshold >= 0),
    views_count         INTEGER NOT NULL DEFAULT 0 CHECK (views_count >= 0),
    is_new_arrival      BOOLEAN NOT NULL DEFAULT FALSE,
    is_featured         BOOLEAN NOT NULL DEFAULT FALSE,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id);
CREATE INDEX IF NOT EXISTS idx_products_views ON products(views_count DESC);
CREATE TRIGGER trg_products_updated_at BEFORE UPDATE ON products
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE IF NOT EXISTS product_images (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id    UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    image_url     VARCHAR(500) NOT NULL,
    alt_text      VARCHAR(220),
    aspect_type   image_aspect_type NOT NULL DEFAULT 'WORN_4_5',
    is_primary    BOOLEAN NOT NULL DEFAULT FALSE,
    display_order INTEGER NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- -----------------------------------------------------------------------------
-- 3. ZONES DE LIVRAISON (Sénégal)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS delivery_zones (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name            VARCHAR(150) NOT NULL UNIQUE,
    slug            VARCHAR(160) NOT NULL UNIQUE,
    areas_covered   TEXT NOT NULL,
    fee_fcfa        INTEGER NOT NULL CHECK (fee_fcfa >= 0),
    estimated_delay VARCHAR(80) NOT NULL DEFAULT '24h à 48h',
    display_order   INTEGER NOT NULL DEFAULT 0,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- -----------------------------------------------------------------------------
-- 4. COMMANDES (OpenStreetMap, Livreur, Paiement Simulé & 4 Statuts Stricts)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS orders (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_number        VARCHAR(32) NOT NULL UNIQUE,
    user_id             UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    status              order_status NOT NULL DEFAULT 'VALIDATED',
    customer_first_name VARCHAR(100) NOT NULL,
    customer_last_name  VARCHAR(100) NOT NULL,
    customer_phone      VARCHAR(30) NOT NULL,
    customer_email      VARCHAR(255),
    delivery_method     delivery_method NOT NULL DEFAULT 'HOME_DELIVERY',
    delivery_zone_id    UUID REFERENCES delivery_zones(id) ON DELETE SET NULL,
    delivery_zone_name  VARCHAR(150) NOT NULL,
    delivery_address    TEXT NOT NULL,
    customer_lat        DOUBLE PRECISION,
    customer_lng        DOUBLE PRECISION,
    delivery_notes      TEXT,
    courier_id          UUID REFERENCES users(id) ON DELETE SET NULL,
    courier_name        VARCHAR(200),
    courier_phone       VARCHAR(30),
    courier_lat         DOUBLE PRECISION,
    courier_lng         DOUBLE PRECISION,
    payment_method      simulated_payment_method NOT NULL DEFAULT 'WAVE',
    payment_status      VARCHAR(40) NOT NULL DEFAULT 'SIMULATED_PAID',
    subtotal_fcfa       INTEGER NOT NULL CHECK (subtotal_fcfa > 0),
    delivery_fee_fcfa   INTEGER NOT NULL CHECK (delivery_fee_fcfa >= 0),
    total_fcfa          INTEGER NOT NULL CHECK (total_fcfa = subtotal_fcfa + delivery_fee_fcfa),
    stock_deducted      BOOLEAN NOT NULL DEFAULT TRUE,
    started_at          TIMESTAMPTZ,
    delivered_at        TIMESTAMPTZ,
    cancelled_at        TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_orders_user ON orders(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_courier ON orders(courier_id);
CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status);
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON orders
FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE IF NOT EXISTS order_items (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id        UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id      UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
    product_name    VARCHAR(200) NOT NULL,
    product_sku     VARCHAR(64) NOT NULL,
    unit_label      VARCHAR(40) NOT NULL,
    quantity        NUMERIC(8, 2) NOT NULL CHECK (quantity > 0),
    unit_price_fcfa INTEGER NOT NULL CHECK (unit_price_fcfa > 0),
    line_total_fcfa INTEGER NOT NULL CHECK (line_total_fcfa > 0),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS order_status_history (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id        UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    previous_status order_status,
    new_status      order_status NOT NULL,
    comment         TEXT,
    changed_by_id   UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
