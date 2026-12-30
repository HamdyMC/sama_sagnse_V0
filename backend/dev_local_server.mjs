/**
 * SAMA SAGNSÉ — Serveur API REST Local v2 (Miroir exact du contrat FastAPI /api/v1)
 * - Portail 3 rôles : CLIENT, COURIER, ADMIN (connexion par numéro de téléphone, email optionnel)
 * - Connexion ADMIN protégée par identifiant spécial (ex: SAMA-ADMIN-2026) + téléphone + mot de passe
 * - 4 statuts commande stricts : VALIDATED, IN_TRANSIT, COMPLETED, CANCELLED
 * - Modes de livraison : PICKUP (retrait boutique 0 FCFA) | HOME_DELIVERY (OpenStreetMap lat/lng)
 * - Paiements simulés (sans PayDunya) : WAVE, MAXIT, CARD
 * - Statistiques globales + compteur de vues par produit (views_count) + CRUD complet stock & min_order_qty
 */
import http from "node:http";
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DB_FILE = path.join(__dirname, "local_dev_db.json");
const SCHEMA_VERSION = 5;
const PORT = Number(process.env.PORT || 8008);
const JWT_SECRET = process.env.JWT_SECRET_KEY || "sama_sagnse_local_jwt_secret_2026";
const DEFAULT_ADMIN_SPECIAL_ID = process.env.ADMIN_SPECIAL_ID || "SAMA-ADMIN-2026";

const STATUS_LABELS = {
  VALIDATED: "Validé",
  PREPARED: "Préparé par la boutique",
  IN_TRANSIT: "En cours d'expédition",
  COMPLETED: "Terminé",
  CANCELLED: "Annulé",
};

function computeEstimatedDeliveryDate(deliveryMethod, zone) {
  let days = 2;
  if (deliveryMethod === "PICKUP") {
    days = 1;
  } else {
    const delay = String(zone?.estimated_delay || "").toLowerCase();
    if (delay.includes("72")) days = 3;
    else if (delay.includes("48")) days = 2;
    else if (delay.includes("24")) days = 1;
  }
  const d = new Date(Date.now() + days * 24 * 3600 * 1000);
  return d.toISOString().slice(0, 10);
}

const STORE_LOCATION = {
  name: "Boutique Sama Sagnsé — Dakar Plateau",
  address: "Rue Félix Faure × Avenue Lamine Guèye, Dakar Plateau, Sénégal",
  lat: 14.6716,
  lng: -17.4381,
};

function normalizePhone(raw) {
  const cleaned = String(raw || "").replace(/[\s.\-()]/g, "");
  if (!cleaned) return "";
  if (/^[73]\d{8}$/.test(cleaned)) {
    return `+221${cleaned}`;
  }
  if (/^221\d{9}$/.test(cleaned)) {
    return `+${cleaned}`;
  }
  if (cleaned.startsWith("+")) {
    return cleaned;
  }
  return cleaned;
}

function phoneMatches(inputPhone, storedPhone) {
  const n1 = normalizePhone(inputPhone);
  const n2 = normalizePhone(storedPhone);
  if (n1 && n2 && n1 === n2) return true;
  const d1 = String(inputPhone || "").replace(/\D/g, "").slice(-9);
  const d2 = String(storedPhone || "").replace(/\D/g, "").slice(-9);
  return Boolean(d1 && d2 && d1.length === 9 && d1 === d2);
}

function slugify(str) {
  return String(str || "")
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
}

