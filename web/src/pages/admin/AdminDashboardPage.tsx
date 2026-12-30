import { useEffect, useState, type FormEvent } from "react";
import { Navigate, useNavigate } from "react-router-dom";
import {
  AlertTriangle,
  BarChart3,
  Bike,
  ChevronRight,
  Eye,
  ImagePlus,
  Layers,
  LogOut,
  Pencil,
  Plus,
  RefreshCw,
  Search,
  ShoppingBag,
  Trash2,
} from "lucide-react";
import { useAuth } from "../../context/AuthContext";
import { api } from "../../services/api";
import {
  formatDateFr,
  formatFcfa,
  ORDER_STATUS_META,
  PAYMENT_METHOD_LABEL,
  type AdminStats,
  type Category,
  type DeliveryZone,
  type Order,
  type OrderStatus,
  type Product,
  type User,
} from "../../types";

type AdminTab = "stats" | "products" | "orders" | "team";

const ALL_STATUSES: OrderStatus[] = [
  "VALIDATED",
  "PREPARED",
  "IN_TRANSIT",
  "COMPLETED",
  "CANCELLED",
];

interface ProductFormState {
  category_id: string;
  sku: string;
  name: string;
  short_description: string;
  description: string;
  material: string;
  width_cm: number;
  origin: string;
  price_fcfa: number;
  unit_label: string;
  min_order_qty: number;
  qty_step: number;
  stock_quantity: number;
  low_stock_threshold: number;
  is_new_arrival: boolean;
  is_featured: boolean;
  is_active: boolean;
  colors_text: string;
  image_urls: string[];
  video_urls: string[];
}

function readFileAsDataUrl(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error("Lecture fichier impossible."));
    reader.onload = () => resolve(String(reader.result));
    reader.readAsDataURL(file);
  });
}

function resizeImageFileToDataUrl(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error("Lecture image impossible."));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error("Format image non reconnu."));
      img.onload = () => {
        const maxSide = 900;
        let { width, height } = img;
        if (width > maxSide || height > maxSide) {
          const ratio = Math.min(maxSide / width, maxSide / height);
          width = Math.round(width * ratio);
          height = Math.round(height * ratio);
        }
        const canvas = document.createElement("canvas");
        canvas.width = width;
        canvas.height = height;
        const ctx = canvas.getContext("2d");
        if (!ctx) {
          resolve(String(reader.result));
          return;
        }
        ctx.drawImage(img, 0, 0, width, height);
        resolve(canvas.toDataURL("image/jpeg", 0.82));
      };
      img.src = String(reader.result);
    };
    reader.readAsDataURL(file);
  });
}

const EMPTY_PRODUCT_FORM: ProductFormState = {
  category_id: "",
  sku: "",
  name: "",
  short_description: "",
  description: "",
  material: "100% Coton Damassé",
  width_cm: 140,
  origin: "Dakar / Import",
  price_fcfa: 8000,
  unit_label: "mètre",
  min_order_qty: 2,
  qty_step: 0.5,
  stock_quantity: 20,
  low_stock_threshold: 5,
  is_new_arrival: true,
  is_featured: false,
  is_active: true,
  colors_text: "",
  image_urls: ["/fabrics/fabric_1.jpg"],
  video_urls: [],
};

