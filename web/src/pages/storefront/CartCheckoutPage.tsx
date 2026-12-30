import { useEffect, useState, type FormEvent } from "react";
import { Link, useNavigate } from "react-router-dom";
import {
  ArrowLeft,
  ArrowRight,
  Check,
  Lock,
  MapPin,
  Minus,
  Plus,
  Scissors,
  ShoppingBag,
  Store,
  Trash2,
  Truck,
} from "lucide-react";
import { OsmMap, type GeoPoint } from "../../components/map/OsmMap";
import { SimulatedPaymentBox } from "../../components/payment/SimulatedPaymentBox";
import { useAuth } from "../../context/AuthContext";
import { useCart } from "../../context/CartContext";
import { api } from "../../services/api";
import {
  coordsForZoneSlug,
  formatFcfa,
  resolveZoneSlugForCoords,
  STORE_COORDS,
  type DeliveryMethod,
  type DeliveryZone,
  type SimulatedPaymentMethod,
} from "../../types";

export function CartCheckoutPage() {
  const { session, login, register } = useAuth();
  const { items, subtotalFcfa, updateQuantity, removeItem, clearCart } = useCart();
  const navigate = useNavigate();

  /** 1 = Panier & Livraison | 2 = Paiement */
  const [step, setStep] = useState<1 | 2>(1);

  const [deliveryMethod, setDeliveryMethod] = useState<DeliveryMethod>("HOME_DELIVERY");
  const [zones, setZones] = useState<DeliveryZone[]>([]);
  const [selectedZoneId, setSelectedZoneId] = useState<string>("");
  const [address, setAddress] = useState("");
  const [addressManuallyEdited, setAddressManuallyEdited] = useState(false);
  const [tailorWorkshopName, setTailorWorkshopName] = useState("");
  const [tailorPhone, setTailorPhone] = useState("");
  const [notes, setNotes] = useState("");
  const [customerPoint, setCustomerPoint] = useState<GeoPoint>({
    lat: 14.7065,
    lng: -17.4728,
  });
  const [paymentMethod, setPaymentMethod] = useState<SimulatedPaymentMethod>("WAVE");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Identification client inline à l'étape paiement (pour panier invité)
  const [authMode, setAuthMode] = useState<"login" | "register">("login");
  const [authFirstName, setAuthFirstName] = useState("");
  const [authLastName, setAuthLastName] = useState("");
  const [authPhone, setAuthPhone] = useState("");
  const [authPassword, setAuthPassword] = useState("");
  const [authSubmitting, setAuthSubmitting] = useState(false);
  const [authError, setAuthError] = useState<string | null>(null);

  useEffect(() => {
    api.getDeliveryZones().then((z) => {
      setZones(z);
      if (z.length > 0) setSelectedZoneId(z[0].id);
    });
  }, []);

  const selectedZone = zones.find((z) => z.id === selectedZoneId) || null;
  const deliveryFeeFcfa =
    deliveryMethod === "PICKUP" ? 0 : selectedZone ? selectedZone.fee_fcfa : 0;
  const totalFcfa = subtotalFcfa + deliveryFeeFcfa;

  const handleInlineAuth = async (e: FormEvent) => {
    e.preventDefault();
    setAuthError(null);
    setAuthSubmitting(true);
    try {
      if (authMode === "register") {
        await register({
          first_name: authFirstName.trim(),
          last_name: authLastName.trim(),
          phone: authPhone.trim(),
          password: authPassword,
          role: "CLIENT",
        });
      } else {
        await login({
          phone: authPhone.trim(),
          password: authPassword,
          role: "CLIENT",
        });
      }
    } catch (err) {
      setAuthError(err instanceof Error ? err.message : "Connexion impossible.");
    } finally {
      setAuthSubmitting(false);
    }
  };

  const handleGoToPayment = () => {
    setError(null);
    if (deliveryMethod === "HOME_DELIVERY" && address.trim().length < 4) {
      setError(
        "Veuillez indiquer votre adresse de livraison (ou cliquer sur la carte OpenStreetMap)."
      );
      return;
    }
    if (deliveryMethod === "TAILOR_DELIVERY") {
      if (tailorWorkshopName.trim().length < 2) {
        setError("Veuillez renseigner le nom de l'atelier du tailleur.");
        return;
      }
      if (address.trim().length < 4) {
        setError("Veuillez renseigner l'adresse de l'atelier du tailleur.");
        return;
      }
      if (tailorPhone.trim().length < 8) {
        setError("Veuillez renseigner le numéro de téléphone du tailleur.");
        return;
      }
    }
    setStep(2);
    window.scrollTo({ top: 0, behavior: "smooth" });
  };

  const handleConfirmOrderAndPayment = async () => {
    setError(null);
    if (!session) {
      setError("Veuillez d'abord vous identifier avec votre numéro de téléphone.");
      return;
    }
    if (deliveryMethod === "HOME_DELIVERY" && address.trim().length < 4) {
      setStep(1);
      setError("Veuillez renseigner votre adresse / point de repère pour le livreur.");
      return;
    }
    if (
      deliveryMethod === "TAILOR_DELIVERY" &&
      (tailorWorkshopName.trim().length < 2 ||
        address.trim().length < 4 ||
        tailorPhone.trim().length < 8)
    ) {
      setStep(1);
      setError("Veuillez renseigner le nom, l'adresse et le téléphone du tailleur.");
      return;
    }

    setSubmitting(true);
    try {
      const order = await api.createOrder({
        delivery_method: deliveryMethod,
        delivery_zone_id:
          deliveryMethod === "HOME_DELIVERY" || deliveryMethod === "TAILOR_DELIVERY"
            ? selectedZone?.id || null
            : null,
        delivery_address:
          deliveryMethod === "PICKUP"
            ? STORE_COORDS.address
            : address.trim(),
        customer_lat:
          deliveryMethod === "HOME_DELIVERY"
            ? customerPoint.lat
            : deliveryMethod === "PICKUP"
            ? STORE_COORDS.lat
            : null,
        customer_lng:
          deliveryMethod === "HOME_DELIVERY"
            ? customerPoint.lng
            : deliveryMethod === "PICKUP"
            ? STORE_COORDS.lng
            : null,
        tailor_workshop_name:
          deliveryMethod === "TAILOR_DELIVERY"
            ? tailorWorkshopName.trim()
            : undefined,
        tailor_phone:
          deliveryMethod === "TAILOR_DELIVERY"
            ? tailorPhone.trim()
            : undefined,
        delivery_notes: notes.trim() || undefined,
        payment_method: paymentMethod,
        items: items.map((i) => ({
          product_id: i.product.id,
          quantity: i.quantity,
        })),
      });

      clearCart();
      navigate(`/commandes?created=${encodeURIComponent(order.order_number)}`);
    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : "Impossible de valider votre commande."
      );
    } finally {
      setSubmitting(false);
    }
  };

  if (items.length === 0) {
    return (
      <div className="max-w-3xl mx-auto px-4 py-16 text-center">
        <div className="bg-canvas-surface border border-neutral-sand rounded-card p-12">
          <ShoppingBag
            className="w-12 h-12 text-brand-gold mx-auto mb-4"
            strokeWidth={1.5}
          />
          <h1 className="font-serif text-2xl font-semibold">
            Votre panier Sama Sagnsé est vide
          </h1>
          <p className="text-sm text-neutral-taupe mt-2">
            Parcourez notre catalogue pour choisir vos tissus et définir le métrage souhaité.
          </p>
          <Link
            to="/"
            className="inline-block mt-6 px-6 py-3 rounded-button bg-brand-ebony text-white text-sm font-semibold"
          >
            Explorer le catalogue
          </Link>
        </div>
      </div>
    );
  }

  return (
    <div className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 py-10 space-y-6">
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div>
          <h1 className="font-serif text-3xl font-semibold">
            Finaliser ma commande
          </h1>
          <p className="text-xs text-neutral-taupe mt-1">
            {session ? (
              <>
                Client connecté :{" "}
                <strong className="text-brand-ebony">
                  {session.user.full_name}
                </strong>{" "}
                • {session.user.phone}
              </>
            ) : (
              "Remplissez votre panier librement — votre numéro de téléphone vous sera demandé au moment du paiement."
            )}
          </p>
        </div>

        {/* Indicateur 2 étapes */}
        <div className="flex items-center gap-2 text-xs font-semibold">
          <button
            type="button"
            onClick={() => setStep(1)}
            className={`inline-flex items-center gap-1.5 px-3.5 py-2 rounded-button border transition ${
              step === 1
                ? "bg-brand-ebony text-white border-brand-ebony"
                : "bg-status-success/15 text-status-success border-status-success/35"
            }`}
          >
            {step > 1 ? <Check className="w-3.5 h-3.5" /> : "1."} Livraison
          </button>
          <span className="w-6 h-0.5 bg-neutral-sand" />
          <span
            className={`inline-flex items-center gap-1.5 px-3.5 py-2 rounded-button border ${
              step === 2
                ? "bg-brand-ebony text-white border-brand-ebony"
                : "bg-canvas-surface text-neutral-taupe border-neutral-sand"
            }`}
          >
            2. Paiement
          </span>
        </div>
      </div>

      {step === 1 ? (
        <div className="space-y-6">
          {/* 1. Articles du panier */}
          <div className="bg-canvas-surface border border-neutral-sand rounded-card p-6 space-y-4">
            <h2 className="font-serif text-xl font-semibold">
              Vos tissus sélectionnés
            </h2>
            {items.map(({ product, quantity }) => {
              const img =
                product.images.find((i) => i.is_primary) || product.images[0];
              const lineTotal = Math.round(quantity * product.price_fcfa);
              return (
                <div
                  key={product.id}
                  className="flex gap-4 pt-4 border-t border-neutral-sand first:border-0 first:pt-0"
                >
                  <img
                    src={img?.image_url}
                    alt={product.name}
                    className="w-20 h-24 object-cover rounded-card border border-neutral-sand shrink-0"
                  />
                  <div className="flex-1 min-w-0">
                    <Link
                      to={`/tissus/${product.slug}`}
                      className="font-serif text-base font-semibold hover:text-brand-terracotta block truncate"
                    >
                      {product.name}
                    </Link>
                    <p className="text-xs text-neutral-taupe mt-0.5">
                      {formatFcfa(product.price_fcfa)} / {product.unit_label} (min {product.min_order_qty}, max {product.stock_quantity})
                    </p>

                    <div className="flex items-center justify-between mt-3">
                      <div className="inline-flex items-center gap-2 border border-neutral-sand rounded-button px-2 py-1 bg-canvas-linen">
                        <button
                          type="button"
                          onClick={() =>
                            updateQuantity(product.id, quantity - product.qty_step)
                          }
                          disabled={quantity <= product.min_order_qty}
                          className="p-1 disabled:opacity-40"
                        >
                          <Minus className="w-3.5 h-3.5" strokeWidth={1.5} />
                        </button>
                        <span className="text-xs font-semibold min-w-[65px] text-center">
                          {quantity} {product.unit_label}
                        </span>
                        <button
                          type="button"
                          onClick={() =>
                            updateQuantity(product.id, quantity + product.qty_step)
                          }
                          disabled={quantity + product.qty_step > product.stock_quantity}
                          className="p-1 disabled:opacity-40"
                        >
                          <Plus className="w-3.5 h-3.5" strokeWidth={1.5} />
                        </button>
                      </div>

                      <div className="flex items-center gap-3">
                        <span className="ss-price-fcfa text-sm">
                          {formatFcfa(lineTotal)}
                        </span>
                        <button
                          type="button"
                          onClick={() => removeItem(product.id)}
                          className="text-neutral-taupe hover:text-status-danger p-1"
                          aria-label="Retirer"
                        >
                          <Trash2 className="w-4 h-4" strokeWidth={1.5} />
                        </button>
                      </div>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>

          {/* 2. Méthode de livraison */}
          <div className="bg-canvas-surface border border-neutral-sand rounded-card p-6 space-y-5">
            <h2 className="font-serif text-xl font-semibold">
              Méthode & adresse de livraison
            </h2>

            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              <button
                type="button"
                onClick={() => setDeliveryMethod("PICKUP")}
                className={`p-4 rounded-card border text-left transition ${
                  deliveryMethod === "PICKUP"
                    ? "border-brand-ebony bg-brand-gold/12"
                    : "border-neutral-sand hover:border-brand-gold"
                }`}
              >
                <div className="flex items-center gap-2 font-semibold text-sm">
                  <Store className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                  Récupérer en boutique
                </div>
                <p className="text-xs text-neutral-taupe mt-1">
                  Dakar Plateau • Gratuit (0 FCFA)
                </p>
              </button>

              <button
                type="button"
                onClick={() => setDeliveryMethod("HOME_DELIVERY")}
                className={`p-4 rounded-card border text-left transition ${
                  deliveryMethod === "HOME_DELIVERY"
                    ? "border-brand-ebony bg-brand-gold/12"
                    : "border-neutral-sand hover:border-brand-gold"
                }`}
              >
                <div className="flex items-center gap-2 font-semibold text-sm">
                  <Truck className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                  Livraison à domicile
                </div>
                <p className="text-xs text-neutral-taupe mt-1">
                  Position exacte sur OpenStreetMap
                </p>
              </button>

              <button
                type="button"
                onClick={() => setDeliveryMethod("TAILOR_DELIVERY")}
                className={`p-4 rounded-card border text-left transition ${
                  deliveryMethod === "TAILOR_DELIVERY"
                    ? "border-brand-ebony bg-brand-gold/12"
                    : "border-neutral-sand hover:border-brand-gold"
                }`}
              >
                <div className="flex items-center gap-2 font-semibold text-sm">
                  <Scissors className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                  Chez mon tailleur
                </div>
                <p className="text-xs text-neutral-taupe mt-1">
                  Nom, adresse texte &amp; téléphone
                </p>
              </button>
            </div>

            {deliveryMethod === "PICKUP" ? (
              <div className="p-4 rounded-card bg-canvas-linen border border-neutral-sand text-sm">
                <p className="font-semibold">{STORE_COORDS.name}</p>
                <p className="text-xs text-neutral-taupe mt-0.5">{STORE_COORDS.address}</p>
              </div>
            ) : deliveryMethod === "TAILOR_DELIVERY" ? (
              <div className="space-y-4 pt-2 border-t border-neutral-sand">
                <div className="space-y-2">
                  <p className="text-xs font-semibold uppercase tracking-wider text-neutral-taupe">
                    Zone tarifaire de l’atelier
                  </p>
                  <select
                    value={selectedZoneId}
                    onChange={(e) => setSelectedZoneId(e.target.value)}
                    className="w-full px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand bg-canvas-surface focus:outline-none focus:border-brand-ebony"
                  >
                    {zones.map((z) => (
                      <option key={z.id} value={z.id}>
                        {z.name} — {formatFcfa(z.fee_fcfa)} ({z.estimated_delay})
                      </option>
                    ))}
                  </select>
                </div>

                <div className="p-3 rounded-card bg-canvas-linen border border-neutral-sand text-xs text-neutral-taupe">
                  Livraison directe à l’atelier de confection (champs texte uniquement, aucune localisation carte requise).
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className="block text-xs font-semibold mb-1.5">
                      Nom de l’atelier du tailleur *
                    </label>
                    <input
                      type="text"
                      value={tailorWorkshopName}
                      onChange={(e) => setTailorWorkshopName(e.target.value)}
                      placeholder="Ex: Atelier Couture Maître Modou"
                      className="w-full px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold mb-1.5">
                      Numéro de téléphone du tailleur *
                    </label>
                    <input
                      type="tel"
                      value={tailorPhone}
                      onChange={(e) => setTailorPhone(e.target.value)}
                      placeholder="Ex: 77 888 99 00"
                      className="w-full px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                    />
                  </div>
                </div>

                <div>
                  <label className="block text-xs font-semibold mb-1.5">
                    Adresse de l’atelier (texte) *
                  </label>
                  <textarea
                    rows={2}
                    value={address}
                    onChange={(e) => setAddress(e.target.value)}
                    placeholder="Ex: Liberté 6 Extension, face pharmacie, Dakar"
                    className="w-full px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                  />
                </div>

                <div>
                  <label className="block text-xs font-semibold mb-1.5">
                    Note au livreur (optionnel)
                  </label>
                  <input
                    type="text"
                    value={notes}
                    onChange={(e) => setNotes(e.target.value)}
                    placeholder="Ex: Remettre directement au tailleur"
                    className="w-full px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                  />
                </div>
              </div>
            ) : (
              <div className="space-y-5 pt-2 border-t border-neutral-sand">
                <div className="space-y-2">
                  <p className="text-xs font-semibold uppercase tracking-wider text-neutral-taupe">
                    Zone tarifaire (synchronisée avec votre point sur la carte)
                  </p>
                  {zones.map((zone) => {
                    const active = zone.id === selectedZoneId;
                    return (
                      <label
                        key={zone.id}
                        className={`flex items-start justify-between gap-3 p-3 rounded-card border cursor-pointer transition ${
                          active
                            ? "border-brand-ebony bg-brand-gold/10"
                            : "border-neutral-sand hover:border-brand-gold"
                        }`}
                      >
                        <div className="flex items-start gap-2.5">
                          <input
                            type="radio"
                            name="delivery_zone"
                            checked={active}
                            onChange={() => {
                              setSelectedZoneId(zone.id);
                              const coords = coordsForZoneSlug(zone.slug);
                              setCustomerPoint({
                                lat: coords.lat,
                                lng: coords.lng,
                              });
                              if (!addressManuallyEdited) {
                                setAddress(coords.label);
                              }
                            }}
                            className="mt-1 accent-brand-ebony"
                          />
                          <div>
                            <p className="text-xs font-semibold text-brand-ebony">
                              {zone.name}{" "}
                              <span className="font-normal text-neutral-taupe">
                                • {zone.estimated_delay}
                              </span>
                            </p>
                            <p className="text-[11px] text-neutral-taupe">
                              {zone.areas_covered}
                            </p>
                          </div>
                        </div>
                        <span className="ss-price-fcfa text-xs shrink-0">
                          {formatFcfa(zone.fee_fcfa)}
                        </span>
                      </label>
                    );
                  })}
                </div>

                <div className="space-y-2">
                  <div className="flex items-center gap-2 text-xs font-semibold text-brand-ebony">
                    <MapPin className="w-4 h-4 text-brand-terracotta" strokeWidth={1.5} />
                    Cliquez ou déplacez le marqueur sur la carte pour remplir votre adresse automatiquement
                  </div>
                  <OsmMap
                    point={customerPoint}
                    editable
                    pointLabel="Livraison chez moi"
                    heightClass="h-72"
                    onChange={(next, label) => {
                      setCustomerPoint(next);
                      setAddressManuallyEdited(false);
                      const slug = resolveZoneSlugForCoords(next.lat, next.lng);
                      const matched = zones.find((z) => z.slug === slug);
                      if (matched) setSelectedZoneId(matched.id);
                      if (label) setAddress(label);
                    }}
                    onAddressResolved={(resolved) => {
                      if (!addressManuallyEdited || !address.trim()) {
                        setAddress(resolved);
                      }
                    }}
                  />
                </div>

                <div className="grid grid-cols-1 gap-3">
                  <div>
                    <label className="block text-xs font-semibold mb-1.5">
                      Adresse précise & point de repère (modifiable manuellement) *
                    </label>
                    <textarea
                      rows={2}
                      value={address}
                      onChange={(e) => {
                        setAddress(e.target.value);
                        setAddressManuallyEdited(true);
                      }}
                      placeholder="Remplie depuis la carte ou saisie manuellement..."
                      className="w-full px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold mb-1.5">
                      Note au livreur (optionnel)
                    </label>
                    <input
                      type="text"
                      value={notes}
                      onChange={(e) => setNotes(e.target.value)}
                      placeholder="Ex: Appeler 10 min avant d'arriver"
                      className="w-full px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                    />
                  </div>
                </div>
              </div>
            )}

            <div className="pt-4 border-t border-neutral-sand flex flex-wrap items-center justify-between gap-4">
              <div className="text-sm">
                <p className="text-neutral-taupe text-xs">
                  Sous-total {formatFcfa(subtotalFcfa)} + Livraison{" "}
                  {deliveryFeeFcfa === 0 ? "Gratuite" : formatFcfa(deliveryFeeFcfa)}
                </p>
                <p className="ss-price-fcfa text-2xl text-brand-ebony">
                  {formatFcfa(totalFcfa)}
                </p>
              </div>

              <button
                type="button"
                onClick={handleGoToPayment}
                className="inline-flex items-center gap-2 px-6 py-3.5 rounded-button bg-brand-ebony text-white text-sm font-semibold hover:bg-brand-ebony/90 transition"
              >
                Suivant : Passer au paiement
                <ArrowRight className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
              </button>
            </div>

            {error && (
              <div className="p-3 rounded-button bg-status-danger/10 border border-status-danger/30 text-status-danger text-xs font-medium">
                {error}
              </div>
            )}
          </div>
        </div>
      ) : (
        <div className="space-y-6">
          <button
            type="button"
            onClick={() => {
              setStep(1);
              setError(null);
            }}
            className="inline-flex items-center gap-2 text-xs font-semibold text-neutral-taupe hover:text-brand-ebony"
          >
            <ArrowLeft className="w-4 h-4" strokeWidth={1.5} />
            Modifier la livraison
          </button>

          <div className="bg-canvas-linen border border-neutral-sand rounded-card p-5 flex flex-wrap items-center justify-between gap-4 text-sm">
            <div>
              <p className="font-semibold text-brand-ebony">
                {deliveryMethod === "PICKUP"
                  ? "Retrait en boutique (Gratuit)"
                  : deliveryMethod === "TAILOR_DELIVERY"
                  ? `Chez mon tailleur : ${tailorWorkshopName} (${formatFcfa(deliveryFeeFcfa)})`
                  : `Livraison : ${selectedZone?.name || "Zone"} (${formatFcfa(deliveryFeeFcfa)})`}
              </p>
              <p className="text-xs text-neutral-taupe mt-0.5">
                {deliveryMethod === "PICKUP"
                  ? STORE_COORDS.address
                  : deliveryMethod === "TAILOR_DELIVERY"
                  ? `${address} • Tél. tailleur : ${tailorPhone}`
                  : address}
              </p>
            </div>
            <div className="text-right">
              <span className="block text-[11px] text-neutral-taupe">Total à régler</span>
              <span className="ss-price-fcfa text-2xl">{formatFcfa(totalFcfa)}</span>
            </div>
          </div>

          {!session ? (
            <div className="bg-canvas-surface border border-brand-gold/60 rounded-card p-6 space-y-4 shadow-card max-w-2xl mx-auto">
              <div className="flex items-start gap-3">
                <div className="w-10 h-10 rounded-button bg-brand-gold/15 border border-brand-gold/40 flex items-center justify-center shrink-0">
                  <Lock className="w-5 h-5 text-brand-ebony" strokeWidth={1.5} />
                </div>
                <div>
                  <h2 className="font-serif text-xl font-semibold">
                    Identifiez-vous par téléphone pour payer
                  </h2>
                  <p className="text-xs text-neutral-taupe mt-0.5">
                    Votre panier et vos coordonnées de livraison sont conservés.
                  </p>
                </div>
              </div>

              <div className="grid grid-cols-2 gap-1 p-1 rounded-button bg-canvas-linen border border-neutral-sand">
                <button
                  type="button"
                  onClick={() => {
                    setAuthMode("login");
                    setAuthError(null);
                  }}
                  className={`py-2 text-xs font-semibold rounded-button ${
                    authMode === "login"
                      ? "bg-brand-ebony text-white"
                      : "text-neutral-taupe"
                  }`}
                >
                  Déjà client
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setAuthMode("register");
                    setAuthError(null);
                  }}
                  className={`py-2 text-xs font-semibold rounded-button ${
                    authMode === "register"
                      ? "bg-brand-ebony text-white"
                      : "text-neutral-taupe"
                  }`}
                >
                  Nouveau client
                </button>
              </div>

              <form onSubmit={handleInlineAuth} className="space-y-3">
                {authMode === "register" && (
                  <div className="grid grid-cols-2 gap-3">
                    <input
                      required
                      placeholder="Prénom *"
                      value={authFirstName}
                      onChange={(e) => setAuthFirstName(e.target.value)}
                      className="px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand"
                    />
                    <input
                      required
                      placeholder="Nom *"
                      value={authLastName}
                      onChange={(e) => setAuthLastName(e.target.value)}
                      className="px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand"
                    />
                  </div>
                )}
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <input
                    required
                    type="tel"
                    placeholder="Téléphone (ex: 77 450 12 34) *"
                    value={authPhone}
                    onChange={(e) => setAuthPhone(e.target.value)}
                    className="px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand"
                  />
                  <input
                    required
                    type="password"
                    minLength={4}
                    placeholder="Mot de passe *"
                    value={authPassword}
                    onChange={(e) => setAuthPassword(e.target.value)}
                    className="px-3.5 py-2.5 text-sm rounded-button border border-neutral-sand"
                  />
                </div>
                {authError && (
                  <p className="text-xs text-status-danger font-medium">{authError}</p>
                )}
                <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
                  {authMode === "login" ? (
                    <button
                      type="button"
                      onClick={() => {
                        setAuthPhone("774501234");
                        setAuthPassword("client1234");
                      }}
                      className="text-xs font-semibold text-brand-terracotta hover:underline"
                    >
                      Pré-remplir démo (774501234)
                    </button>
                  ) : (
                    <span />
                  )}
                  <button
                    type="submit"
                    disabled={authSubmitting}
                    className="px-5 py-2.5 rounded-button bg-brand-ebony text-white text-xs font-semibold disabled:opacity-50"
                  >
                    {authSubmitting
                      ? "Vérification..."
                      : authMode === "register"
                      ? "Créer & passer au paiement"
                      : "Valider & passer au paiement"}
                  </button>
                </div>
              </form>
            </div>
          ) : (
            <div className="bg-canvas-surface border border-neutral-sand rounded-card p-6 space-y-5 shadow-card max-w-2xl mx-auto">
              <h2 className="font-serif text-xl font-semibold">
                Étape 2 — Paiement simulé
              </h2>

              {error && (
                <div className="p-3 rounded-button bg-status-danger/10 border border-status-danger/30 text-status-danger text-xs font-medium">
                  {error}
                </div>
              )}

              <SimulatedPaymentBox
                amountFcfa={totalFcfa}
                method={paymentMethod}
                onChangeMethod={setPaymentMethod}
                onConfirmPayment={handleConfirmOrderAndPayment}
                submitting={submitting}
              />
            </div>
          )}
        </div>
      )}
    </div>
  );
}