function createInitialSeed() {
  const now = new Date().toISOString();
  const hAgo = (hours) => new Date(Date.now() - hours * 3600 * 1000).toISOString();

  const users = [
    {
      id: "u-admin-001",
      first_name: "Aminata",
      last_name: "Sow",
      phone: "+221770000000",
      email: "admin@samasagnse.sn",
      password: "admin1234",
      role: "ADMIN",
      special_admin_id: DEFAULT_ADMIN_SPECIAL_ID,
      is_active: true,
      last_login_at: now,
      created_at: hAgo(240),
    },
    {
      id: "u-courier-001",
      first_name: "Mamadou",
      last_name: "Diouf",
      phone: "+221776128899",
      email: null,
      password: "livreur1234",
      role: "COURIER",
      special_admin_id: null,
      is_active: true,
      last_login_at: hAgo(5),
      created_at: hAgo(200),
    },
    {
      id: "u-courier-002",
      first_name: "Ibrahima",
      last_name: "Fall",
      phone: "+221775432198",
      email: null,
      password: "livreur1234",
      role: "COURIER",
      special_admin_id: null,
      is_active: true,
      last_login_at: hAgo(20),
      created_at: hAgo(180),
    },
    {
      id: "u-client-001",
      first_name: "Aïssatou",
      last_name: "Ndiaye",
      phone: "+221774501234",
      email: null,
      password: "client1234",
      role: "CLIENT",
      special_admin_id: null,
      is_active: true,
      last_login_at: hAgo(2),
      created_at: hAgo(150),
    },
  ];

  const categories = [
    {
      id: "c1111111-1111-4111-8111-111111111111",
      name: "Bazin Riche",
      slug: "bazin-riche",
      description: "Bazins damassés première qualité aux reflets profonds pour cérémonies et fêtes.",
      display_order: 1,
      is_active: true,
    },
    {
      id: "c2222222-2222-4222-8222-222222222222",
      name: "Soie & Mousseline",
      slug: "soie-et-mousseline",
      description: "Étoffes fluides, aériennes et lumineuses au tombé impeccable.",
      display_order: 2,
      is_active: true,
    },
    {
      id: "c3333333-3333-4333-8333-333333333333",
      name: "Wax & Imprimés Prestige",
      slug: "wax-prestige",
      description: "Cotons imprimés haut de gamme aux motifs authentiques.",
      display_order: 3,
      is_active: true,
    },
    {
      id: "c4444444-4444-4444-8444-444444444444",
      name: "Dentelle & Guipure",
      slug: "dentelle-et-guipure",
      description: "Broderies fines, guipures travaillées et tulles perlés.",
      display_order: 4,
      is_active: true,
    },
    {
      id: "c5555555-5555-4555-8555-555555555555",
      name: "Lin & Coton Naturel",
      slug: "lin-et-coton",
      description: "Fibres naturelles respirantes pour une élégance sobre au quotidien.",
      display_order: 5,
      is_active: true,
    },
  ];

  const zones = [
    {
      id: "d1111111-1111-4111-8111-111111111111",
      name: "Dakar Centre & Plateau",
      slug: "dakar-centre",
      areas_covered: "Plateau, Médina, Fann, Point E, Mermoz, Sacré-Cœur, Almadies, Ngor, Ouakam, Yoff",
      fee_fcfa: 1500,
      estimated_delay: "24h",
      display_order: 1,
      is_active: true,
      updated_at: now,
    },
    {
      id: "d2222222-2222-4222-8222-222222222222",
      name: "Dakar Banlieue Proche",
      slug: "dakar-banlieue",
      areas_covered: "Parcelles Assainies, Grand Yoff, Pikine, Guédiawaye, Thiaroye, Keur Massar",
      fee_fcfa: 2000,
      estimated_delay: "24h à 48h",
      display_order: 2,
      is_active: true,
      updated_at: now,
    },
    {
      id: "d3333333-3333-4333-8333-333333333333",
      name: "Rufisque & Diamniadio",
      slug: "rufisque-diamniadio",
      areas_covered: "Rufisque, Bargny, Diamniadio, Sangalkam",
      fee_fcfa: 2500,
      estimated_delay: "24h à 48h",
      display_order: 3,
      is_active: true,
      updated_at: now,
    },
    {
      id: "d4444444-4444-4444-8444-444444444444",
      name: "Thiès & Petite Côte",
      slug: "thies-petite-cote",
      areas_covered: "Thiès, Mbour, Saly, Somone, Popenguine",
      fee_fcfa: 3500,
      estimated_delay: "48h",
      display_order: 4,
      is_active: true,
      updated_at: now,
    },
    {
      id: "d5555555-5555-4555-8555-555555555555",
      name: "Autres Régions du Sénégal",
      slug: "autres-regions-senegal",
      areas_covered: "Saint-Louis, Touba, Diourbel, Kaolack, Ziguinchor, Tambacounda",
      fee_fcfa: 5000,
      estimated_delay: "48h à 72h",
      display_order: 5,
      is_active: true,
      updated_at: now,
    },
  ];

  const products = [
    {
      id: "a1111111-1111-4111-8111-111111111111",
      category_id: categories[0].id,
      sku: "SS-GTZ-001",
      name: "Bazin Riche Getzner Original — Prune & Or",
      slug: "bazin-riche-getzner-original-prune-or",
      short_description: "Authentique Getzner d'Autriche damassé grand teint aux reflets dorés.",
      description: "Véritable Bazin Riche Getzner original importé d'Autriche, reconnu au Sénégal pour son damassé fin, son bruit craquant et sa tenue impériale pour grands boubous et cérémonies.",
      material: "100% Coton Damassé Getzner",
      width_cm: 160,
      origin: "Autriche (Getzner)",
      colors: ["Prune", "Or Impérial"],
      videos: [],
      price_fcfa: 12500,
      compare_at_fcfa: 14500,
      selling_unit: "METER",
      unit_label: "mètre",
      min_order_qty: 3.0,
      qty_step: 0.5,
      stock_quantity: 45.0,
      low_stock_threshold: 10.0,
      views_count: 148,
      is_new_arrival: false,
      is_featured: true,
      is_active: true,
      images: [
        {
          id: "img-1a",
          image_url: "/fabrics/fabric_1.jpg",
          alt_text: "Bazin Riche Getzner Original — Prune & Or",
          aspect_type: "WORN_4_5",
          is_primary: true,
          display_order: 0,
        },
        {
          id: "img-1b",
          image_url: "/fabrics/fabric_1.jpg",
          alt_text: "Bazin Riche Getzner — Texture Damassée 1:1",
          aspect_type: "TEXTURE_1_1",
          is_primary: false,
          display_order: 1,
        },
      ],
      created_at: hAgo(120),
      updated_at: now,
    },
    {
      id: "a2222222-2222-4222-8222-222222222222",
      category_id: categories[0].id,
      sku: "SS-BAZ-002",
      name: "Bazin Riche Damassé — Émeraude & Or",
      slug: "bazin-riche-damasse-emeraude-or",
      short_description: "Bazin riche teint grand teint, éclat satiné pour Tabaski et mariages.",
      description: "Bazin Riche sélectionné à Dakar pour la brillance de ses motifs jacquard et sa douceur après amidonnage. Idéal pour ensembles trois pièces ou taille basse.",
      material: "100% Coton Damassé",
      width_cm: 140,
      origin: "Allemagne / Dakar",
      colors: ["Émeraude", "Framboise", "Or"],
      videos: [],
      price_fcfa: 9000,
      compare_at_fcfa: null,
      selling_unit: "METER",
      unit_label: "mètre",
      min_order_qty: 3.0,
      qty_step: 0.5,
      stock_quantity: 28.5,
      low_stock_threshold: 10.0,
      views_count: 112,
      is_new_arrival: true,
      is_featured: true,
      is_active: true,
      images: [
        {
          id: "img-2a",
          image_url: "/fabrics/fabric_2.jpg",
          alt_text: "Bazin Riche Damassé Émeraude & Or",
          aspect_type: "WORN_4_5",
          is_primary: true,
          display_order: 0,
        },
        {
          id: "img-2b",
          image_url: "/fabrics/fabric_2.jpg",
          alt_text: "Bazin Riche Damassé — Zoom 1:1",
          aspect_type: "TEXTURE_1_1",
          is_primary: false,
          display_order: 1,
        },
      ],
      created_at: hAgo(90),
      updated_at: now,
    },
    {
      id: "a3333333-3333-4333-8333-333333333333",
      category_id: categories[2].id,
      sku: "SS-WAX-003",
      name: "Wax Hollandais Véritable (Vlisco) — Dakar",
      slug: "wax-hollandais-veritable-vlisco-dakar",
      short_description: "Coton imprimé cire véritable aux couleurs vives et motifs authentiques.",
      description: "Véritable Wax Hollandais en pur coton peigné haute densité, résistant au lavage sans dégorger. Parfait pour robes, chemises et ensembles chics.",
      material: "100% Coton Peigné Cire",
      width_cm: 120,
      origin: "Pays-Bas",
      colors: ["Multicolore", "Bleu", "Ocre"],
      videos: [],
      price_fcfa: 6500,
      compare_at_fcfa: 7500,
      selling_unit: "METER",
      unit_label: "mètre",
      min_order_qty: 2.0,
      qty_step: 1.0,
      stock_quantity: 32.0,
      low_stock_threshold: 10.0,
      views_count: 96,
      is_new_arrival: true,
      is_featured: true,
      is_active: true,
      images: [
        {
          id: "img-3a",
          image_url: "/fabrics/fabric_3.jpg",
          alt_text: "Wax Hollandais Véritable Dakar",
          aspect_type: "WORN_4_5",
          is_primary: true,
          display_order: 0,
        },
        {
          id: "img-3b",
          image_url: "/fabrics/fabric_3.jpg",
          alt_text: "Wax Hollandais — Zoom motif 1:1",
          aspect_type: "TEXTURE_1_1",
          is_primary: false,
          display_order: 1,
        },
      ],
      created_at: hAgo(72),
      updated_at: now,
    },
    {
      id: "a4444444-4444-4444-8444-444444444444",
      category_id: categories[3].id,
      sku: "SS-PRL-004",
      name: "Dentelle Guipure Perlée — Ivoire & Argent",
      slug: "dentelle-guipure-perlee-ivoire-argent",
      short_description: "Dentelle de cérémonie finement perlée et brodée pour mariages et Ngente.",
      description: "Tissu dentelle perlée haut de gamme aux reliefs travaillés et perles cousues main. Très prisé pour les tenues de mariée, baptêmes et réceptions.",
      material: "Tulle brodé, coton & perles",
      width_cm: 130,
      origin: "Suisse / Import",
      colors: ["Ivoire", "Argent"],
      videos: [],
      price_fcfa: 18000,
      compare_at_fcfa: null,
      selling_unit: "METER",
      unit_label: "mètre",
      min_order_qty: 2.0,
      qty_step: 0.5,
      stock_quantity: 12.0,
      low_stock_threshold: 10.0,
      views_count: 204,
      is_new_arrival: false,
      is_featured: true,
      is_active: true,
      images: [
        {
          id: "img-4a",
          image_url: "/fabrics/fabric_4.jpg",
          alt_text: "Dentelle Guipure Perlée Ivoire",
          aspect_type: "WORN_4_5",
          is_primary: true,
          display_order: 0,
        },
        {
          id: "img-4b",
          image_url: "/fabrics/fabric_4.jpg",
          alt_text: "Dentelle Guipure Perlée — Zoom 1:1",
          aspect_type: "TEXTURE_1_1",
          is_primary: false,
          display_order: 1,
        },
      ],
      created_at: hAgo(60),
      updated_at: now,
    },
    {
      id: "a5555555-5555-4555-8555-555555555555",
      category_id: categories[1].id,
      sku: "SS-VEL-005",
      name: "Velours de Soie Brodé Or — Noir Ébène",
      slug: "velours-de-soie-brode-or-noir-ebene",
      short_description: "Velours soyeux brodé de fils dorés pour soirées et tenues d'apparat.",
      description: "Velours riche et souple rehaussé de broderies dorées raffinées. Tombé lourd et lumineux, idéal pour vestes, grands boubous de soirée et caftans.",
      material: "Velours de soie & fil doré",
      width_cm: 140,
      origin: "Inde / Dubaï",
      colors: ["Noir Ébène", "Or"],
      videos: [],
      price_fcfa: 11000,
      compare_at_fcfa: null,
      selling_unit: "METER",
      unit_label: "mètre",
      min_order_qty: 2.0,
      qty_step: 0.5,
      stock_quantity: 8.5,
      low_stock_threshold: 10.0,
      views_count: 89,
      is_new_arrival: true,
      is_featured: true,
      is_active: true,
      images: [
        {
          id: "img-5a",
          image_url: "/fabrics/fabric_5.jpg",
          alt_text: "Velours de Soie Brodé Or",
          aspect_type: "WORN_4_5",
          is_primary: true,
          display_order: 0,
        },
        {
          id: "img-5b",
          image_url: "/fabrics/fabric_5.jpg",
          alt_text: "Velours de Soie Brodé — Zoom 1:1",
          aspect_type: "TEXTURE_1_1",
          is_primary: false,
          display_order: 1,
        },
      ],
      created_at: hAgo(48),
      updated_at: now,
    },
    {
      id: "a6666666-6666-4666-8666-666666666666",
      category_id: categories[4].id,
      sku: "SS-LIN-006",
      name: "Lin Pur Naturel — Sable de Gorée",
      slug: "lin-pur-naturel-sable-de-goree",
      short_description: "Lin respirant 100% naturel, idéal pour caftans et chemises sous le soleil.",
      description: "Tissu en lin pur pré-lavé offrant fraîcheur et élégance sobre sous le climat sénégalais. Parfait pour ensembles homme, tuniques et chemises.",
      material: "100% Lin Européen",
      width_cm: 150,
      origin: "France / Belgique",
      colors: ["Beige Sable"],
      videos: [],
      price_fcfa: 5500,
      compare_at_fcfa: null,
      selling_unit: "METER",
      unit_label: "mètre",
      min_order_qty: 2.0,
      qty_step: 0.5,
      stock_quantity: 36.0,
      low_stock_threshold: 10.0,
      views_count: 68,
      is_new_arrival: false,
      is_featured: false,
      is_active: true,
      images: [
        {
          id: "img-6a",
          image_url: "/fabrics/fabric_6.jpg",
          alt_text: "Lin Pur Naturel Sable de Gorée",
          aspect_type: "WORN_4_5",
          is_primary: true,
          display_order: 0,
        },
        {
          id: "img-6b",
          image_url: "/fabrics/fabric_6.jpg",
          alt_text: "Lin Pur Naturel — Zoom trame 1:1",
          aspect_type: "TEXTURE_1_1",
          is_primary: false,
          display_order: 1,
        },
      ],
      created_at: hAgo(36),
      updated_at: now,
    },
  ];

  const orders = [
    {
      id: "ord-demo-001",
      order_number: "SS-20261225-A7D2",
      user_id: "u-client-001",
      status: "VALIDATED",
      status_label: STATUS_LABELS.VALIDATED,
      customer_first_name: "Aïssatou",
      customer_last_name: "Ndiaye",
      customer_full_name: "Aïssatou Ndiaye",
      customer_phone: "+221774501234",
      customer_email: null,
      delivery_method: "HOME_DELIVERY",
      delivery_zone_id: zones[0].id,
      delivery_zone_name: zones[0].name,
      delivery_address: "Mermoz Pyrotechnie, Villa 42 près de la boulangerie",
      customer_lat: 14.7065,
      customer_lng: -17.4728,
      delivery_notes: "Appeler 15 min avant l'arrivée",
      tailor_workshop_name: null,
      tailor_phone: null,
      estimated_delivery_date: computeEstimatedDeliveryDate("HOME_DELIVERY", zones[0]),
      cancellation_request: null,
      courier_id: null,
      courier_name: null,
      courier_phone: null,
      courier_lat: null,
      courier_lng: null,
      payment_method: "WAVE",
      payment_status: "SIMULATED_PAID",
      subtotal_fcfa: 37500,
      delivery_fee_fcfa: 1500,
      total_fcfa: 39000,
      stock_deducted: true,
      started_at: null,
      delivered_at: null,
      cancelled_at: null,
      created_at: hAgo(3),
      updated_at: hAgo(3),
      items: [
        {
          id: "oi-demo-001",
          product_id: products[0].id,
          product_name: products[0].name,
          product_sku: products[0].sku,
          unit_label: "mètre",
          quantity: 5,
          unit_price_fcfa: 7500,
          line_total_fcfa: 37500,
        },
      ],
      status_history: [
        {
          id: "sh-001",
          previous_status: null,
          new_status: "VALIDATED",
          new_status_label: "Validé",
          comment: "Paiement simulé Wave validé — stock déduit automatiquement.",
          created_at: hAgo(3),
        },
      ],
    },
    {
      id: "ord-demo-002",
      order_number: "SS-20261224-B9K1",
      user_id: "u-client-001",
      status: "IN_TRANSIT",
      status_label: STATUS_LABELS.IN_TRANSIT,
      customer_first_name: "Aïssatou",
      customer_last_name: "Ndiaye",
      customer_full_name: "Aïssatou Ndiaye",
      customer_phone: "+221774501234",
      customer_email: null,
      delivery_method: "HOME_DELIVERY",
      delivery_zone_id: zones[0].id,
      delivery_zone_name: zones[0].name,
      delivery_address: "Almadies Zone 12, Résidence Teranga, Appart. 3B",
      customer_lat: 14.7456,
      customer_lng: -17.5142,
      delivery_notes: "Gardien prévenu à l'entrée",
      tailor_workshop_name: null,
      tailor_phone: null,
      estimated_delivery_date: computeEstimatedDeliveryDate("HOME_DELIVERY", zones[0]),
      cancellation_request: null,
      courier_id: "u-courier-001",
      courier_name: "Mamadou Diouf",
      courier_phone: "+221776128899",
      courier_lat: 14.7245,
      courier_lng: -17.4882,
      payment_method: "MAXIT",
      payment_status: "SIMULATED_PAID",
      subtotal_fcfa: 28500,
      delivery_fee_fcfa: 1500,
      total_fcfa: 30000,
      stock_deducted: true,
      started_at: hAgo(1),
      delivered_at: null,
      cancelled_at: null,
      created_at: hAgo(18),
      updated_at: hAgo(1),
      items: [
        {
          id: "oi-demo-002",
          product_id: products[1].id,
          product_name: products[1].name,
          product_sku: products[1].sku,
          unit_label: "mètre",
          quantity: 3,
          unit_price_fcfa: 9500,
          line_total_fcfa: 28500,
        },
      ],
      status_history: [
        {
          id: "sh-002a",
          previous_status: null,
          new_status: "VALIDATED",
          new_status_label: "Validé",
          comment: "Paiement simulé Max It validé — prêt pour prise en charge.",
          created_at: hAgo(18),
        },
        {
          id: "sh-002b",
          previous_status: "VALIDATED",
          new_status: "IN_TRANSIT",
          new_status_label: "En cours d'expédition",
          comment: "Course démarrée par Mamadou Diouf (+221776128899).",
          created_at: hAgo(1),
        },
      ],
    },
    {
      id: "ord-demo-003",
      order_number: "SS-20261222-C4P8",
      user_id: "u-client-001",
      status: "COMPLETED",
      status_label: STATUS_LABELS.COMPLETED,
      customer_first_name: "Aïssatou",
      customer_last_name: "Ndiaye",
      customer_full_name: "Aïssatou Ndiaye",
      customer_phone: "+221774501234",
      customer_email: null,
      delivery_method: "PICKUP",
      delivery_zone_id: null,
      delivery_zone_name: "Retrait en boutique (Dakar Plateau)",
      delivery_address: STORE_LOCATION.address,
      customer_lat: STORE_LOCATION.lat,
      customer_lng: STORE_LOCATION.lng,
      delivery_notes: null,
      tailor_workshop_name: null,
      tailor_phone: null,
      estimated_delivery_date: computeEstimatedDeliveryDate("PICKUP", null),
      cancellation_request: null,
      courier_id: null,
      courier_name: null,
      courier_phone: null,
      courier_lat: null,
      courier_lng: null,
      payment_method: "CARD",
      payment_status: "SIMULATED_PAID",
      subtotal_fcfa: 29000,
      delivery_fee_fcfa: 0,
      total_fcfa: 29000,
      stock_deducted: true,
      started_at: null,
      delivered_at: hAgo(32),
      cancelled_at: null,
      created_at: hAgo(48),
      updated_at: hAgo(32),
      items: [
        {
          id: "oi-demo-003",
          product_id: products[3].id,
          product_name: products[3].name,
          product_sku: products[3].sku,
          unit_label: "mètre",
          quantity: 2,
          unit_price_fcfa: 14500,
          line_total_fcfa: 29000,
        },
      ],
      status_history: [
        {
          id: "sh-003a",
          previous_status: null,
          new_status: "VALIDATED",
          new_status_label: "Validé",
          comment: "Paiement simulé par carte validé — retrait boutique.",
          created_at: hAgo(48),
        },
        {
          id: "sh-003b",
          previous_status: "VALIDATED",
          new_status: "COMPLETED",
          new_status_label: "Terminé",
          comment: "Commande retirée en boutique Sama Sagnsé Plateau.",
          created_at: hAgo(32),
        },
      ],
    },
    {
      id: "ord-demo-004",
      order_number: "SS-20261229-T4L8",
      user_id: "u-client-001",
      status: "PREPARED",
      status_label: STATUS_LABELS.PREPARED,
      customer_first_name: "Aïssatou",
      customer_last_name: "Ndiaye",
      customer_full_name: "Aïssatou Ndiaye",
      customer_phone: "+221774501234",
      customer_email: null,
      delivery_method: "TAILOR_DELIVERY",
      delivery_zone_id: zones[0].id,
      delivery_zone_name: zones[0].name,
      delivery_address: "Liberté 6 Extension, face pharmacie, Dakar",
      customer_lat: null,
      customer_lng: null,
      delivery_notes: "Remettre directement à Maître Modou",
      tailor_workshop_name: "Atelier Couture Maître Modou",
      tailor_phone: "+221778889900",
      estimated_delivery_date: computeEstimatedDeliveryDate("TAILOR_DELIVERY", zones[0]),
      cancellation_request: null,
      courier_id: null,
      courier_name: null,
      courier_phone: null,
      courier_lat: null,
      courier_lng: null,
      payment_method: "WAVE",
      payment_status: "SIMULATED_PAID",
      subtotal_fcfa: 37500,
      delivery_fee_fcfa: 1500,
      total_fcfa: 39000,
      stock_deducted: true,
      started_at: null,
      delivered_at: null,
      cancelled_at: null,
      created_at: hAgo(6),
      updated_at: hAgo(2),
      items: [
        {
          id: "oi-demo-004",
          product_id: products[0].id,
          product_name: products[0].name,
          product_sku: products[0].sku,
          unit_label: "mètre",
          quantity: 3,
          unit_price_fcfa: 12500,
          line_total_fcfa: 37500,
        },
      ],
      status_history: [
        {
          id: "sh-004a",
          previous_status: null,
          new_status: "VALIDATED",
          new_status_label: STATUS_LABELS.VALIDATED,
          comment: "Paiement simulé Wave validé.",
          created_at: hAgo(6),
        },
        {
          id: "sh-004b",
          previous_status: "VALIDATED",
          new_status: "PREPARED",
          new_status_label: STATUS_LABELS.PREPARED,
          comment: "Tissu coupé et emballé par la boutique.",
          created_at: hAgo(2),
        },
      ],
    },
  ];

  return { schema_version: SCHEMA_VERSION, users, categories, zones, products, orders };
}