export function AdminDashboardPage() {
  const { session, logout } = useAuth();
  const navigate = useNavigate();

  const [activeTab, setActiveTab] = useState<AdminTab>("stats");
  const [stats, setStats] = useState<AdminStats | null>(null);
  const [categories, setCategories] = useState<Category[]>([]);
  const [products, setProducts] = useState<Product[]>([]);
  const [orders, setOrders] = useState<Order[]>([]);
  const [users, setUsers] = useState<User[]>([]);
  const [zones, setZones] = useState<DeliveryZone[]>([]);
  const [statusFilter, setStatusFilter] = useState<OrderStatus | "">("");
  const [productSearch, setProductSearch] = useState("");
  const [lowStockFilter, setLowStockFilter] = useState(false);
  const [selectedProductDetail, setSelectedProductDetail] =
    useState<Product | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Modale CRUD produit (création / édition)
  const [prodModalOpen, setProdModalOpen] = useState(false);
  const [editingProduct, setEditingProduct] = useState<Product | null>(null);
  const [prodForm, setProdForm] = useState<ProductFormState>(EMPTY_PRODUCT_FORM);

  // Modale détail/gestion commande + carte OSM
  const [selectedOrder, setSelectedOrder] = useState<Order | null>(null);

  // Formulaire ajout livreur
  const [courierForm, setCourierForm] = useState({
    first_name: "",
    last_name: "",
    phone: "",
    password: "",
  });

  const refreshAll = async () => {
    setLoading(true);
    setError(null);
    try {
      const [st, cats, prods, ords, usrs, zns] = await Promise.all([
        api.getAdminStats(),
        api.getCategories(),
        api.adminGetProducts(),
        api.adminGetOrders(),
        api.adminGetUsers(),
        api.adminGetZones(),
      ]);
      setStats(st);
      setCategories(cats);
      setProducts(prods);
      setOrders(ords);
      setUsers(usrs);
      setZones(zns);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Erreur de chargement.");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (session && session.user.role === "ADMIN") {
      refreshAll();
    }
  }, [session]);

  if (!session) return <Navigate to="/admin-ss-sn" replace />;
  if (session.user.role !== "ADMIN") {
    return (
      <Navigate
        to={session.user.role === "COURIER" ? "/livreur" : "/"}
        replace
      />
    );
  }

  const couriers = users.filter((u) => u.role === "COURIER");

  const openCreateProduct = () => {
    setEditingProduct(null);
    setProdForm({
      ...EMPTY_PRODUCT_FORM,
      category_id: categories[0]?.id || "",
      sku: `SS-NEW-${Math.floor(100 + Math.random() * 900)}`,
    });
    setProdModalOpen(true);
  };

  const openEditProduct = (prod: Product) => {
    setEditingProduct(prod);
    setProdForm({
      category_id: prod.category_id,
      sku: prod.sku,
      name: prod.name,
      short_description: prod.short_description || "",
      description: prod.description || "",
      material: prod.material || "",
      width_cm: prod.width_cm || 140,
      origin: prod.origin || "",
      price_fcfa: prod.price_fcfa,
      unit_label: prod.unit_label,
      min_order_qty: prod.min_order_qty,
      qty_step: prod.qty_step,
      stock_quantity: prod.stock_quantity,
      low_stock_threshold: prod.low_stock_threshold,
      is_new_arrival: prod.is_new_arrival,
      is_featured: prod.is_featured,
      is_active: prod.is_active,
      colors_text: (prod.colors || []).join(", "),
      image_urls: prod.images.map((i) => i.image_url),
      video_urls: [...(prod.videos || [])],
    });
    setProdModalOpen(true);
  };

  const handleSaveProduct = async (e: FormEvent) => {
    e.preventDefault();
    const colors = prodForm.colors_text
      .split(",")
      .map((s) => s.trim())
      .filter(Boolean);
    const images = (
      prodForm.image_urls.length > 0
        ? prodForm.image_urls
        : ["/fabrics/fabric_1.jpg"]
    ).map((url, idx) => ({
      image_url: url,
      alt_text: `${prodForm.name} — ${idx + 1}`,
      aspect_type: (idx === 0 ? "WORN_4_5" : "TEXTURE_1_1") as
        | "WORN_4_5"
        | "TEXTURE_1_1",
      is_primary: idx === 0,
      display_order: idx,
    }));

    if (editingProduct) {
      await api.adminUpdateProduct(editingProduct.id, {
        category_id: prodForm.category_id,
        sku: prodForm.sku,
        name: prodForm.name,
        short_description: prodForm.short_description,
        description: prodForm.description,
        material: prodForm.material,
        width_cm: Number(prodForm.width_cm),
        origin: prodForm.origin,
        colors,
        videos: prodForm.video_urls,
        price_fcfa: Number(prodForm.price_fcfa),
        unit_label: prodForm.unit_label,
        min_order_qty: Number(prodForm.min_order_qty),
        qty_step: Number(prodForm.qty_step),
        stock_quantity: Number(prodForm.stock_quantity),
        low_stock_threshold: Number(prodForm.low_stock_threshold),
        is_new_arrival: prodForm.is_new_arrival,
        is_featured: prodForm.is_featured,
        is_active: prodForm.is_active,
        images,
      });
    } else {
      await api.adminCreateProduct({
        category_id: prodForm.category_id,
        sku: prodForm.sku,
        name: prodForm.name,
        short_description: prodForm.short_description,
        description: prodForm.description,
        material: prodForm.material,
        width_cm: Number(prodForm.width_cm),
        origin: prodForm.origin,
        colors,
        videos: prodForm.video_urls,
        price_fcfa: Number(prodForm.price_fcfa),
        unit_label: prodForm.unit_label,
        min_order_qty: Number(prodForm.min_order_qty),
        qty_step: Number(prodForm.qty_step),
        stock_quantity: Number(prodForm.stock_quantity),
        low_stock_threshold: Number(prodForm.low_stock_threshold),
        is_new_arrival: prodForm.is_new_arrival,
        is_featured: prodForm.is_featured,
        is_active: prodForm.is_active,
        images,
      });
    }
    setProdModalOpen(false);
    await refreshAll();
  };

  const handleDeleteProduct = async (prod: Product) => {
    if (!window.confirm(`Supprimer définitivement « ${prod.name} » ?`)) return;
    await api.adminDeleteProduct(prod.id);
    if (selectedProductDetail?.id === prod.id) {
      setSelectedProductDetail(null);
    }
    await refreshAll();
  };

  const handleQuickStock = async (prod: Product, delta: number) => {
    const next = Math.max(0, Number((prod.stock_quantity + delta).toFixed(2)));
    await api.adminUpdateProduct(prod.id, { stock_quantity: next });
    await refreshAll();
  };

  const handleOrderPatch = async (
    orderId: string,
    patch: {
      status?: OrderStatus;
      courier_id?: string | null;
      cancellation_decision?: "APPROVE" | "REJECT";
    }
  ) => {
    const updated = await api.adminUpdateOrder(orderId, patch);
    setSelectedOrder(updated);
    await refreshAll();
  };

  const handleCreateCourier = async (e: FormEvent) => {
    e.preventDefault();
    await api.adminCreateUser({
      ...courierForm,
      role: "COURIER",
    });
    setCourierForm({ first_name: "", last_name: "", phone: "", password: "" });
    await refreshAll();
  };

  const filteredOrders = statusFilter
    ? orders.filter((o) => o.status === statusFilter)
    : orders;

  const maxViews = Math.max(
    1,
    ...(stats?.product_stats.map((p) => p.views_count) || [1])
  );

  return (
    <div className="min-h-screen bg-canvas-linen text-brand-ebony flex flex-col pb-20 md:pb-0">
      <header className="bg-brand-ebony text-white border-b border-brand-gold/25">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <img
              src="/logo-mark.png"
              alt="Sama Sagnsé"
              className="w-9 h-9 object-contain"
            />
            <div>
              <span className="font-serif text-lg font-semibold tracking-wide">
                SAMA SAGNSÉ
              </span>
              <span className="ml-2 px-2 py-0.5 rounded-badge bg-brand-gold/20 text-brand-gold text-[10px] font-semibold uppercase tracking-wider">
                Administration • {session.user.special_admin_id || "ADMIN"}
              </span>
            </div>
          </div>

          <div className="flex items-center gap-3 text-xs">
            <span className="hidden sm:inline text-neutral-sand/85">
              {session.user.full_name} ({session.user.phone})
            </span>
            <button
              type="button"
              onClick={() => {
                logout();
                navigate("/admin-ss-sn");
              }}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-button bg-white/10 hover:bg-white/20 text-white"
            >
              <LogOut className="w-3.5 h-3.5" strokeWidth={1.5} />
              Déconnexion
            </button>
          </div>
        </div>
      </header>

      <main className="max-w-7xl w-full mx-auto px-4 sm:px-6 lg:px-8 py-8 flex-1 space-y-6">
        {error && (
          <div className="p-4 rounded-card bg-status-danger/10 border border-status-danger/30 text-status-danger text-sm">
            {error}
          </div>
        )}

        {/* Navigation Back-Office */}
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap gap-2">
            {[
              { id: "stats" as const, label: "1. Suivi Global & Stats", icon: BarChart3 },
              { id: "products" as const, label: "2. Produits & Stock (CRUD)", icon: Layers },
              { id: "orders" as const, label: "3. Commandes", icon: ShoppingBag },
              { id: "team" as const, label: "4. Livreurs & Zones", icon: Bike },
            ].map((t) => {
              const Icon = t.icon;
              return (
                <button
                  key={t.id}
                  type="button"
                  onClick={() => setActiveTab(t.id)}
                  className={`inline-flex items-center gap-2 px-4 py-2.5 rounded-button text-xs font-semibold transition ${
                    activeTab === t.id
                      ? "bg-brand-ebony text-white"
                      : "bg-canvas-surface border border-neutral-sand text-neutral-taupe hover:text-brand-ebony"
                  }`}
                >
                  <Icon className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                  {t.label}
                </button>
              );
            })}
          </div>

          <button
            type="button"
            onClick={refreshAll}
            className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-button border border-neutral-sand bg-canvas-surface text-xs font-semibold"
          >
            <RefreshCw className={`w-3.5 h-3.5 ${loading ? "animate-spin" : ""}`} strokeWidth={1.5} />
            Actualiser
          </button>
        </div>

        {/* ONGLET 1 : SUIVI GLOBAL & STATISTIQUES (VUES PAR PRODUIT) */}
        {activeTab === "stats" && stats && (
          <div className="space-y-6">
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-6 gap-4">
              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-4">
                <p className="text-xs text-neutral-taupe">Chiffre d’affaires</p>
                <p className="ss-price-fcfa text-xl mt-1 text-status-success">
                  {formatFcfa(stats.revenue_fcfa)}
                </p>
              </div>
              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-4">
                <p className="text-xs text-neutral-taupe">Total Vues Produits</p>
                <p className="ss-price-fcfa text-2xl mt-1 inline-flex items-center gap-1.5">
                  <Eye className="w-5 h-5 text-brand-gold" strokeWidth={1.5} />
                  {stats.total_views}
                </p>
              </div>
              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-4">
                <p className="text-xs text-neutral-taupe">Commandes</p>
                <p className="ss-price-fcfa text-2xl mt-1">{stats.total_orders}</p>
                <p className="text-[11px] text-neutral-taupe">
                  {stats.status_counts.VALIDATED} validée(s) • {stats.status_counts.IN_TRANSIT} en cours
                </p>
              </div>
              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-4">
                <p className="text-xs text-neutral-taupe">Tissus / Alertes stock</p>
                <p className="ss-price-fcfa text-2xl mt-1">{stats.total_products}</p>
                <p className="text-[11px] text-status-warning">
                  {stats.low_stock_products} stock faible
                </p>
              </div>
              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-4">
                <p className="text-xs text-neutral-taupe">Utilisateurs</p>
                <p className="ss-price-fcfa text-2xl mt-1">
                  {stats.clients_count + stats.couriers_count}
                </p>
                <p className="text-[11px] text-neutral-taupe">
                  {stats.clients_count} client(s) • {stats.couriers_count} livreur(s)
                </p>
              </div>
              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-4">
                <p className="text-xs text-neutral-taupe">
                  Satisfaction ({stats.reviews_count ?? 0} avis)
                </p>
                <p className="ss-price-fcfa text-xl mt-1 text-brand-ebony">
                  {stats.satisfaction_avg != null
                    ? `${stats.satisfaction_avg.toFixed(1)} / 5 ★`
                    : "—"}
                </p>
                <p className="text-[11px] text-neutral-taupe">
                  Livr. {stats.avg_delivery_rating?.toFixed(1) ?? "-"}★ • Prod.{" "}
                  {stats.avg_product_rating?.toFixed(1) ?? "-"}★
                </p>
              </div>
            </div>

            {/* Répartitions Paiements & Modes de livraison */}
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-5 space-y-3">
                <h3 className="font-serif text-lg font-semibold">
                  Répartition des paiements simulés
                </h3>
                <div className="grid grid-cols-3 gap-3 text-center">
                  {(["WAVE", "MAXIT", "CARD"] as const).map((pm) => (
                    <div
                      key={pm}
                      className="p-3 rounded-card bg-canvas-linen border border-neutral-sand"
                    >
                      <p className="text-[11px] text-neutral-taupe font-semibold">
                        {PAYMENT_METHOD_LABEL[pm]}
                      </p>
                      <p className="ss-price-fcfa text-xl mt-1">
                        {stats.payment_breakdown[pm]}
                      </p>
                    </div>
                  ))}
                </div>
              </div>

              <div className="bg-canvas-surface border border-neutral-sand rounded-card p-5 space-y-3">
                <h3 className="font-serif text-lg font-semibold">
                  Modes de réception
                </h3>
                <div className="grid grid-cols-3 gap-3 text-center">
                  <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand">
                    <p className="text-[11px] text-neutral-taupe font-semibold">
                      Domicile (OSM)
                    </p>
                    <p className="ss-price-fcfa text-xl mt-1">
                      {stats.delivery_breakdown.HOME_DELIVERY}
                    </p>
                  </div>
                  <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand">
                    <p className="text-[11px] text-neutral-taupe font-semibold">
                      Chez le tailleur
                    </p>
                    <p className="ss-price-fcfa text-xl mt-1">
                      {stats.delivery_breakdown.TAILOR_DELIVERY ?? 0}
                    </p>
                  </div>
                  <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand">
                    <p className="text-[11px] text-neutral-taupe font-semibold">
                      Retrait boutique
                    </p>
                    <p className="ss-price-fcfa text-xl mt-1">
                      {stats.delivery_breakdown.PICKUP}
                    </p>
                  </div>
                </div>
              </div>
            </div>

            {(stats.pending_cancellations_count ?? 0) > 0 && (
              <button
                type="button"
                onClick={() => setActiveTab("orders")}
                className="w-full p-4 rounded-card bg-status-danger/10 border border-status-danger/35 text-status-danger text-sm font-semibold flex items-center justify-between"
              >
                <span>
                  {stats.pending_cancellations_count} demande(s) d’annulation en
                  attente de validation
                </span>
                <ChevronRight className="w-4 h-4" />
              </button>
            )}

            {/* Classement détaillé : Nombre de vues & ventes par produit */}
            <div className="bg-canvas-surface border border-neutral-sand rounded-card overflow-hidden">
              <div className="p-5 border-b border-neutral-sand">
                <h2 className="font-serif text-xl font-semibold">
                  Statistiques par produit (Nombre de vues, ventes & stock)
                </h2>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-left text-sm">
                  <thead className="bg-canvas-linen text-xs uppercase text-neutral-taupe border-b border-neutral-sand">
                    <tr>
                      <th className="py-3 px-4">Tissu</th>
                      <th className="py-3 px-4">Vues</th>
                      <th className="py-3 px-4">Mètres vendus</th>
                      <th className="py-3 px-4">CA généré</th>
                      <th className="py-3 px-4">Min / Stock max</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-neutral-sand">
                    {stats.product_stats.map((ps) => {
                      const pct = Math.round((ps.views_count / maxViews) * 100);
                      return (
                        <tr key={ps.id}>
                          <td className="py-3.5 px-4">
                            <div className="flex items-center gap-3">
                              <img
                                src={ps.image_url}
                                alt={ps.name}
                                className="w-10 h-12 rounded object-cover border border-neutral-sand"
                              />
                              <div>
                                <p className="font-semibold text-brand-ebony">
                                  {ps.name}
                                </p>
                                <p className="text-xs text-neutral-taupe">
                                  {ps.category_name} • {ps.sku}
                                </p>
                              </div>
                            </div>
                          </td>
                          <td className="py-3.5 px-4 min-w-[160px]">
                            <div className="flex items-center gap-2 mb-1">
                              <Eye className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
                              <span className="font-bold">{ps.views_count}</span>
                            </div>
                            <div className="h-1.5 w-full bg-neutral-sand rounded-full overflow-hidden">
                              <div
                                className="h-full bg-brand-gold rounded-full"
                                style={{ width: `${pct}%` }}
                              />
                            </div>
                          </td>
                          <td className="py-3.5 px-4 font-semibold">
                            {ps.sold_qty} {ps.unit_label}
                          </td>
                          <td className="py-3.5 px-4 ss-price-fcfa">
                            {formatFcfa(ps.revenue_fcfa)}
                          </td>
                          <td className="py-3.5 px-4 text-xs">
                            Min {ps.min_order_qty} • Stock{" "}
                            <strong
                              className={
                                ps.stock_quantity <= 5
                                  ? "text-status-warning"
                                  : "text-status-success"
                              }
                            >
                              {ps.stock_quantity}
                            </strong>
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>
          </div>
        )}

        {/* ONGLET 2 : LISTING PRODUITS SIMPLIFIÉ + RECHERCHE + DÉTAIL PRODUIT */}
        {activeTab === "products" && (
          <div className="bg-canvas-surface border border-neutral-sand rounded-card overflow-hidden">
            <div className="p-5 border-b border-neutral-sand space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-4">
                <div>
                  <h2 className="font-serif text-xl font-semibold">
                    Catalogue Produits
                  </h2>
                  <p className="text-xs text-neutral-taupe mt-0.5">
                    Cliquez sur un tissu pour voir ses vues, le CA généré, la quantité commandée, modifier ou supprimer.
                  </p>
                </div>
                <button
                  type="button"
                  onClick={openCreateProduct}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-button bg-brand-ebony text-white text-xs font-semibold"
                >
                  <Plus className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                  Nouveau tissu
                </button>
              </div>

              <div className="flex flex-col sm:flex-row gap-3 items-stretch sm:items-center justify-between">
                <div className="relative flex-1 max-w-md">
                  <Search
                    className="w-4 h-4 text-neutral-taupe absolute left-3 top-1/2 -translate-y-1/2"
                    strokeWidth={1.5}
                  />
                  <input
                    type="search"
                    value={productSearch}
                    onChange={(e) => setProductSearch(e.target.value)}
                    placeholder="Rechercher par nom, SKU, couleur ou catégorie..."
                    className="w-full pl-9 pr-3 py-2 text-xs rounded-button border border-neutral-sand bg-canvas-linen/50 focus:outline-none focus:border-brand-ebony"
                  />
                </div>
                <label className="inline-flex items-center gap-2 text-xs font-semibold cursor-pointer">
                  <input
                    type="checkbox"
                    checked={lowStockFilter}
                    onChange={(e) => setLowStockFilter(e.target.checked)}
                    className="accent-brand-ebony"
                  />
                  Stock faible (&lt; 10 m)
                </label>
              </div>
            </div>

            <div className="divide-y divide-neutral-sand">
              {products
                .filter((p) => {
                  if (lowStockFilter && p.stock_quantity >= 10) return false;
                  const q = productSearch.trim().toLowerCase();
                  if (!q) return true;
                  return (
                    p.name.toLowerCase().includes(q) ||
                    p.sku.toLowerCase().includes(q) ||
                    (p.category?.name || "").toLowerCase().includes(q) ||
                    (p.colors || []).some((c) => c.toLowerCase().includes(q))
                  );
                })
                .map((prod) => {
                  const isLow = prod.stock_quantity < 10;
                  const isOut = prod.stock_quantity <= 0;
                  return (
                    <button
                      key={prod.id}
                      type="button"
                      onClick={() => setSelectedProductDetail(prod)}
                      className="w-full text-left p-4 flex items-center justify-between gap-4 hover:bg-canvas-linen/60 transition"
                    >
                      <div className="flex items-center gap-3.5 min-w-0">
                        <img
                          src={prod.images[0]?.image_url}
                          alt={prod.name}
                          className="w-12 h-14 rounded-card object-cover border border-neutral-sand shrink-0"
                        />
                        <div className="min-w-0">
                          <p className="font-semibold text-brand-ebony truncate">
                            {prod.name}
                          </p>
                          <div className="mt-1 flex items-center gap-2">
                            <span
                              className={`inline-flex items-center gap-1 px-2.5 py-0.5 rounded-badge text-xs font-semibold ${
                                isOut
                                  ? "bg-status-danger/12 text-status-danger"
                                  : isLow
                                  ? "bg-status-warning/15 text-status-warning"
                                  : "bg-status-success/12 text-status-success"
                              }`}
                            >
                              {isLow && (
                                <AlertTriangle className="w-3 h-3" strokeWidth={1.75} />
                              )}
                              {isOut
                                ? `Rupture (0 ${prod.unit_label})`
                                : isLow
                                ? `Stock faible : ${prod.stock_quantity} ${prod.unit_label}`
                                : `Stock restant : ${prod.stock_quantity} ${prod.unit_label}`}
                            </span>
                          </div>
                        </div>
                      </div>
                      <ChevronRight
                        className="w-5 h-5 text-neutral-taupe shrink-0"
                        strokeWidth={1.5}
                      />
                    </button>
                  );
                })}
            </div>
          </div>
        )}

        {/* ONGLET 3 : COMMANDES & CARTE OPENSTREETMAP */}
        {activeTab === "orders" && (
          <div className="bg-canvas-surface border border-neutral-sand rounded-card overflow-hidden">
            <div className="p-5 border-b border-neutral-sand space-y-3">
              <h2 className="font-serif text-xl font-semibold">
                Suivi global des commandes & livraisons
              </h2>
              <div className="flex flex-wrap gap-2">
                <button
                  type="button"
                  onClick={() => setStatusFilter("")}
                  className={`px-3 py-1 rounded-button text-xs font-semibold ${
                    statusFilter === ""
                      ? "bg-brand-ebony text-white"
                      : "bg-canvas-linen text-neutral-taupe"
                  }`}
                >
                  Toutes ({orders.length})
                </button>
                {ALL_STATUSES.map((st) => (
                  <button
                    key={st}
                    type="button"
                    onClick={() => setStatusFilter(st)}
                    className={`px-3 py-1 rounded-button text-xs font-semibold ${
                      statusFilter === st
                        ? "bg-brand-ebony text-white"
                        : "bg-canvas-linen text-neutral-taupe"
                    }`}
                  >
                    {ORDER_STATUS_META[st].label}
                  </button>
                ))}
              </div>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="bg-canvas-linen text-xs uppercase text-neutral-taupe border-b border-neutral-sand">
                  <tr>
                    <th className="py-3 px-4">Réf.</th>
                    <th className="py-3 px-4">Client</th>
                    <th className="py-3 px-4">Mode / Paiement</th>
                    <th className="py-3 px-4">Livreur</th>
                    <th className="py-3 px-4">Total</th>
                    <th className="py-3 px-4">Statut</th>
                    <th className="py-3 px-4 text-right">Gérer</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-neutral-sand">
                  {filteredOrders.map((ord) => (
                    <tr key={ord.id}>
                      <td className="py-3.5 px-4 font-semibold text-xs">
                        {ord.order_number}
                      </td>
                      <td className="py-3.5 px-4 text-xs">
                        <p className="font-semibold">{ord.customer_full_name}</p>
                        <p className="text-neutral-taupe">{ord.customer_phone}</p>
                      </td>
                      <td className="py-3.5 px-4 text-xs">
                        <p>
                          {ord.delivery_method === "PICKUP"
                            ? "Retrait boutique"
                            : ord.delivery_method === "TAILOR_DELIVERY"
                            ? "Chez mon tailleur"
                            : "Livraison OSM"}
                        </p>
                        <p className="text-neutral-taupe">
                          {PAYMENT_METHOD_LABEL[ord.payment_method]}
                        </p>
                        {ord.estimated_delivery_date && (
                          <p className="text-[11px] text-brand-ebony font-medium">
                            Prévue : {formatDateFr(ord.estimated_delivery_date)}
                          </p>
                        )}
                      </td>
                      <td className="py-3.5 px-4 text-xs">
                        {ord.courier_name || "Non assigné"}
                      </td>
                      <td className="py-3.5 px-4 ss-price-fcfa text-xs">
                        {formatFcfa(ord.total_fcfa)}
                      </td>
                      <td className="py-3.5 px-4 space-y-1">
                        <span
                          className={`inline-block px-2.5 py-1 rounded-badge text-xs font-semibold border ${
                            ORDER_STATUS_META[ord.status].badgeClass
                          }`}
                        >
                          {ORDER_STATUS_META[ord.status].label}
                        </span>
                        {ord.cancellation_request?.status === "PENDING" && (
                          <span className="block w-fit px-2 py-0.5 rounded-badge text-[10px] font-semibold bg-status-danger/12 text-status-danger border border-status-danger/30">
                            Demande d’annulation
                          </span>
                        )}
                      </td>
                      <td className="py-3.5 px-4 text-right">
                        <button
                          type="button"
                          onClick={() => setSelectedOrder(ord)}
                          className="inline-flex items-center gap-1 px-3 py-1.5 rounded-button bg-brand-ebony text-white text-xs font-semibold"
                        >
                          Gérer
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* ONGLET 4 : LIVREURS & ZONES DE LIVRAISON */}
        {activeTab === "team" && (
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
            <div className="lg:col-span-7 space-y-6">
              <div className="bg-canvas-surface border border-neutral-sand rounded-card overflow-hidden">
                <div className="p-5 border-b border-neutral-sand">
                  <h2 className="font-serif text-xl font-semibold">
                    Livreurs enregistrés ({couriers.length})
                  </h2>
                </div>
                <div className="divide-y divide-neutral-sand">
                  {couriers.map((c) => (
                    <div
                      key={c.id}
                      className="p-4 flex flex-wrap items-center justify-between gap-3 text-sm"
                    >
                      <div>
                        <div className="flex items-center gap-2">
                          <p className="font-semibold">{c.full_name}</p>
                          <span
                            className={`px-2 py-0.5 rounded-badge text-[10px] font-semibold border ${
                              c.is_active
                                ? "bg-status-success/12 text-status-success border-status-success/30"
                                : "bg-status-warning/15 text-status-warning border-status-warning/35"
                            }`}
                          >
                            {c.is_active ? "Actif" : "En attente d’activation"}
                          </span>
                        </div>
                        <p className="text-xs text-neutral-taupe">{c.phone}</p>
                      </div>
                      <div className="flex items-center gap-3 text-xs">
                        <div className="text-right">
                          <p className="font-semibold text-status-success">
                            {c.completed_deliveries || 0} terminée(s)
                          </p>
                          <p className="text-status-warning">
                            {c.active_deliveries || 0} en cours
                          </p>
                        </div>
                        <button
                          type="button"
                          onClick={async () => {
                            await api.adminSetUserActive(c.id, !c.is_active);
                            await refreshAll();
                          }}
                          className={`px-3 py-1.5 rounded-button text-xs font-semibold border transition ${
                            c.is_active
                              ? "border-status-danger/35 text-status-danger hover:bg-status-danger/10"
                              : "border-status-success/40 bg-status-success text-white hover:opacity-95"
                          }`}
                        >
                          {c.is_active ? "Désactiver" : "Activer"}
                        </button>
                      </div>
                    </div>
                  ))}
                </div>
              </div>

              <div className="bg-canvas-surface border border-neutral-sand rounded-card overflow-hidden">
                <div className="p-5 border-b border-neutral-sand">
                  <h2 className="font-serif text-xl font-semibold">
                    Zones & Tarifs de livraison
                  </h2>
                </div>
                <div className="divide-y divide-neutral-sand">
                  {zones.map((z) => (
                    <div
                      key={z.id}
                      className="p-4 flex items-center justify-between gap-4"
                    >
                      <div>
                        <p className="text-sm font-semibold">{z.name}</p>
                        <p className="text-xs text-neutral-taupe">
                          {z.areas_covered}
                        </p>
                      </div>
                      <div className="flex items-center gap-2">
                        <input
                          type="number"
                          defaultValue={z.fee_fcfa}
                          step={500}
                          onBlur={async (e) => {
                            await api.adminUpdateZone(z.id, {
                              fee_fcfa: Number(e.target.value),
                            });
                            refreshAll();
                          }}
                          className="w-24 px-2.5 py-1.5 text-sm rounded-button border border-neutral-sand text-right ss-price-fcfa"
                        />
                        <span className="text-xs text-neutral-taupe">FCFA</span>
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            </div>

            <form
              onSubmit={handleCreateCourier}
              className="lg:col-span-5 bg-canvas-surface border border-neutral-sand rounded-card p-6 space-y-4 h-fit"
            >
              <h3 className="font-serif text-xl font-semibold">
                Ajouter un compte livreur
              </h3>
              <div className="grid grid-cols-2 gap-3">
                <input
                  required
                  placeholder="Prénom"
                  value={courierForm.first_name}
                  onChange={(e) =>
                    setCourierForm({ ...courierForm, first_name: e.target.value })
                  }
                  className="px-3 py-2 text-sm rounded-button border border-neutral-sand"
                />
                <input
                  required
                  placeholder="Nom"
                  value={courierForm.last_name}
                  onChange={(e) =>
                    setCourierForm({ ...courierForm, last_name: e.target.value })
                  }
                  className="px-3 py-2 text-sm rounded-button border border-neutral-sand"
                />
              </div>
              <input
                required
                placeholder="Téléphone (login ex: 771234567)"
                value={courierForm.phone}
                onChange={(e) =>
                  setCourierForm({ ...courierForm, phone: e.target.value })
                }
                className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
              />
              <input
                required
                type="password"
                minLength={4}
                placeholder="Mot de passe initial"
                value={courierForm.password}
                onChange={(e) =>
                  setCourierForm({ ...courierForm, password: e.target.value })
                }
                className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
              />
              <button
                type="submit"
                className="w-full py-3 rounded-button bg-brand-ebony text-white text-sm font-semibold"
              >
                Créer le livreur
              </button>
            </form>
          </div>
        )}
      </main>

      {/* MODALE DÉTAIL PRODUIT ADMIN */}
      {selectedProductDetail && (() => {
        const liveProd =
          products.find((p) => p.id === selectedProductDetail.id) ||
          selectedProductDetail;
        const pStat = stats?.product_stats.find((s) => s.id === liveProd.id);
        const soldQty = pStat?.sold_qty ?? 0;
        const revenueFcfa = pStat?.revenue_fcfa ?? 0;
        const isLow = liveProd.stock_quantity < 10;

        return (
          <div
            className="fixed inset-0 z-50 bg-brand-ebony/75 flex items-center justify-center p-4 overflow-y-auto"
            onClick={() => setSelectedProductDetail(null)}
          >
            <div
              className="bg-canvas-surface rounded-card max-w-xl w-full p-6 border border-neutral-sand space-y-4 my-8"
              onClick={(e) => e.stopPropagation()}
            >
              <div className="flex items-start justify-between gap-4">
                <div className="flex items-center gap-3.5">
                  <img
                    src={liveProd.images[0]?.image_url}
                    alt={liveProd.name}
                    className="w-16 h-20 rounded-card object-cover border border-neutral-sand"
                  />
                  <div>
                    <p className="text-[11px] uppercase tracking-wider text-neutral-taupe">
                      {liveProd.category?.name || "Collection"} • {liveProd.sku}
                    </p>
                    <h3 className="font-serif text-xl font-semibold">
                      {liveProd.name}
                    </h3>
                    <p className="text-xs text-neutral-taupe mt-0.5">
                      {formatFcfa(liveProd.price_fcfa)} / {liveProd.unit_label} (Min. {liveProd.min_order_qty})
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => setSelectedProductDetail(null)}
                  className="px-3 py-1 rounded-button border border-neutral-sand text-xs font-semibold"
                >
                  Fermer
                </button>
              </div>

              {isLow && (
                <div className="p-3 rounded-button bg-status-warning/15 border border-status-warning/40 text-status-warning text-xs font-semibold flex items-center gap-2">
                  <AlertTriangle className="w-4 h-4 shrink-0" strokeWidth={1.75} />
                  Alerte stock faible (&lt; 10 {liveProd.unit_label}s) : {liveProd.stock_quantity} {liveProd.unit_label} restant(s).
                </div>
              )}

              <div className="grid grid-cols-2 gap-3 text-xs">
                <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand">
                  <p className="text-neutral-taupe">CA généré</p>
                  <p className="ss-price-fcfa text-base text-status-success mt-0.5">
                    {formatFcfa(revenueFcfa)}
                  </p>
                </div>
                <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand">
                  <p className="text-neutral-taupe">Quantité déjà commandée</p>
                  <p className="ss-price-fcfa text-base mt-0.5">
                    {soldQty} {liveProd.unit_label}
                  </p>
                </div>
                <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand">
                  <p className="text-neutral-taupe">Stock restant</p>
                  <p
                    className={`ss-price-fcfa text-base mt-0.5 ${
                      isLow ? "text-status-warning" : "text-status-success"
                    }`}
                  >
                    {liveProd.stock_quantity} {liveProd.unit_label}
                  </p>
                </div>
                <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand">
                  <p className="text-neutral-taupe">Nombre de vues</p>
                  <p className="ss-price-fcfa text-base mt-0.5">
                    {liveProd.views_count}
                  </p>
                </div>
              </div>

              <div className="flex items-center gap-2 text-xs">
                <button
                  type="button"
                  onClick={() =>
                    handleQuickStock(liveProd, -liveProd.min_order_qty)
                  }
                  className="px-3 py-1.5 rounded-button border border-neutral-sand font-semibold"
                >
                  Stock -{liveProd.min_order_qty}
                </button>
                <button
                  type="button"
                  onClick={() =>
                    handleQuickStock(liveProd, liveProd.min_order_qty)
                  }
                  className="px-3 py-1.5 rounded-button border border-neutral-sand font-semibold"
                >
                  Stock +{liveProd.min_order_qty}
                </button>
              </div>

              <div className="pt-2 border-t border-neutral-sand flex justify-between gap-3">
                <button
                  type="button"
                  onClick={() => handleDeleteProduct(liveProd)}
                  className="inline-flex items-center gap-1.5 px-4 py-2 rounded-button border border-status-danger/40 text-status-danger text-xs font-semibold hover:bg-status-danger/10"
                >
                  <Trash2 className="w-3.5 h-3.5" strokeWidth={1.5} />
                  Supprimer
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setSelectedProductDetail(null);
                    openEditProduct(liveProd);
                  }}
                  className="inline-flex items-center gap-1.5 px-5 py-2 rounded-button bg-brand-ebony text-white text-xs font-semibold"
                >
                  <Pencil className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
                  Modifier
                </button>
              </div>
            </div>
          </div>
        );
      })()}

      {/* MODALE CRUD PRODUIT */}
      {prodModalOpen && (
        <div className="fixed inset-0 z-50 bg-brand-ebony/75 flex items-center justify-center p-4 overflow-y-auto">
          <form
            onSubmit={handleSaveProduct}
            className="bg-canvas-surface rounded-card max-w-2xl w-full p-6 border border-neutral-sand space-y-4 my-8"
          >
            <h3 className="font-serif text-xl font-semibold">
              {editingProduct
                ? `Modifier « ${editingProduct.name} »`
                : "Ajouter un nouveau tissu"}
            </h3>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold mb-1">Catégorie</label>
                <select
                  value={prodForm.category_id}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, category_id: e.target.value })
                  }
                  className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
                >
                  {categories.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-semibold mb-1">
                  Référence SKU (générée automatiquement)
                </label>
                <div className="px-3 py-2 text-xs rounded-button border border-neutral-sand bg-canvas-linen text-neutral-taupe font-mono">
                  {prodForm.sku}
                </div>
              </div>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <div className="sm:col-span-2">
                <label className="block text-xs font-semibold mb-1">Nom du tissu *</label>
                <input
                  required
                  value={prodForm.name}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, name: e.target.value })
                  }
                  className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold mb-1">Prix (FCFA)</label>
                <input
                  type="number"
                  required
                  min={100}
                  value={prodForm.price_fcfa}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, price_fcfa: Number(e.target.value) })
                  }
                  className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
                />
              </div>
            </div>

            <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 p-3 rounded-card bg-canvas-linen border border-neutral-sand">
              <div>
                <label className="block text-[11px] font-semibold mb-1">
                  Minimum (mètres) *
                </label>
                <input
                  type="number"
                  required
                  min={0.5}
                  step={0.5}
                  value={prodForm.min_order_qty}
                  onChange={(e) =>
                    setProdForm({
                      ...prodForm,
                      min_order_qty: Number(e.target.value),
                    })
                  }
                  className="w-full px-2.5 py-1.5 text-sm rounded-button border border-neutral-sand bg-white"
                />
              </div>
              <div>
                <label className="block text-[11px] font-semibold mb-1">
                  Pas de coupe
                </label>
                <input
                  type="number"
                  required
                  min={0.5}
                  step={0.5}
                  value={prodForm.qty_step}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, qty_step: Number(e.target.value) })
                  }
                  className="w-full px-2.5 py-1.5 text-sm rounded-button border border-neutral-sand bg-white"
                />
              </div>
              <div>
                <label className="block text-[11px] font-semibold mb-1">
                  Stock total (Max) *
                </label>
                <input
                  type="number"
                  required
                  min={0}
                  step={0.5}
                  value={prodForm.stock_quantity}
                  onChange={(e) =>
                    setProdForm({
                      ...prodForm,
                      stock_quantity: Number(e.target.value),
                    })
                  }
                  className="w-full px-2.5 py-1.5 text-sm rounded-button border border-neutral-sand bg-white"
                />
              </div>
              <div>
                <label className="block text-[11px] font-semibold mb-1">Unité</label>
                <input
                  value={prodForm.unit_label}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, unit_label: e.target.value })
                  }
                  className="w-full px-2.5 py-1.5 text-sm rounded-button border border-neutral-sand bg-white"
                />
              </div>
            </div>

            <div>
              <label className="block text-xs font-semibold mb-1">
                Couleurs disponibles (séparées par virgule)
              </label>
              <input
                value={prodForm.colors_text}
                onChange={(e) =>
                  setProdForm({ ...prodForm, colors_text: e.target.value })
                }
                placeholder="Ex: Or Impérial, Prune, Vert Émeraude"
                className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
              />
            </div>

            <div className="space-y-3">
              <div className="flex items-center justify-between">
                <label className="text-xs font-semibold">
                  Photos ({prodForm.image_urls.length})
                </label>
                <label className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-button border border-neutral-sand bg-canvas-linen text-xs font-semibold cursor-pointer hover:border-brand-ebony">
                  <ImagePlus className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
                  + Ajouter photo(s)
                  <input
                    type="file"
                    accept="image/*"
                    multiple
                    className="hidden"
                    onChange={async (e) => {
                      const files = Array.from(e.target.files || []);
                      if (!files.length) return;
                      const urls = await Promise.all(
                        files.map((f) => resizeImageFileToDataUrl(f))
                      );
                      setProdForm((prev) => ({
                        ...prev,
                        image_urls: [...prev.image_urls, ...urls],
                      }));
                    }}
                  />
                </label>
              </div>
              <div className="flex flex-wrap gap-2.5">
                {prodForm.image_urls.map((url, idx) => (
                  <div key={idx} className="relative w-20 h-24 rounded-card overflow-hidden border border-neutral-sand">
                    <img src={url} alt="" className="w-full h-full object-cover" />
                    {prodForm.image_urls.length > 1 && (
                      <button
                        type="button"
                        onClick={() =>
                          setProdForm((prev) => ({
                            ...prev,
                            image_urls: prev.image_urls.filter((_, i) => i !== idx),
                          }))
                        }
                        className="absolute top-1 right-1 w-5 h-5 rounded-full bg-black/70 text-white text-xs flex items-center justify-center"
                      >
                        ×
                      </button>
                    )}
                  </div>
                ))}
              </div>
            </div>

            <div className="space-y-2">
              <div className="flex items-center justify-between">
                <label className="text-xs font-semibold">
                  Vidéos ({prodForm.video_urls.length})
                </label>
                <label className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-button border border-neutral-sand bg-canvas-linen text-xs font-semibold cursor-pointer hover:border-brand-ebony">
                  + Ajouter vidéo
                  <input
                    type="file"
                    accept="video/*"
                    className="hidden"
                    onChange={async (e) => {
                      const file = e.target.files?.[0];
                      if (!file) return;
                      const dataUrl = await readFileAsDataUrl(file);
                      setProdForm((prev) => ({
                        ...prev,
                        video_urls: [...prev.video_urls, dataUrl],
                      }));
                    }}
                  />
                </label>
              </div>
              {prodForm.video_urls.length > 0 && (
                <div className="flex flex-wrap gap-2">
                  {prodForm.video_urls.map((vUrl, vIdx) => (
                    <div
                      key={vIdx}
                      className="inline-flex items-center gap-2 px-3 py-1.5 rounded-button bg-canvas-linen border border-neutral-sand text-xs"
                    >
                      <video src={vUrl} className="w-10 h-8 object-cover rounded" />
                      <span>Vidéo {vIdx + 1}</span>
                      <button
                        type="button"
                        onClick={() =>
                          setProdForm((prev) => ({
                            ...prev,
                            video_urls: prev.video_urls.filter((_, i) => i !== vIdx),
                          }))
                        }
                        className="text-status-danger font-bold"
                      >
                        ×
                      </button>
                    </div>
                  ))}
                </div>
              )}
            </div>

            <textarea
              rows={2}
              placeholder="Description du tissu..."
              value={prodForm.description}
              onChange={(e) =>
                setProdForm({ ...prodForm, description: e.target.value })
              }
              className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
            />

            <div className="flex items-center gap-5 text-xs">
              <label className="inline-flex items-center gap-1.5">
                <input
                  type="checkbox"
                  checked={prodForm.is_new_arrival}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, is_new_arrival: e.target.checked })
                  }
                />
                Badge Nouveau
              </label>
              <label className="inline-flex items-center gap-1.5">
                <input
                  type="checkbox"
                  checked={prodForm.is_featured}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, is_featured: e.target.checked })
                  }
                />
                Sélection
              </label>
              <label className="inline-flex items-center gap-1.5">
                <input
                  type="checkbox"
                  checked={prodForm.is_active}
                  onChange={(e) =>
                    setProdForm({ ...prodForm, is_active: e.target.checked })
                  }
                />
                Visible en boutique
              </label>
            </div>

            <div className="flex justify-end gap-3 pt-2">
              <button
                type="button"
                onClick={() => setProdModalOpen(false)}
                className="px-4 py-2 rounded-button border border-neutral-sand text-xs font-semibold"
              >
                Annuler
              </button>
              <button
                type="submit"
                className="px-5 py-2 rounded-button bg-brand-ebony text-white text-xs font-semibold"
              >
                {editingProduct ? "Enregistrer les modifications" : "Publier le tissu"}
              </button>
            </div>
          </form>
        </div>
      )}

      {/* MODALE DÉTAIL COMMANDE + CARTE OPENSTREETMAP */}
      {selectedOrder && (
        <div
          className="fixed inset-0 z-50 bg-brand-ebony/75 flex items-center justify-center p-4 overflow-y-auto"
          onClick={() => setSelectedOrder(null)}
        >
          <div
            className="bg-canvas-surface rounded-card max-w-2xl w-full p-6 border border-neutral-sand space-y-4 my-8"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-start justify-between">
              <div>
                <h3 className="font-serif text-xl font-semibold">
                  Commande {selectedOrder.order_number}
                </h3>
                <p className="text-xs text-neutral-taupe">
                  {selectedOrder.customer_full_name} • {selectedOrder.customer_phone}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setSelectedOrder(null)}
                className="px-3 py-1 rounded-button border border-neutral-sand text-xs font-semibold"
              >
                Fermer
              </button>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold mb-1">Statut</label>
                <select
                  value={selectedOrder.status}
                  onChange={(e) =>
                    handleOrderPatch(selectedOrder.id, {
                      status: e.target.value as OrderStatus,
                    })
                  }
                  className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
                >
                  {ALL_STATUSES.map((st) => (
                    <option key={st} value={st}>
                      {ORDER_STATUS_META[st].label}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-semibold mb-1">
                  Livreur assigné
                </label>
                <select
                  value={selectedOrder.courier_id || ""}
                  onChange={(e) =>
                    handleOrderPatch(selectedOrder.id, {
                      courier_id: e.target.value || null,
                    })
                  }
                  className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand"
                >
                  <option value="">Non assigné</option>
                  {couriers.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.full_name} ({c.phone})
                    </option>
                  ))}
                </select>
              </div>
            </div>

            {selectedOrder.cancellation_request?.status === "PENDING" && (
              <div className="p-4 rounded-card bg-status-danger/10 border border-status-danger/40 text-xs space-y-2.5">
                <div>
                  <p className="font-semibold text-status-danger">
                    Demande d’annulation envoyée par le client
                  </p>
                  <p className="text-brand-ebony mt-0.5 italic">
                    Motif : « {selectedOrder.cancellation_request.reason} »
                  </p>
                </div>
                <div className="flex flex-wrap gap-2">
                  <button
                    type="button"
                    onClick={() =>
                      handleOrderPatch(selectedOrder.id, {
                        cancellation_decision: "APPROVE",
                      })
                    }
                    className="px-4 py-2 rounded-button bg-status-danger text-white font-semibold"
                  >
                    Accepter &amp; Annuler la commande
                  </button>
                  <button
                    type="button"
                    onClick={() =>
                      handleOrderPatch(selectedOrder.id, {
                        cancellation_decision: "REJECT",
                      })
                    }
                    className="px-4 py-2 rounded-button border border-neutral-sand bg-canvas-surface font-semibold"
                  >
                    Refuser la demande
                  </button>
                </div>
              </div>
            )}

            <div className="p-4 rounded-card bg-canvas-linen border border-neutral-sand text-xs space-y-1.5">
              <p>
                <strong>Livraison :</strong>{" "}
                {selectedOrder.delivery_method === "PICKUP"
                  ? "Retrait en boutique"
                  : selectedOrder.delivery_method === "TAILOR_DELIVERY"
                  ? `Chez le tailleur — ${selectedOrder.tailor_workshop_name || "Atelier"} (${selectedOrder.delivery_zone_name})`
                  : selectedOrder.delivery_zone_name}
              </p>
              <p className="text-neutral-taupe">
                {selectedOrder.delivery_address}
                {selectedOrder.tailor_phone
                  ? ` • Tél. tailleur : ${selectedOrder.tailor_phone}`
                  : ""}
              </p>
              {selectedOrder.estimated_delivery_date && (
                <p>
                  <strong>Date prévue :</strong>{" "}
                  {formatDateFr(selectedOrder.estimated_delivery_date)}
                </p>
              )}
              <p>
                <strong>Paiement :</strong>{" "}
                {PAYMENT_METHOD_LABEL[selectedOrder.payment_method]} —{" "}
                <strong>{formatFcfa(selectedOrder.total_fcfa)}</strong>
              </p>
            </div>

            <div className="border border-neutral-sand rounded-card divide-y divide-neutral-sand text-xs">
              {selectedOrder.items.map((item) => (
                <div key={item.id} className="p-2.5 flex justify-between">
                  <span>
                    {item.product_name} ({item.quantity} {item.unit_label})
                  </span>
                  <span className="ss-price-fcfa">
                    {formatFcfa(item.line_total_fcfa)}
                  </span>
                </div>
              ))}
            </div>

            {selectedOrder.review ? (
              <div className="p-4 rounded-card bg-brand-gold/12 border border-brand-gold/40 text-xs space-y-1">
                <p className="font-semibold text-brand-ebony">
                  Avis client : Livraison {selectedOrder.review.delivery_rating}/5 ★ • Produit {selectedOrder.review.product_rating}/5 ★
                </p>
                {selectedOrder.review.comment && (
                  <p className="text-neutral-taupe italic">
                    « {selectedOrder.review.comment} »
                  </p>
                )}
              </div>
            ) : selectedOrder.status === "COMPLETED" ? (
              <p className="text-xs text-neutral-taupe italic">
                Le client n’a pas encore laissé d’avis pour cette commande terminée.
              </p>
            ) : null}
          </div>
        </div>
      )}

      {/* Barre de navigation inférieure fixe sur mobile */}
      <nav className="md:hidden fixed bottom-0 inset-x-0 z-40 bg-canvas-surface border-t border-neutral-sand grid grid-cols-4 h-16">
        {[
          { id: "stats" as const, label: "Stats", icon: BarChart3 },
          { id: "products" as const, label: "Produits", icon: Layers },
          { id: "orders" as const, label: "Commandes", icon: ShoppingBag },
          { id: "team" as const, label: "Livreurs", icon: Bike },
        ].map((t) => {
          const Icon = t.icon;
          const active = activeTab === t.id;
          return (
            <button
              key={t.id}
              type="button"
              onClick={() => setActiveTab(t.id)}
              className={`flex flex-col items-center justify-center gap-0.5 text-[11px] font-semibold ${
                active ? "text-brand-ebony" : "text-neutral-taupe"
              }`}
            >
              <Icon
                className={`w-5 h-5 ${active ? "text-brand-gold" : ""}`}
                strokeWidth={1.5}
              />
              {t.label}
            </button>
          );
        })}
      </nav>
    </div>
  );
}
