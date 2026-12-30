import type {
  AdminStats,
  AuthSession,
  Category,
  DeliveryMethod,
  DeliveryZone,
  ImageAspectType,
  Order,
  OrderStatus,
  Product,
  RegisterResponse,
  SimulatedPaymentMethod,
  User,
  UserRole,
} from "../types";

const API_BASE = import.meta.env.VITE_API_BASE_URL || "/api/v1";
export const AUTH_STORAGE_KEY = "sama_sagnse_auth_v2";

function getToken(): string | null {
  try {
    const raw = localStorage.getItem(AUTH_STORAGE_KEY);
    if (!raw) return null;
    return (JSON.parse(raw) as AuthSession).access_token;
  } catch {
    return null;
  }
}

async function request<T>(path: string, options: RequestInit = {}): Promise<T> {
  const token = getToken();
  const headers: Record<string, string> = {
    ...(options.headers as Record<string, string>),
  };
  if (!(options.body instanceof FormData) && !headers["Content-Type"]) {
    headers["Content-Type"] = "application/json";
  }
  if (token) {
    headers["Authorization"] = `Bearer ${token}`;
  }

  let res: Response;
  try {
    res = await fetch(`${API_BASE}${path}`, { ...options, headers });
  } catch {
    throw new Error(
      "Impossible de joindre le serveur API Sama Sagnsé (port 8008). Vérifiez qu'il est bien démarré."
    );
  }

  if (res.status === 204) {
    return undefined as T;
  }

  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(data.detail || `Erreur serveur (HTTP ${res.status})`);
  }
  return data as T;
}

function normalizeProduct(p: Product): Product {
  const minQty = Number(p.min_order_qty || 1);
  const stock = Number(p.stock_quantity || 0);
  const threshold = Number(p.low_stock_threshold || 5);
  return {
    ...p,
    min_order_qty: minQty,
    qty_step: Number(p.qty_step || 0.5),
    stock_quantity: stock,
    low_stock_threshold: threshold,
    price_fcfa: Number(p.price_fcfa || 0),
    views_count: Number(p.views_count || 0),
    in_stock: stock >= minQty,
    is_low_stock: stock > 0 && stock <= threshold,
  };
}