function loadDb() {
  if (fs.existsSync(DB_FILE)) {
    try {
      const parsed = JSON.parse(fs.readFileSync(DB_FILE, "utf8"));
      if (parsed && parsed.schema_version === SCHEMA_VERSION) {
        return parsed;
      }
    } catch {
      // regenerate cleanly below
    }
  }
  const seeded = createInitialSeed();
  fs.writeFileSync(DB_FILE, JSON.stringify(seeded, null, 2), "utf8");
  return seeded;
}

function saveDb(db) {
  fs.writeFileSync(DB_FILE, JSON.stringify(db, null, 2), "utf8");
}

function sanitizeUser(user) {
  const { password: _, ...safe } = user;
  return {
    ...safe,
    full_name: `${user.first_name} ${user.last_name}`.trim(),
  };
}

function enrichProduct(p, categories) {
  const cat = categories.find((c) => c.id === p.category_id) || null;
  const stock = Number(p.stock_quantity || 0);
  const minQty = Number(p.min_order_qty || 1);
  return {
    ...p,
    stock_quantity: stock,
    min_order_qty: minQty,
    qty_step: Number(p.qty_step || 0.5),
    price_fcfa: Number(p.price_fcfa),
    views_count: Number(p.views_count || 0),
    colors: Array.isArray(p.colors) ? p.colors : [],
    videos: Array.isArray(p.videos) ? p.videos : [],
    category: cat,
    in_stock: stock >= minQty,
    is_low_stock: stock > 0 && stock <= Number(p.low_stock_threshold || 5),
  };
}

