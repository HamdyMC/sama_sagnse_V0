export type UserRole = "CLIENT" | "COURIER" | "ADMIN";

export type FabricUnit = "METER" | "COUPON" | "YARD" | "PIECE";

export type ImageAspectType = "WORN_4_5" | "TEXTURE_1_1" | "GALLERY";

export type DeliveryMethod = "PICKUP" | "HOME_DELIVERY" | "TAILOR_DELIVERY";

export type SimulatedPaymentMethod = "WAVE" | "MAXIT" | "CARD";

/**
 * Cycle de vie strict en 5 états Sama Sagnsé :
 * 1. VALIDATED   -> Validé (paiement simulé validé, stock déduit)
 * 2. PREPARED    -> Préparé par la boutique (annulation client bloquée)
 * 3. IN_TRANSIT  -> En cours d'expédition (course démarrée par le livreur)
 * 4. COMPLETED   -> Terminé (livraison ou retrait boutique effectué)
 * 5. CANCELLED   -> Annulé (stock restauré, par Admin uniquement)
 */
export type OrderStatus =
  | "VALIDATED"
  | "PREPARED"
  | "IN_TRANSIT"
  | "COMPLETED"
  | "CANCELLED";

export interface User {
  id: string;
  first_name: string;
  last_name: string;
  full_name: string;
  phone: string;
  email: string | null;
  role: UserRole;
  special_admin_id?: string | null;
  is_active: boolean;
  last_login_at?: string | null;
  created_at?: string;
  completed_deliveries?: number;
  active_deliveries?: number;
}

export interface AuthSession {
  access_token: string;
  user: User;
}

export interface PendingActivationResponse {
  pending_activation: true;
  message: string;
  user: User;
}

export type RegisterResponse = AuthSession | PendingActivationResponse;

export interface Category {
  id: string;
  name: string;
  slug: string;
  description: string | null;
  display_order: number;
  is_active: boolean;
}

export interface ProductImage {
  id: string;
  image_url: string;
  alt_text: string | null;
  aspect_type: ImageAspectType;
  is_primary: boolean;
  display_order: number;
}

export interface Product {
  id: string;
  category_id: string;
  category?: Category | null;
  sku: string;
  name: string;
  slug: string;
  short_description: string | null;
  description: string | null;
  material: string | null;
  width_cm: number | null;
  origin: string | null;
  colors?: string[];
  videos?: string[];
  price_fcfa: number;
  compare_at_fcfa: number | null;
  selling_unit: FabricUnit;
  unit_label: string;
  min_order_qty: number;
  qty_step: number;
  stock_quantity: number;
  low_stock_threshold: number;
  views_count: number;
  in_stock: boolean;
  is_low_stock: boolean;
  is_new_arrival: boolean;
  is_featured: boolean;
  is_active: boolean;
  images: ProductImage[];
  created_at: string;
  updated_at: string;
}

export interface DeliveryZone {
  id: string;
  name: string;
  slug: string;
  areas_covered: string;
  fee_fcfa: number;
  estimated_delay: string;
  display_order: number;
  is_active: boolean;
  updated_at?: string;
}

export interface CartItem {
  product: Product;
  quantity: number;
}

export interface OrderItem {
  id: string;
  product_id: string;
  product_name: string;
  product_sku: string;
  unit_label: string;
  quantity: number;
  unit_price_fcfa: number;
  line_total_fcfa: number;
}

export interface OrderStatusHistoryItem {
  id: string;
  previous_status: OrderStatus | null;
  new_status: OrderStatus;
  new_status_label: string;
  comment: string | null;
  created_at: string;
}

export interface OrderReview {
  delivery_rating: number;
  product_rating: number;
  comment: string | null;
  created_at: string;
}

export interface CancellationRequest {
  status: "PENDING" | "APPROVED" | "REJECTED";
  reason: string;
  requested_at: string;
  resolved_at: string | null;
}

export interface Order {
  id: string;
  order_number: string;
  user_id: string;
  status: OrderStatus;
  status_label: string;
  customer_first_name: string;
  customer_last_name: string;
  customer_full_name: string;
  customer_phone: string;
  customer_email?: string | null;
  delivery_method: DeliveryMethod;
  delivery_zone_id: string | null;
  delivery_zone_name: string;
  delivery_address: string;
  customer_lat: number | null;
  customer_lng: number | null;
  tailor_workshop_name?: string | null;
  tailor_phone?: string | null;
  estimated_delivery_date?: string | null;
  cancellation_request?: CancellationRequest | null;
  delivery_notes: string | null;
  courier_id: string | null;
  courier_name: string | null;
  courier_phone: string | null;
  courier_lat: number | null;
  courier_lng: number | null;
  payment_method: SimulatedPaymentMethod;
  payment_status: string;
  subtotal_fcfa: number;
  delivery_fee_fcfa: number;
  total_fcfa: number;
  stock_deducted: boolean;
  started_at: string | null;
  delivered_at: string | null;
  cancelled_at: string | null;
  created_at: string;
  updated_at: string;
  items: OrderItem[];
  status_history: OrderStatusHistoryItem[];
  review?: OrderReview | null;
}