export const api = {
  // ---------------- AUTHENTIFICATION (TELEPHONE + ROLE) ----------------
  async register(payload: {
    first_name: string;
    last_name: string;
    phone: string;
    password: string;
    email?: string;
    role: "CLIENT" | "COURIER";
  }): Promise<RegisterResponse> {
    const res = await request<RegisterResponse>("/auth/register", {
      method: "POST",
      body: JSON.stringify({
        ...payload,
        email: payload.email?.trim() || undefined,
      }),
    });
    if ("access_token" in res && res.access_token) {
      localStorage.setItem(AUTH_STORAGE_KEY, JSON.stringify(res));
    }
    return res;
  },

  async login(payload: {
    phone: string;
    password: string;
    role: UserRole;
    special_admin_id?: string;
  }): Promise<AuthSession> {
    const session = await request<AuthSession>("/auth/login", {
      method: "POST",
      body: JSON.stringify(payload),
    });
    localStorage.setItem(AUTH_STORAGE_KEY, JSON.stringify(session));
    return session;
  },

  async getMe(): Promise<User> {
    return request<User>("/auth/me");
  },

  // ---------------- CATALOGUE & VUES PRODUIT ----------------
  async getCategories(): Promise<Category[]> {
    return request<Category[]>("/catalog/categories");
  },

  async getProducts(params?: {
    categorySlug?: string;
    color?: string;
    inStockOnly?: boolean;
    search?: string;
  }): Promise<Product[]> {
    const qs = new URLSearchParams();
    if (params?.categorySlug) qs.set("category_slug", params.categorySlug);
    if (params?.color) qs.set("color", params.color);
    if (params?.inStockOnly) qs.set("in_stock_only", "true");
    if (params?.search) qs.set("search", params.search);
    const data = await request<{ total: number; items: Product[] }>(
      `/catalog/products?${qs.toString()}`
    );
    return data.items.map(normalizeProduct);
  },

  async getProductBySlug(slug: string): Promise<Product> {
    const prod = await request<Product>(
      `/catalog/products/${encodeURIComponent(slug)}`
    );
    return normalizeProduct(prod);
  },

  async recordProductView(productId: string): Promise<{ id: string; views_count: number }> {
    return request<{ id: string; views_count: number }>(
      `/catalog/products/${encodeURIComponent(productId)}/view`,
      { method: "POST" }
    );
  },

  // ---------------- ZONES DE LIVRAISON ----------------
  async getDeliveryZones(): Promise<DeliveryZone[]> {
    return request<DeliveryZone[]>("/delivery/zones");
  },

  // ---------------- COMMANDES CLIENT CONNECTÉ ----------------
  async createOrder(payload: {
    delivery_method: DeliveryMethod;
    delivery_zone_id?: string | null;
    delivery_address: string;
    customer_lat?: number | null;
    customer_lng?: number | null;
    tailor_workshop_name?: string;
    tailor_phone?: string;
    delivery_notes?: string;
    payment_method: SimulatedPaymentMethod;
    items: { product_id: string; quantity: number }[];
  }): Promise<Order> {
    return request<Order>("/orders", {
      method: "POST",
      body: JSON.stringify(payload),
    });
  },

  async getMyOrders(): Promise<Order[]> {
    return request<Order[]>("/orders/my");
  },

  async cancelOrder(orderId: string): Promise<Order> {
    return request<Order>(`/orders/${encodeURIComponent(orderId)}/cancel`, {
      method: "POST",
    });
  },

  async requestOrderCancellation(
    orderId: string,
    reason: string
  ): Promise<Order> {
    return request<Order>(
      `/orders/${encodeURIComponent(orderId)}/cancel-request`,
      {
        method: "POST",
        body: JSON.stringify({ reason }),
      }
    );
  },

  async submitOrderReview(
    orderId: string,
    payload: {
      delivery_rating: number;
      product_rating: number;
      comment?: string;
    }
  ): Promise<Order> {
    return request<Order>(`/orders/${encodeURIComponent(orderId)}/review`, {
      method: "POST",
      body: JSON.stringify(payload),
    });
  },

  // ---------------- ESPACE LIVREUR ----------------
  async getCourierOrders(): Promise<Order[]> {
    return request<Order[]>("/courier/orders");
  },

  async startCourierDelivery(
    orderId: string,
    coords?: { courier_lat: number; courier_lng: number }
  ): Promise<Order> {
    return request<Order>(
      `/courier/orders/${encodeURIComponent(orderId)}/start`,
      {
        method: "POST",
        body: JSON.stringify(coords || {}),
      }
    );
  },

  async completeCourierDelivery(orderId: string): Promise<Order> {
    return request<Order>(
      `/courier/orders/${encodeURIComponent(orderId)}/complete`,
      { method: "POST" }
    );
  },

  // ---------------- ADMIN SAMA SAGNSÉ (STATS + CRUD) ----------------
  async getAdminStats(): Promise<AdminStats> {
    return request<AdminStats>("/admin/stats");
  },

  async adminGetProducts(): Promise<Product[]> {
    const data = await request<{ total: number; items: Product[] }>(
      "/catalog/admin/products"
    );
    return data.items.map(normalizeProduct);
  },

  async adminCreateProduct(payload: {
    category_id: string;
    sku: string;
    name: string;
    short_description?: string;
    description?: string;
    material?: string;
    width_cm?: number;
    origin?: string;
    colors?: string[];
    videos?: string[];
    price_fcfa: number;
    unit_label: string;
    min_order_qty: number;
    qty_step: number;
    stock_quantity: number;
    low_stock_threshold?: number;
    is_new_arrival?: boolean;
    is_featured?: boolean;
    is_active?: boolean;
    images: Array<{
      image_url: string;
      alt_text?: string;
      aspect_type: ImageAspectType;
      is_primary: boolean;
      display_order: number;
    }>;
  }): Promise<Product> {
    const prod = await request<Product>("/catalog/admin/products", {
      method: "POST",
      body: JSON.stringify(payload),
    });
    return normalizeProduct(prod);
  },

  async adminUpdateProduct(
    productId: string,
    patch: Partial<{
      category_id: string;
      sku: string;
      name: string;
      short_description: string;
      description: string;
      material: string;
      width_cm: number;
      origin: string;
      colors: string[];
      videos: string[];
      price_fcfa: number;
      unit_label: string;
      min_order_qty: number;
      qty_step: number;
      stock_quantity: number;
      low_stock_threshold: number;
      is_new_arrival: boolean;
      is_featured: boolean;
      is_active: boolean;
      images: Array<{
        image_url: string;
        alt_text?: string;
        aspect_type: ImageAspectType;
        is_primary: boolean;
        display_order: number;
      }>;
    }>
  ): Promise<Product> {
    const prod = await request<Product>(
      `/catalog/admin/products/${encodeURIComponent(productId)}`,
      {
        method: "PATCH",
        body: JSON.stringify(patch),
      }
    );
    return normalizeProduct(prod);
  },

  async adminDeleteProduct(productId: string): Promise<void> {
    return request<void>(
      `/catalog/admin/products/${encodeURIComponent(productId)}`,
      { method: "DELETE" }
    );
  },

  async adminGetOrders(status?: OrderStatus): Promise<Order[]> {
    const qs = status ? `?status=${status}` : "";
    return request<Order[]>(`/admin/orders${qs}`);
  },

  async adminUpdateOrder(
    orderId: string,
    patch: {
      status?: OrderStatus;
      courier_id?: string | null;
      estimated_delivery_date?: string | null;
      cancellation_decision?: "APPROVE" | "REJECT";
      comment?: string;
    }
  ): Promise<Order> {
    return request<Order>(`/admin/orders/${encodeURIComponent(orderId)}`, {
      method: "PATCH",
      body: JSON.stringify(patch),
    });
  },

  async adminGetUsers(role?: UserRole): Promise<User[]> {
    const qs = role ? `?role=${role}` : "";
    return request<User[]>(`/admin/users${qs}`);
  },

  async adminCreateUser(payload: {
    first_name: string;
    last_name: string;
    phone: string;
    password: string;
    email?: string;
    role: UserRole;
    special_admin_id?: string;
    is_active?: boolean;
  }): Promise<User> {
    return request<User>("/admin/users", {
      method: "POST",
      body: JSON.stringify({ ...payload, is_active: payload.is_active ?? true }),
    });
  },

  async adminSetUserActive(userId: string, is_active: boolean): Promise<User> {
    return request<User>(`/admin/users/${encodeURIComponent(userId)}/status`, {
      method: "PATCH",
      body: JSON.stringify({ is_active }),
    });
  },

  async adminGetZones(): Promise<DeliveryZone[]> {
    return request<DeliveryZone[]>("/delivery/admin/zones");
  },

  async adminUpdateZone(
    zoneId: string,
    patch: Partial<Pick<DeliveryZone, "fee_fcfa" | "estimated_delay" | "is_active">>
  ): Promise<DeliveryZone> {
    return request<DeliveryZone>(
      `/delivery/admin/zones/${encodeURIComponent(zoneId)}`,
      {
        method: "PATCH",
        body: JSON.stringify(patch),
      }
    );
  },
};