function signJwt(payload) {
  const header = Buffer.from(JSON.stringify({ alg: "HS256", typ: "JWT" })).toString("base64url");
  const body = Buffer.from(
    JSON.stringify({ ...payload, exp: Math.floor(Date.now() / 1000) + 24 * 3600 })
  ).toString("base64url");
  const sig = crypto
    .createHmac("sha256", JWT_SECRET)
    .update(`${header}.${body}`)
    .digest("base64url");
  return `${header}.${body}.${sig}`;
}

function verifyJwt(req, db) {
  const auth = req.headers["authorization"] || "";
  if (!auth.startsWith("Bearer ")) return null;
  const token = auth.slice(7).trim();
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  const expected = crypto
    .createHmac("sha256", JWT_SECRET)
    .update(`${parts[0]}.${parts[1]}`)
    .digest("base64url");
  if (expected !== parts[2]) return null;
  try {
    const payload = JSON.parse(Buffer.from(parts[1], "base64url").toString("utf8"));
    if (payload.exp < Math.floor(Date.now() / 1000)) return null;
    return db.users.find((u) => u.id === payload.sub && u.is_active) || null;
  } catch {
    return null;
  }
}

function sendJson(res, status, data) {
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "GET,POST,PATCH,DELETE,OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization",
  });
  if (status === 204) {
    res.end();
    return;
  }
  res.end(JSON.stringify(data));
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let raw = "";
    req.on("data", (chunk) => {
      raw += chunk;
    });
    req.on("end", () => {
      if (!raw) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch {
        resolve({});
      }
    });
    req.on("error", reject);
  });
}

function restoreOrderStock(db, order) {
  if (!order.stock_deducted) return;
  for (const item of order.items || []) {
    const prod = db.products.find((p) => p.id === item.product_id);
    if (prod) {
      prod.stock_quantity = Number(
        (Number(prod.stock_quantity) + Number(item.quantity)).toFixed(2)
      );
      prod.updated_at = new Date().toISOString();
    }
  }
  order.stock_deducted = false;
}