export interface AdminProductStat {
  id: string;
  name: string;
  sku: string;
  category_name: string;
  image_url: string;
  price_fcfa: number;
  unit_label: string;
  min_order_qty: number;
  stock_quantity: number;
  views_count: number;
  sold_qty: number;
  revenue_fcfa: number;
}

export interface AdminStats {
  revenue_fcfa: number;
  total_orders: number;
  total_views: number;
  total_products: number;
  low_stock_products: number;
  pending_cancellations_count?: number;
  clients_count: number;
  couriers_count: number;
  reviews_count?: number;
  avg_delivery_rating?: number | null;
  avg_product_rating?: number | null;
  satisfaction_avg?: number | null;
  status_counts: Record<OrderStatus, number>;
  payment_breakdown: Record<SimulatedPaymentMethod, number>;
  delivery_breakdown: Record<DeliveryMethod, number>;
  product_stats: AdminProductStat[];
}

export const STORE_COORDS = {
  lat: 14.6716,
  lng: -17.4381,
  name: "Boutique Sama Sagnsé — Dakar Plateau",
  address: "Rue Félix Faure × Avenue Lamine Guèye, Dakar Plateau, Sénégal",
};

export const ORDER_STATUS_META: Record<
  OrderStatus,
  { label: string; badgeClass: string; dotClass: string; description: string }
> = {
  VALIDATED: {
    label: "Validé",
    badgeClass: "bg-[#C69C4E]/15 text-[#1C1A19] border-[#C69C4E]/45",
    dotClass: "bg-[#C69C4E]",
    description: "Commande confirmée et en attente de préparation.",
  },
  PREPARED: {
    label: "Préparé par la boutique",
    badgeClass: "bg-[#B8862E]/15 text-[#8A5A10] border-[#B8862E]/40",
    dotClass: "bg-[#B8862E]",
    description: "Votre tissu est coupé, emballé et prêt pour expédition ou retrait.",
  },
  IN_TRANSIT: {
    label: "En cours d'expédition",
    badgeClass: "bg-[#D9822B]/14 text-[#D9822B] border-[#D9822B]/35",
    dotClass: "bg-[#D9822B]",
    description: "Le livreur a commencé la course vers votre position.",
  },
  COMPLETED: {
    label: "Terminé",
    badgeClass: "bg-[#2E6F4E]/14 text-[#2E6F4E] border-[#2E6F4E]/35",
    dotClass: "bg-[#2E6F4E]",
    description: "Livraison remise au client ou retrait boutique effectué.",
  },
  CANCELLED: {
    label: "Annulé",
    badgeClass: "bg-[#A62C2B]/12 text-[#A62C2B] border-[#A62C2B]/30",
    dotClass: "bg-[#A62C2B]",
    description: "Commande annulée et stock remis en disponibilité.",
  },
};

export const PAYMENT_METHOD_LABEL: Record<SimulatedPaymentMethod, string> = {
  WAVE: "Wave Mobile Money",
  MAXIT: "Max It (Orange Money)",
  CARD: "Carte bancaire",
};

export function formatFcfa(amount: number): string {
  return `${Math.round(amount).toLocaleString("fr-FR")} FCFA`;
}

export function formatDateFr(isoDate?: string | null): string {
  if (!isoDate) return "—";
  const parts = isoDate.split("T")[0].split("-");
  if (parts.length === 3) {
    return `${parts[2]}/${parts[1]}/${parts[0]}`;
  }
  return isoDate;
}

export function resolveZoneSlugForCoords(
  lat: number,
  lng: number
): string {
  const km = haversineDistanceKm(STORE_COORDS.lat, STORE_COORDS.lng, lat, lng);
  if (km <= 11) return "dakar-centre";
  if (km <= 20) return "dakar-banlieue";
  if (km <= 38) return "rufisque-diamniadio";
  if (km <= 95) return "thies-petite-cote";
  return "autres-regions-senegal";
}

export function coordsForZoneSlug(slug: string): {
  lat: number;
  lng: number;
  label: string;
} {
  switch (slug) {
    case "dakar-banlieue":
      return { lat: 14.7603, lng: -17.41, label: "Pikine / Parcelles, Dakar" };
    case "rufisque-diamniadio":
      return { lat: 14.7167, lng: -17.2667, label: "Rufisque, Sénégal" };
    case "thies-petite-cote":
      return { lat: 14.791, lng: -16.9359, label: "Thiès, Sénégal" };
    case "autres-regions-senegal":
      return { lat: 14.15, lng: -16.07, label: "Régions du Sénégal" };
    default:
      return { lat: 14.7065, lng: -17.4728, label: "Dakar Centre & Plateau" };
  }
}

export function haversineDistanceKm(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number
): number {
  const R = 6371;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}