const server = http.createServer(async (req, res) => {
  if (req.method === "OPTIONS") return sendJson(res, 204, null);

  const parsedUrl = new URL(req.url || "/", `http://localhost:${PORT}`);
  const pathname = parsedUrl.pathname;
  const db = loadDb();

  // --- HEALTH & STORE INFO ---
  if (req.method === "GET" && pathname === "/health") {
    return sendJson(res, 200, {
      status: "healthy",
      schema_version: SCHEMA_VERSION,
      brand: "Sama Sagnsé",
      store_location: STORE_LOCATION,
    });
  }

  if (req.method === "GET" && pathname === "/api/v1/store/info") {
    return sendJson(res, 200, STORE_LOCATION);
  }

  // --- DOCS ---
  if (req.method === "GET" && pathname === "/docs") {
    res.writeHead(200, { "Content-Type": "text/html; charset=utf-8" });
    res.end(`<!doctype html><html lang="fr"><head><meta charset="utf-8"/><title>Sama Sagnsé API v2</title>
      <style>body{font-family:system-ui,sans-serif;background:#FAF9F6;color:#1C1A19;max-width:920px;margin:40px auto;padding:0 20px}
      .card{background:#FFF;border:1px solid #E5E0D8;border-radius:10px;padding:16px;margin-bottom:10px}
      code{background:#FAF9F6;padding:3px 7px;border-radius:5px;border:1px solid #E5E0D8;font-weight:600}
      .tag{display:inline-block;padding:2px 8px;border-radius:5px;font-size:12px;font-weight:700;background:#1C1A19;color:#C69C4E;margin-right:8px}</style></head>
      <body><h1>SAMA SAGNSÉ — API REST v2</h1>
      <p>Serveur actif sur <code>http://localhost:${PORT}</code> • Connexion par numéro de téléphone</p>
      <div class="card"><span class="tag">POST</span><code>/api/v1/auth/register</code> — Inscription Client / Livreur (prénom, nom, téléphone, email optionnel)</div>
      <div class="card"><span class="tag">POST</span><code>/api/v1/auth/login</code> — Connexion Client / Livreur / Admin (identifiant spécial requis pour Admin)</div>
      <div class="card"><span class="tag">GET</span><code>/api/v1/catalog/products</code> — Catalogue des tissus & vues</div>
      <div class="card"><span class="tag">POST</span><code>/api/v1/catalog/products/:id/view</code> — Incrémenter le compteur de vues</div>
      <div class="card"><span class="tag">POST</span><code>/api/v1/orders</code> — Créer une commande validée (Retrait ou Domicile OSM + paiement simulé)</div>
      <div class="card"><span class="tag">GET</span><code>/api/v1/orders/my</code> — Commandes du client connecté</div>
      <div class="card"><span class="tag">GET</span><code>/api/v1/courier/orders</code> — Courses du livreur</div>
      <div class="card"><span class="tag">POST</span><code>/api/v1/courier/orders/:id/start</code> — Démarrer la course (En cours d'expédition)</div>
      <div class="card"><span class="tag">POST</span><code>/api/v1/courier/orders/:id/complete</code> — Terminer la livraison</div>
      <div class="card"><span class="tag">GET</span><code>/api/v1/admin/stats</code> — Statistiques globales & vues par produit</div>
      </body></html>`);
    return;
  }

  // --- AUTHENTIFICATION PAR TÉLÉPHONE (CLIENT, COURIER, ADMIN) ---
  if (req.method === "POST" && pathname === "/api/v1/auth/register") {
    const body = await readBody(req);
    const firstName = String(body.first_name || "").trim();
    const lastName = String(body.last_name || "").trim();
    const phone = normalizePhone(body.phone);
    const email = body.email ? String(body.email).trim().toLowerCase() : null;
    const password = String(body.password || "");
    const role = String(body.role || "CLIENT").toUpperCase();

    if (!firstName || !lastName) {
      return sendJson(res, 400, { detail: "Le prénom et le nom sont obligatoires." });
    }
    if (!phone || phone.replace(/\D/g, "").length < 9) {
      return sendJson(res, 400, { detail: "Veuillez saisir un numéro de téléphone valide (ex: 77 123 45 67)." });
    }
    if (password.length < 4) {
      return sendJson(res, 400, { detail: "Le mot de passe doit contenir au moins 4 caractères." });
    }
    if (!["CLIENT", "COURIER"].includes(role)) {
      return sendJson(res, 403, { detail: "L'inscription publique est réservée aux clients et livreurs." });
    }

    const exists = db.users.find((u) => phoneMatches(phone, u.phone) && u.role === role);
    if (exists) {
      return sendJson(res, 409, {
        detail: `Un compte ${role === "COURIER" ? "livreur" : "client"} existe déjà avec ce numéro de téléphone.`,
      });
    }

    const isCourier = role === "COURIER";
    const now = new Date().toISOString();
    const newUser = {
      id: `u-${role.toLowerCase()}-${crypto.randomBytes(4).toString("hex")}`,
      first_name: firstName,
      last_name: lastName,
      phone,
      email: email || null,
      password,
      role,
      special_admin_id: null,
      is_active: !isCourier,
      last_login_at: isCourier ? null : now,
      created_at: now,
    };
    db.users.push(newUser);
    saveDb(db);

    if (isCourier) {
      return sendJson(res, 201, {
        pending_activation: true,
        message:
          "Votre inscription livreur est enregistrée. Un administrateur Sama Sagnsé doit activer votre compte avant votre première connexion.",
        user: sanitizeUser(newUser),
      });
    }

    return sendJson(res, 201, {
      access_token: signJwt({ sub: newUser.id, role: newUser.role }),
      token_type: "bearer",
      user: sanitizeUser(newUser),
    });
  }

  if (req.method === "POST" && pathname === "/api/v1/auth/login") {
    const body = await readBody(req);
    const phoneInput = String(body.phone || body.username || "").trim();
    const password = String(body.password || "");
    const role = body.role ? String(body.role).toUpperCase() : null;
    const specialAdminId = String(body.special_admin_id || "").trim().toUpperCase();

    if (!phoneInput || !password) {
      return sendJson(res, 400, { detail: "Numéro de téléphone et mot de passe requis." });
    }

    const user = db.users.find((u) => {
      const samePhone = phoneMatches(phoneInput, u.phone);
      const sameRole = role ? u.role === role : true;
      return samePhone && sameRole;
    });

    if (!user) {
      return sendJson(res, 401, {
        detail: "Aucun compte trouvé avec ce numéro de téléphone pour cet espace.",
      });
    }
    if (!user.is_active) {
      return sendJson(res, 403, {
        detail:
          "Ce compte est en attente d'activation par l'administrateur Sama Sagnsé (ou désactivé).",
      });
    }
    if (user.role === "ADMIN") {
      if (!specialAdminId || specialAdminId !== String(user.special_admin_id || "").toUpperCase()) {
        return sendJson(res, 401, {
          detail: "Identifiant spécial Sama Sagnsé invalide.",
        });
      }
    }
    if (user.password !== password) {
      return sendJson(res, 401, { detail: "Mot de passe incorrect." });
    }

    user.last_login_at = new Date().toISOString();
    saveDb(db);

    return sendJson(res, 200, {
      access_token: signJwt({ sub: user.id, role: user.role }),
      token_type: "bearer",
      user: sanitizeUser(user),
    });
  }

  if (req.method === "GET" && pathname === "/api/v1/auth/me") {
    const user = verifyJwt(req, db);
    if (!user) return sendJson(res, 401, { detail: "Session expirée ou invalide." });
    return sendJson(res, 200, sanitizeUser(user));
  }

  // --- CATALOGUE PUBLIC ---
  if (req.method === "GET" && pathname === "/api/v1/catalog/categories") {
    return sendJson(
      res,
      200,
      db.categories.filter((c) => c.is_active).sort((a, b) => a.display_order - b.display_order)
    );
  }

  if (req.method === "GET" && pathname === "/api/v1/catalog/products") {
    const catSlug = parsedUrl.searchParams.get("category_slug");
    const colorFilter = (parsedUrl.searchParams.get("color") || "").toLowerCase().trim();
    const inStockOnly = parsedUrl.searchParams.get("in_stock_only") === "true";
    const search = (parsedUrl.searchParams.get("search") || "").toLowerCase().trim();

    let items = db.products
      .filter((p) => p.is_active)
      .map((p) => enrichProduct(p, db.categories));

    if (catSlug) items = items.filter((p) => p.category?.slug === catSlug);
    if (colorFilter) {
      items = items.filter((p) =>
        (p.colors || []).some((c) => c.toLowerCase().includes(colorFilter))
      );
    }
    if (inStockOnly) items = items.filter((p) => p.in_stock);
    if (search) {
      items = items.filter(
        (p) =>
          p.name.toLowerCase().includes(search) ||
          (p.material || "").toLowerCase().includes(search) ||
          (p.short_description || "").toLowerCase().includes(search) ||
          (p.colors || []).some((c) => c.toLowerCase().includes(search))
      );
    }
    return sendJson(res, 200, { total: items.length, items });
  }

  if (req.method === "POST" && pathname.match(/^\/api\/v1\/catalog\/products\/[^/]+\/view$/)) {
    const id = pathname.split("/")[5];
    const prod = db.products.find((p) => p.id === id);
    if (!prod) return sendJson(res, 404, { detail: "Tissu introuvable." });
    prod.views_count = Number(prod.views_count || 0) + 1;
    saveDb(db);
    return sendJson(res, 200, { id: prod.id, views_count: prod.views_count });
  }

  if (req.method === "GET" && pathname.startsWith("/api/v1/catalog/products/")) {
    const slug = decodeURIComponent(pathname.replace("/api/v1/catalog/products/", ""));
    const prod = db.products.find((p) => p.slug === slug && p.is_active);
    if (!prod) return sendJson(res, 404, { detail: "Ce tissu est introuvable." });
    return sendJson(res, 200, enrichProduct(prod, db.categories));
  }

  // --- CRUD ADMIN PRODUITS & STOCK ---
  if (req.method === "GET" && pathname === "/api/v1/catalog/admin/products") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'équipe Sama Sagnsé." });
    const items = db.products.map((p) => enrichProduct(p, db.categories));
    return sendJson(res, 200, { total: items.length, items });
  }

  if (req.method === "POST" && pathname === "/api/v1/catalog/admin/products") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const body = await readBody(req);
    const now = new Date().toISOString();
    const baseSlug = body.slug || slugify(body.name);
    const uniqueSlug = db.products.some((p) => p.slug === baseSlug)
      ? `${baseSlug}-${crypto.randomBytes(2).toString("hex")}`
      : baseSlug;

    const newProd = {
      id: crypto.randomUUID(),
      category_id: body.category_id || db.categories[0].id,
      sku: body.sku || `SS-${crypto.randomBytes(2).toString("hex").toUpperCase()}`,
      name: String(body.name || "").trim(),
      slug: uniqueSlug,
      short_description: body.short_description || "",
      description: body.description || "",
      material: body.material || "Sélection Sama Sagnsé",
      width_cm: Number(body.width_cm || 140),
      origin: body.origin || "Dakar",
      colors: Array.isArray(body.colors) ? body.colors : [],
      videos: Array.isArray(body.videos) ? body.videos : [],
      price_fcfa: Number(body.price_fcfa || 5000),
      compare_at_fcfa: body.compare_at_fcfa ? Number(body.compare_at_fcfa) : null,
      selling_unit: body.selling_unit || "METER",
      unit_label: body.unit_label || "mètre",
      min_order_qty: Math.max(0.5, Number(body.min_order_qty || 1)),
      qty_step: Math.max(0.5, Number(body.qty_step || 0.5)),
      stock_quantity: Math.max(0, Number(body.stock_quantity || 0)),
      low_stock_threshold: Math.max(1, Number(body.low_stock_threshold || 5)),
      views_count: 0,
      is_new_arrival: Boolean(body.is_new_arrival),
      is_featured: Boolean(body.is_featured),
      is_active: body.is_active !== false,
      images: (body.images || []).map((img, i) => ({
        id: crypto.randomUUID(),
        image_url: img.image_url,
        alt_text: img.alt_text || body.name,
        aspect_type: img.aspect_type || (i === 0 ? "WORN_4_5" : "TEXTURE_1_1"),
        is_primary: i === 0,
        display_order: i,
      })),
      created_at: now,
      updated_at: now,
    };
    db.products.unshift(newProd);
    saveDb(db);
    return sendJson(res, 201, enrichProduct(newProd, db.categories));
  }

  if (req.method === "PATCH" && pathname.startsWith("/api/v1/catalog/admin/products/")) {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const id = pathname.replace("/api/v1/catalog/admin/products/", "");
    const prod = db.products.find((p) => p.id === id);
    if (!prod) return sendJson(res, 404, { detail: "Tissu introuvable." });

    const patch = await readBody(req);
    const allowed = [
      "category_id", "sku", "name", "short_description", "description",
      "material", "width_cm", "origin", "colors", "videos", "price_fcfa", "compare_at_fcfa",
      "selling_unit", "unit_label", "min_order_qty", "qty_step",
      "stock_quantity", "low_stock_threshold", "is_new_arrival", "is_featured",
      "is_active", "images",
    ];
    for (const key of allowed) {
      if (patch[key] !== undefined) {
        prod[key] = patch[key];
      }
    }
    prod.updated_at = new Date().toISOString();
    saveDb(db);
    return sendJson(res, 200, enrichProduct(prod, db.categories));
  }

  if (req.method === "DELETE" && pathname.startsWith("/api/v1/catalog/admin/products/")) {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const id = pathname.replace("/api/v1/catalog/admin/products/", "");
    const idx = db.products.findIndex((p) => p.id === id);
    if (idx === -1) return sendJson(res, 404, { detail: "Tissu introuvable." });
    db.products.splice(idx, 1);
    saveDb(db);
    return sendJson(res, 204, null);
  }

  // --- ZONES DE LIVRAISON ---
  if (req.method === "GET" && pathname === "/api/v1/delivery/zones") {
    return sendJson(res, 200, db.zones.filter((z) => z.is_active));
  }

  if (req.method === "GET" && pathname === "/api/v1/delivery/admin/zones") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    return sendJson(res, 200, db.zones);
  }

  if (req.method === "PATCH" && pathname.startsWith("/api/v1/delivery/admin/zones/")) {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const id = pathname.replace("/api/v1/delivery/admin/zones/", "");
    const zone = db.zones.find((z) => z.id === id);
    if (!zone) return sendJson(res, 404, { detail: "Zone introuvable." });
    const patch = await readBody(req);
    Object.assign(zone, patch, { updated_at: new Date().toISOString() });
    saveDb(db);
    return sendJson(res, 200, zone);
  }

  // --- COMMANDES CLIENT CONNECTÉ ---
  if (req.method === "POST" && pathname === "/api/v1/orders") {
    const user = verifyJwt(req, db);
    if (!user) {
      return sendJson(res, 401, { detail: "Veuillez vous connecter pour passer une commande." });
    }
    const body = await readBody(req);
    const deliveryMethod = ["PICKUP", "HOME_DELIVERY", "TAILOR_DELIVERY"].includes(body.delivery_method)
      ? body.delivery_method
      : "HOME_DELIVERY";
    const paymentMethod = ["WAVE", "MAXIT", "CARD"].includes(body.payment_method)
      ? body.payment_method
      : "WAVE";

    let zone = null;
    let deliveryFee = 0;
    let zoneName = "Retrait en boutique (Dakar Plateau)";
    let address = STORE_LOCATION.address;
    let customerLat = STORE_LOCATION.lat;
    let customerLng = STORE_LOCATION.lng;
    let tailorWorkshopName = null;
    let tailorPhone = null;

    if (deliveryMethod === "HOME_DELIVERY") {
      zone = db.zones.find((z) => z.id === body.delivery_zone_id && z.is_active) || db.zones[0];
      deliveryFee = Number(zone.fee_fcfa);
      zoneName = zone.name;
      address = String(body.delivery_address || "").trim();
      customerLat = body.customer_lat != null ? Number(body.customer_lat) : null;
      customerLng = body.customer_lng != null ? Number(body.customer_lng) : null;
      if (!address) {
        return sendJson(res, 400, { detail: "Veuillez préciser votre adresse de livraison." });
      }
      if (customerLat == null || customerLng == null) {
        return sendJson(res, 400, {
          detail: "Veuillez indiquer votre position exacte sur la carte OpenStreetMap.",
        });
      }
    } else if (deliveryMethod === "TAILOR_DELIVERY") {
      zone = db.zones.find((z) => z.id === body.delivery_zone_id && z.is_active) || db.zones[0];
      deliveryFee = Number(zone.fee_fcfa);
      zoneName = zone.name;
      tailorWorkshopName = String(body.tailor_workshop_name || "").trim();
      address = String(body.delivery_address || "").trim();
      tailorPhone = String(body.tailor_phone || "").trim();
      customerLat = null;
      customerLng = null;
      if (!tailorWorkshopName) {
        return sendJson(res, 400, { detail: "Veuillez indiquer le nom de l'atelier du tailleur." });
      }
      if (!address) {
        return sendJson(res, 400, { detail: "Veuillez indiquer l'adresse de l'atelier du tailleur." });
      }
      if (!tailorPhone) {
        return sendJson(res, 400, { detail: "Veuillez indiquer le numéro de téléphone du tailleur." });
      }
    }

    const estimatedDeliveryDate = computeEstimatedDeliveryDate(deliveryMethod, zone);

    if (!Array.isArray(body.items) || body.items.length === 0) {
      return sendJson(res, 400, { detail: "Votre panier est vide." });
    }

    let subtotal = 0;
    const orderItems = [];
    for (const reqItem of body.items) {
      const prod = db.products.find((p) => p.id === reqItem.product_id && p.is_active);
      if (!prod) return sendJson(res, 404, { detail: "Un des tissus sélectionnés est introuvable." });
      const qty = Number(reqItem.quantity);
      if (qty < Number(prod.min_order_qty)) {
        return sendJson(res, 400, {
          detail: `Quantité minimale pour « ${prod.name} » : ${prod.min_order_qty} ${prod.unit_label}.`,
        });
      }
      if (qty > Number(prod.stock_quantity)) {
        return sendJson(res, 409, {
          detail: `Stock insuffisant pour « ${prod.name} » (maximum disponible : ${prod.stock_quantity} ${prod.unit_label}).`,
        });
      }
      const lineTotal = Math.round(qty * Number(prod.price_fcfa));
      subtotal += lineTotal;
      orderItems.push({
        id: crypto.randomUUID(),
        product_id: prod.id,
        product_name: prod.name,
        product_sku: prod.sku,
        unit_label: prod.unit_label,
        quantity: qty,
        unit_price_fcfa: Number(prod.price_fcfa),
        line_total_fcfa: lineTotal,
      });
    }

    // Déduction automatique du stock à la validation du paiement simulé
    for (const item of orderItems) {
      const prod = db.products.find((p) => p.id === item.product_id);
      if (prod) {
        prod.stock_quantity = Math.max(
          0,
          Number((Number(prod.stock_quantity) - item.quantity).toFixed(2))
        );
        prod.updated_at = new Date().toISOString();
      }
    }

    const ymd = new Date().toISOString().slice(0, 10).replace(/-/g, "");
    const suffix = crypto.randomBytes(2).toString("hex").toUpperCase();
    const now = new Date().toISOString();
    const paymentLabel =
      paymentMethod === "WAVE" ? "Wave" : paymentMethod === "MAXIT" ? "Max It" : "Carte bancaire";

    const newOrder = {
      id: crypto.randomUUID(),
      order_number: `SS-${ymd}-${suffix}`,
      user_id: user.id,
      status: "VALIDATED",
      status_label: STATUS_LABELS.VALIDATED,
      customer_first_name: user.first_name,
      customer_last_name: user.last_name,
      customer_full_name: `${user.first_name} ${user.last_name}`.trim(),
      customer_phone: user.phone,
      customer_email: user.email || null,
      delivery_method: deliveryMethod,
      delivery_zone_id: zone ? zone.id : null,
      delivery_zone_name: zoneName,
      delivery_address: address,
      customer_lat: customerLat,
      customer_lng: customerLng,
      delivery_notes: body.delivery_notes ? String(body.delivery_notes).trim() : null,
      tailor_workshop_name: tailorWorkshopName,
      tailor_phone: tailorPhone,
      estimated_delivery_date: estimatedDeliveryDate,
      cancellation_request: null,
      courier_id: null,
      courier_name: null,
      courier_phone: null,
      courier_lat: null,
      courier_lng: null,
      payment_method: paymentMethod,
      payment_status: "SIMULATED_PAID",
      subtotal_fcfa: subtotal,
      delivery_fee_fcfa: deliveryFee,
      total_fcfa: subtotal + deliveryFee,
      stock_deducted: true,
      started_at: null,
      delivered_at: null,
      cancelled_at: null,
      created_at: now,
      updated_at: now,
      items: orderItems,
      status_history: [
        {
          id: crypto.randomUUID(),
          previous_status: null,
          new_status: "VALIDATED",
          new_status_label: STATUS_LABELS.VALIDATED,
          comment: `Paiement simulé (${paymentLabel}) validé — stock déduit automatiquement.`,
          created_at: now,
        },
      ],
    };

    db.orders.unshift(newOrder);
    saveDb(db);
    return sendJson(res, 201, newOrder);
  }

  if (req.method === "GET" && pathname === "/api/v1/orders/my") {
    const user = verifyJwt(req, db);
    if (!user) return sendJson(res, 401, { detail: "Veuillez vous connecter pour voir vos commandes." });
    const myOrders = db.orders.filter(
      (o) => o.user_id === user.id || phoneMatches(o.customer_phone, user.phone)
    );
    return sendJson(res, 200, myOrders);
  }

  if (req.method === "POST" && pathname.match(/^\/api\/v1\/orders\/[^/]+\/cancel$/)) {
    const user = verifyJwt(req, db);
    if (!user) return sendJson(res, 401, { detail: "Authentification requise." });
    if (user.role !== "ADMIN") {
      return sendJson(res, 403, {
        detail:
          "Seul un administrateur peut annuler une commande. Envoyez une demande d'annulation avant la préparation du tissu.",
      });
    }
    const id = pathname.split("/")[4];
    const order = db.orders.find((o) => o.id === id);
    if (!order) return sendJson(res, 404, { detail: "Commande introuvable." });

    if (order.status === "COMPLETED" || order.status === "CANCELLED") {
      return sendJson(res, 409, { detail: "Cette commande ne peut plus être annulée." });
    }

    const prev = order.status;
    const now = new Date().toISOString();
    restoreOrderStock(db, order);
    order.status = "CANCELLED";
    order.status_label = STATUS_LABELS.CANCELLED;
    order.cancelled_at = now;
    order.updated_at = now;
    if (order.cancellation_request && order.cancellation_request.status === "PENDING") {
      order.cancellation_request.status = "APPROVED";
      order.cancellation_request.resolved_at = now;
    }
    order.status_history.push({
      id: crypto.randomUUID(),
      previous_status: prev,
      new_status: "CANCELLED",
      new_status_label: STATUS_LABELS.CANCELLED,
      comment: "Commande annulée par l'administrateur — stock remis en disponibilité.",
      created_at: now,
    });
    saveDb(db);
    return sendJson(res, 200, order);
  }

  if (req.method === "POST" && pathname.match(/^\/api\/v1\/orders\/[^/]+\/cancel-request$/)) {
    const user = verifyJwt(req, db);
    if (!user) return sendJson(res, 401, { detail: "Authentification requise." });
    const id = pathname.split("/")[4];
    const order = db.orders.find((o) => o.id === id);
    if (!order) return sendJson(res, 404, { detail: "Commande introuvable." });

    const isOwner = order.user_id === user.id || phoneMatches(order.customer_phone, user.phone);
    if (!isOwner) {
      return sendJson(res, 403, { detail: "Vous ne pouvez demander l'annulation que de vos propres commandes." });
    }
    if (order.status !== "VALIDATED") {
      return sendJson(res, 409, {
        detail: "Impossible de demander l'annulation : la boutique a déjà préparé ou expédié votre tissu.",
      });
    }
    if (order.cancellation_request && order.cancellation_request.status === "PENDING") {
      return sendJson(res, 409, {
        detail: "Une demande d'annulation est déjà en attente de validation par la boutique.",
      });
    }

    const body = await readBody(req);
    const reason = String(body.reason || "").trim();
    if (reason.length < 3) {
      return sendJson(res, 400, { detail: "Veuillez indiquer la raison de votre demande d'annulation." });
    }

    const now = new Date().toISOString();
    order.cancellation_request = {
      status: "PENDING",
      reason,
      requested_at: now,
      resolved_at: null,
    };
    order.updated_at = now;
    order.status_history.push({
      id: crypto.randomUUID(),
      previous_status: order.status,
      new_status: order.status,
      new_status_label: order.status_label,
      comment: `Demande d'annulation envoyée par le client : « ${reason} ».`,
      created_at: now,
    });
    saveDb(db);
    return sendJson(res, 200, order);
  }

  if (req.method === "POST" && pathname.match(/^\/api\/v1\/orders\/[^/]+\/review$/)) {
    const user = verifyJwt(req, db);
    if (!user) return sendJson(res, 401, { detail: "Authentification requise." });
    const id = pathname.split("/")[4];
    const order = db.orders.find((o) => o.id === id);
    if (!order) return sendJson(res, 404, { detail: "Commande introuvable." });

    const isOwner = order.user_id === user.id || phoneMatches(order.customer_phone, user.phone);
    if (!isOwner && user.role !== "ADMIN") {
      return sendJson(res, 403, { detail: "Accès non autorisé." });
    }
    if (order.status !== "COMPLETED") {
      return sendJson(res, 409, {
        detail: "Vous pourrez évaluer la livraison et le produit une fois la commande terminée.",
      });
    }

    const body = await readBody(req);
    const deliveryRating = Math.min(5, Math.max(1, Math.round(Number(body.delivery_rating || 5))));
    const productRating = Math.min(5, Math.max(1, Math.round(Number(body.product_rating || 5))));
    const comment = body.comment ? String(body.comment).trim() : null;

    order.review = {
      delivery_rating: deliveryRating,
      product_rating: productRating,
      comment: comment || null,
      created_at: new Date().toISOString(),
    };
    order.updated_at = order.review.created_at;
    saveDb(db);
    return sendJson(res, 200, order);
  }

  // --- ESPACE LIVREUR ---
  if (req.method === "GET" && pathname === "/api/v1/courier/orders") {
    const user = verifyJwt(req, db);
    if (!user || !["COURIER", "ADMIN"].includes(user.role)) {
      return sendJson(res, 403, { detail: "Accès réservé aux livreurs." });
    }
    const list = db.orders.filter(
      (o) =>
        (o.delivery_method === "HOME_DELIVERY" || o.delivery_method === "TAILOR_DELIVERY") &&
        (((o.status === "VALIDATED" || o.status === "PREPARED") &&
          (!o.courier_id || o.courier_id === user.id)) ||
          o.courier_id === user.id)
    );
    return sendJson(res, 200, list);
  }

  if (req.method === "POST" && pathname.match(/^\/api\/v1\/courier\/orders\/[^/]+\/start$/)) {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "COURIER") {
      return sendJson(res, 403, { detail: "Accès réservé aux livreurs." });
    }
    const id = pathname.split("/")[5];
    const order = db.orders.find((o) => o.id === id);
    if (!order) return sendJson(res, 404, { detail: "Course introuvable." });
    if (order.status !== "VALIDATED" && order.status !== "PREPARED") {
      return sendJson(res, 409, {
        detail: "Cette course doit être à l'état « Validé » ou « Préparé par la boutique ».",
      });
    }
    const prev = order.status;
    const body = await readBody(req);
    const now = new Date().toISOString();
    order.status = "IN_TRANSIT";
    order.status_label = STATUS_LABELS.IN_TRANSIT;
    order.courier_id = user.id;
    order.courier_name = `${user.first_name} ${user.last_name}`.trim();
    order.courier_phone = user.phone;
    order.courier_lat = body.courier_lat != null ? Number(body.courier_lat) : STORE_LOCATION.lat;
    order.courier_lng = body.courier_lng != null ? Number(body.courier_lng) : STORE_LOCATION.lng;
    order.started_at = now;
    order.updated_at = now;
    order.status_history.push({
      id: crypto.randomUUID(),
      previous_status: prev,
      new_status: "IN_TRANSIT",
      new_status_label: STATUS_LABELS.IN_TRANSIT,
      comment: `Course démarrée par ${order.courier_name} (${order.courier_phone}).`,
      created_at: now,
    });
    saveDb(db);
    return sendJson(res, 200, order);
  }

  if (req.method === "POST" && pathname.match(/^\/api\/v1\/courier\/orders\/[^/]+\/complete$/)) {
    const user = verifyJwt(req, db);
    if (!user || !["COURIER", "ADMIN"].includes(user.role)) {
      return sendJson(res, 403, { detail: "Accès réservé aux livreurs." });
    }
    const id = pathname.split("/")[5];
    const order = db.orders.find((o) => o.id === id);
    if (!order) return sendJson(res, 404, { detail: "Course introuvable." });
    if (order.status !== "IN_TRANSIT") {
      return sendJson(res, 409, { detail: "La course doit d'abord être en cours d'expédition." });
    }
    const now = new Date().toISOString();
    order.status = "COMPLETED";
    order.status_label = STATUS_LABELS.COMPLETED;
    order.delivered_at = now;
    order.updated_at = now;
    order.status_history.push({
      id: crypto.randomUUID(),
      previous_status: "IN_TRANSIT",
      new_status: "COMPLETED",
      new_status_label: STATUS_LABELS.COMPLETED,
      comment: `Livraison remise par ${user.first_name} ${user.last_name}.`,
      created_at: now,
    });
    saveDb(db);
    return sendJson(res, 200, order);
  }

  // --- ADMIN GLOBAL : STATS, COMMANDES, UTILISATEURS ---
  if (req.method === "GET" && pathname === "/api/v1/admin/stats") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });

    const validOrders = db.orders.filter((o) => o.status !== "CANCELLED");
    const revenueFcfa = validOrders.reduce((acc, o) => acc + Number(o.total_fcfa || 0), 0);
    const totalViews = db.products.reduce((acc, p) => acc + Number(p.views_count || 0), 0);

    const statusCounts = { VALIDATED: 0, PREPARED: 0, IN_TRANSIT: 0, COMPLETED: 0, CANCELLED: 0 };
    const paymentBreakdown = { WAVE: 0, MAXIT: 0, CARD: 0 };
    const deliveryBreakdown = { HOME_DELIVERY: 0, TAILOR_DELIVERY: 0, PICKUP: 0 };
    let pendingCancellationsCount = 0;
    let reviewsCount = 0;
    let deliveryRatingSum = 0;
    let productRatingSum = 0;

    const productSalesMap = {};
    for (const o of db.orders) {
      if (statusCounts[o.status] !== undefined) statusCounts[o.status]++;
      if (o.cancellation_request && o.cancellation_request.status === "PENDING") {
        pendingCancellationsCount++;
      }
      if (o.review) {
        reviewsCount++;
        deliveryRatingSum += Number(o.review.delivery_rating || 0);
        productRatingSum += Number(o.review.product_rating || 0);
      }
      if (o.status !== "CANCELLED") {
        if (paymentBreakdown[o.payment_method] !== undefined) paymentBreakdown[o.payment_method]++;
        if (deliveryBreakdown[o.delivery_method] !== undefined) deliveryBreakdown[o.delivery_method]++;
        for (const it of o.items || []) {
          if (!productSalesMap[it.product_id]) {
            productSalesMap[it.product_id] = { sold_qty: 0, revenue_fcfa: 0 };
          }
          productSalesMap[it.product_id].sold_qty += Number(it.quantity || 0);
          productSalesMap[it.product_id].revenue_fcfa += Number(it.line_total_fcfa || 0);
        }
      }
    }

    const productStats = db.products
      .map((p) => {
        const sales = productSalesMap[p.id] || { sold_qty: 0, revenue_fcfa: 0 };
        const cat = db.categories.find((c) => c.id === p.category_id);
        return {
          id: p.id,
          name: p.name,
          sku: p.sku,
          category_name: cat ? cat.name : "—",
          image_url: p.images?.[0]?.image_url || "",
          price_fcfa: Number(p.price_fcfa),
          unit_label: p.unit_label,
          min_order_qty: Number(p.min_order_qty),
          stock_quantity: Number(p.stock_quantity),
          views_count: Number(p.views_count || 0),
          sold_qty: Number(sales.sold_qty.toFixed(2)),
          revenue_fcfa: sales.revenue_fcfa,
        };
      })
      .sort((a, b) => b.views_count - a.views_count);

    const avgDeliveryRating = reviewsCount > 0 ? Number((deliveryRatingSum / reviewsCount).toFixed(1)) : null;
    const avgProductRating = reviewsCount > 0 ? Number((productRatingSum / reviewsCount).toFixed(1)) : null;
    const satisfactionAvg = reviewsCount > 0 ? Number((((deliveryRatingSum + productRatingSum) / (2 * reviewsCount))).toFixed(1)) : null;

    return sendJson(res, 200, {
      revenue_fcfa: revenueFcfa,
      total_orders: db.orders.length,
      total_views: totalViews,
      total_products: db.products.length,
      low_stock_products: db.products.filter(
        (p) => Number(p.stock_quantity) <= Number(p.low_stock_threshold || 5)
      ).length,
      pending_cancellations_count: pendingCancellationsCount,
      clients_count: db.users.filter((u) => u.role === "CLIENT").length,
      couriers_count: db.users.filter((u) => u.role === "COURIER").length,
      reviews_count: reviewsCount,
      avg_delivery_rating: avgDeliveryRating,
      avg_product_rating: avgProductRating,
      satisfaction_avg: satisfactionAvg,
      status_counts: statusCounts,
      payment_breakdown: paymentBreakdown,
      delivery_breakdown: deliveryBreakdown,
      product_stats: productStats,
    });
  }

  if (req.method === "GET" && pathname === "/api/v1/admin/orders") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const statusFilter = parsedUrl.searchParams.get("status");
    const list = statusFilter ? db.orders.filter((o) => o.status === statusFilter) : db.orders;
    return sendJson(res, 200, list);
  }

  if (req.method === "PATCH" && pathname.match(/^\/api\/v1\/admin\/orders\/[^/]+$/)) {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const id = pathname.split("/")[5];
    const order = db.orders.find((o) => o.id === id);
    if (!order) return sendJson(res, 404, { detail: "Commande introuvable." });

    const body = await readBody(req);
    const prev = order.status;
    const now = new Date().toISOString();

    if (body.estimated_delivery_date !== undefined) {
      order.estimated_delivery_date = body.estimated_delivery_date || null;
    }

    if (body.courier_id !== undefined) {
      if (!body.courier_id) {
        order.courier_id = null;
        order.courier_name = null;
        order.courier_phone = null;
      } else {
        const courier = db.users.find((u) => u.id === body.courier_id && u.role === "COURIER");
        if (courier) {
          order.courier_id = courier.id;
          order.courier_name = `${courier.first_name} ${courier.last_name}`.trim();
          order.courier_phone = courier.phone;
        }
      }
    }

    if (body.cancellation_decision === "APPROVE") {
      if (order.status !== "CANCELLED") {
        restoreOrderStock(db, order);
        order.status = "CANCELLED";
        order.status_label = STATUS_LABELS.CANCELLED;
        order.cancelled_at = now;
      }
      if (order.cancellation_request) {
        order.cancellation_request.status = "APPROVED";
        order.cancellation_request.resolved_at = now;
      }
      order.status_history.push({
        id: crypto.randomUUID(),
        previous_status: prev,
        new_status: "CANCELLED",
        new_status_label: STATUS_LABELS.CANCELLED,
        comment: body.comment || "Demande d'annulation approuvée par l'administrateur — stock restauré.",
        created_at: now,
      });
    } else if (body.cancellation_decision === "REJECT") {
      if (order.cancellation_request) {
        order.cancellation_request.status = "REJECTED";
        order.cancellation_request.resolved_at = now;
      }
      order.status_history.push({
        id: crypto.randomUUID(),
        previous_status: prev,
        new_status: prev,
        new_status_label: STATUS_LABELS[prev] || prev,
        comment: body.comment || "Demande d'annulation refusée par l'administrateur.",
        created_at: now,
      });
    } else if (body.status && STATUS_LABELS[body.status] && body.status !== prev) {
      if (body.status === "CANCELLED") {
        restoreOrderStock(db, order);
        order.cancelled_at = now;
        if (order.cancellation_request && order.cancellation_request.status === "PENDING") {
          order.cancellation_request.status = "APPROVED";
          order.cancellation_request.resolved_at = now;
        }
      }
      if (body.status === "IN_TRANSIT" && !order.started_at) order.started_at = now;
      if (body.status === "COMPLETED" && !order.delivered_at) order.delivered_at = now;
      order.status = body.status;
      order.status_label = STATUS_LABELS[body.status];
      order.status_history.push({
        id: crypto.randomUUID(),
        previous_status: prev,
        new_status: body.status,
        new_status_label: STATUS_LABELS[body.status],
        comment: body.comment || `Statut mis à jour vers « ${STATUS_LABELS[body.status]} » par l'administration.`,
        created_at: now,
      });
    }

    order.updated_at = now;
    saveDb(db);
    return sendJson(res, 200, order);
  }

  if (req.method === "GET" && pathname === "/api/v1/admin/users") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const roleFilter = parsedUrl.searchParams.get("role");
    const list = (roleFilter ? db.users.filter((u) => u.role === roleFilter) : db.users).map((u) => {
      const safe = sanitizeUser(u);
      const assigned = db.orders.filter((o) => o.courier_id === u.id);
      return {
        ...safe,
        completed_deliveries: assigned.filter((o) => o.status === "COMPLETED").length,
        active_deliveries: assigned.filter((o) => o.status === "IN_TRANSIT").length,
      };
    });
    return sendJson(res, 200, list);
  }

  if (req.method === "POST" && pathname === "/api/v1/admin/users") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const body = await readBody(req);
    const firstName = String(body.first_name || "").trim();
    const lastName = String(body.last_name || "").trim();
    const phone = normalizePhone(body.phone);
    const role = ["COURIER", "ADMIN", "CLIENT"].includes(body.role) ? body.role : "COURIER";
    const password = String(body.password || "livreur1234");

    if (!firstName || !lastName || !phone) {
      return sendJson(res, 400, { detail: "Prénom, nom et téléphone sont requis." });
    }
    if (db.users.some((u) => phoneMatches(phone, u.phone) && u.role === role)) {
      return sendJson(res, 409, { detail: "Un compte avec ce numéro existe déjà pour ce rôle." });
    }

    const created = {
      id: `u-${role.toLowerCase()}-${crypto.randomBytes(4).toString("hex")}`,
      first_name: firstName,
      last_name: lastName,
      phone,
      email: body.email ? String(body.email).trim().toLowerCase() : null,
      password,
      role,
      special_admin_id: role === "ADMIN" ? String(body.special_admin_id || DEFAULT_ADMIN_SPECIAL_ID).toUpperCase() : null,
      is_active: body.is_active !== false,
      last_login_at: null,
      created_at: new Date().toISOString(),
    };
    db.users.push(created);
    saveDb(db);
    return sendJson(res, 201, sanitizeUser(created));
  }

  if (req.method === "PATCH" && pathname.match(/^\/api\/v1\/admin\/users\/[^/]+\/status$/)) {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const id = pathname.split("/")[5];
    const target = db.users.find((u) => u.id === id);
    if (!target) return sendJson(res, 404, { detail: "Compte utilisateur introuvable." });
    const body = await readBody(req);
    target.is_active = Boolean(body.is_active);
    saveDb(db);
    const assigned = db.orders.filter((o) => o.courier_id === target.id);
    return sendJson(res, 200, {
      ...sanitizeUser(target),
      completed_deliveries: assigned.filter((o) => o.status === "COMPLETED").length,
      active_deliveries: assigned.filter((o) => o.status === "IN_TRANSIT").length,
    });
  }

  if (req.method === "POST" && pathname === "/api/v1/admin/reset-demo") {
    const user = verifyJwt(req, db);
    if (!user || user.role !== "ADMIN") return sendJson(res, 403, { detail: "Accès réservé à l'administration." });
    const fresh = createInitialSeed();
    saveDb(fresh);
    return sendJson(res, 200, { reset: true });
  }

  return sendJson(res, 404, { detail: `Route non trouvée : ${req.method} ${pathname}` });
});

server.listen(PORT, () => {
  console.log(`[Sama Sagnsé API v2] Serveur dual-stack actif sur http://localhost:${PORT}`);
  console.log(`[Sama Sagnsé API v2] Docs : http://localhost:${PORT}/docs`);
  console.log(`[Sama Sagnsé API v2] Admin spécial ID : ${DEFAULT_ADMIN_SPECIAL_ID} | Tél : 770000000 | MDP : admin1234`);
});
