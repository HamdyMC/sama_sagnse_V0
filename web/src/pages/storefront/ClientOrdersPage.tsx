import { useEffect, useState } from "react";
import { Link, useSearchParams } from "react-router-dom";
import {
  Calendar,
  CheckCircle2,
  Package,
  Phone,
  RefreshCw,
  Scissors,
  Star,
  Store,
  Truck,
  XCircle,
} from "lucide-react";
import { useAuth } from "../../context/AuthContext";
import { api } from "../../services/api";
import {
  formatDateFr,
  formatFcfa,
  ORDER_STATUS_META,
  PAYMENT_METHOD_LABEL,
  type Order,
  type OrderStatus,
} from "../../types";

const STEP_ORDER: OrderStatus[] = [
  "VALIDATED",
  "PREPARED",
  "IN_TRANSIT",
  "COMPLETED",
];

export function ClientOrdersPage() {
  const { session } = useAuth();
  const [searchParams] = useSearchParams();
  const createdRef = searchParams.get("created");

  const [orders, setOrders] = useState<Order[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [cancelOrderTarget, setCancelOrderTarget] = useState<Order | null>(null);
  const [cancelReason, setCancelReason] = useState("");
  const [submittingCancel, setSubmittingCancel] = useState(false);
  const [reviewOrder, setReviewOrder] = useState<Order | null>(null);
  const [deliveryRating, setDeliveryRating] = useState(5);
  const [productRating, setProductRating] = useState(5);
  const [reviewComment, setReviewComment] = useState("");
  const [submittingReview, setSubmittingReview] = useState(false);

  const loadOrders = async () => {
    setLoading(true);
    setError(null);
    try {
      const list = await api.getMyOrders();
      setOrders(list);
    } catch (err) {
      setError(err instanceof Error ? err.message : "Erreur de chargement.");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadOrders();
  }, []);

  const handleSubmitCancelRequest = async () => {
    if (!cancelOrderTarget) return;
    if (cancelReason.trim().length < 3) {
      setError("Veuillez préciser la raison de votre demande d'annulation.");
      return;
    }
    setSubmittingCancel(true);
    setError(null);
    try {
      await api.requestOrderCancellation(
        cancelOrderTarget.id,
        cancelReason.trim()
      );
      setCancelOrderTarget(null);
      setCancelReason("");
      await loadOrders();
    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : "Envoi de la demande d'annulation impossible."
      );
    } finally {
      setSubmittingCancel(false);
    }
  };

  const handleSubmitReview = async () => {
    if (!reviewOrder) return;
    setSubmittingReview(true);
    try {
      await api.submitOrderReview(reviewOrder.id, {
        delivery_rating: deliveryRating,
        product_rating: productRating,
        comment: reviewComment.trim() || undefined,
      });
      setReviewOrder(null);
      setReviewComment("");
      await loadOrders();
    } catch (err) {
      setError(
        err instanceof Error ? err.message : "Envoi de l'avis impossible."
      );
    } finally {
      setSubmittingReview(false);
    }
  };

  return (
    <div className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 py-10">
      <div className="flex flex-wrap items-end justify-between gap-4 mb-8">
        <div>
          <p className="text-xs uppercase tracking-[0.2em] text-neutral-taupe">
            Espace Client • {session?.user.full_name} ({session?.user.phone})
          </p>
          <h1 className="font-serif text-3xl sm:text-4xl font-semibold mt-1">
            Mes commandes & suivi
          </h1>
          <p className="text-sm text-neutral-taupe mt-1">
            Toutes vos commandes sont automatiquement liées à votre compte (aucune référence à saisir).
          </p>
        </div>

        <button
          type="button"
          onClick={loadOrders}
          className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-button border border-neutral-sand bg-canvas-surface text-xs font-semibold hover:border-brand-ebony"
        >
          <RefreshCw
            className={`w-3.5 h-3.5 ${loading ? "animate-spin" : ""}`}
            strokeWidth={1.5}
          />
          Actualiser
        </button>
      </div>

      {createdRef && (
        <div className="mb-6 p-4 rounded-card bg-status-success/12 border border-status-success/30 text-status-success flex items-center gap-3 text-sm">
          <CheckCircle2 className="w-5 h-5 shrink-0" strokeWidth={1.5} />
          <span>
            <strong>Commande {createdRef} validée !</strong> Votre paiement simulé est confirmé et notre équipe prépare vos tissus.
          </span>
        </div>
      )}

      {error && (
        <div className="mb-6 p-4 rounded-card bg-status-danger/10 border border-status-danger/30 text-status-danger text-sm">
          {error}
        </div>
      )}

      {loading ? (
        <div className="space-y-4">
          {[1, 2].map((i) => (
            <div
              key={i}
              className="h-44 rounded-card bg-canvas-surface border border-neutral-sand animate-pulse"
            />
          ))}
        </div>
      ) : orders.length === 0 ? (
        <div className="bg-canvas-surface border border-neutral-sand rounded-card p-12 text-center">
          <Package
            className="w-10 h-10 text-brand-gold mx-auto mb-3"
            strokeWidth={1.5}
          />
          <h2 className="font-serif text-xl font-semibold">
            Aucune commande pour le moment
          </h2>
          <Link
            to="/"
            className="inline-block mt-4 px-5 py-2.5 rounded-button bg-brand-ebony text-white text-xs font-semibold"
          >
            Découvrir le catalogue
          </Link>
        </div>
      ) : (
        <div className="space-y-6">
          {orders.map((order) => {
            const meta = ORDER_STATUS_META[order.status];
            const currentIdx = STEP_ORDER.indexOf(order.status);

            return (
              <div
                key={order.id}
                className="bg-canvas-surface border border-neutral-sand rounded-card p-6 shadow-card space-y-5"
              >
                <div className="flex flex-wrap items-start justify-between gap-4 pb-4 border-b border-neutral-sand">
                  <div>
                    <div className="flex items-center gap-2.5">
                      <h2 className="font-serif text-xl font-semibold">
                        {order.order_number}
                      </h2>
                      <span
                        className={`inline-flex items-center gap-1.5 px-3 py-1 rounded-badge text-xs font-semibold border ${meta.badgeClass}`}
                      >
                        <span
                          className={`w-1.5 h-1.5 rounded-full ${meta.dotClass}`}
                        />
                        {meta.label}
                      </span>
                    </div>
                    <p className="text-xs text-neutral-taupe mt-1">
                      Passée le{" "}
                      {new Date(order.created_at).toLocaleString("fr-FR")} •{" "}
                      {PAYMENT_METHOD_LABEL[order.payment_method]}
                    </p>
                    {order.estimated_delivery_date && (
                      <p className="text-xs font-semibold text-brand-ebony mt-1 inline-flex items-center gap-1.5">
                        <Calendar className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
                        Livraison prévue : {formatDateFr(order.estimated_delivery_date)}
                      </p>
                    )}
                  </div>

                  <div className="text-right">
                    <span className="block text-[11px] text-neutral-taupe">
                      Total TTC
                    </span>
                    <span className="ss-price-fcfa text-xl">
                      {formatFcfa(order.total_fcfa)}
                    </span>
                  </div>
                </div>

                {order.status !== "CANCELLED" ? (
                  <div className="grid grid-cols-2 sm:grid-cols-4 gap-2.5">
                    {STEP_ORDER.map((step, idx) => {
                      const reached = idx <= currentIdx;
                      const current = idx === currentIdx;
                      return (
                        <div
                          key={step}
                          className={`p-3 rounded-card border text-center ${
                            current
                              ? "border-brand-gold bg-brand-gold/15"
                              : reached
                              ? "border-status-success/35 bg-status-success/5"
                              : "border-neutral-sand bg-canvas-linen/60 opacity-60"
                          }`}
                        >
                          <p className="text-[11px] font-semibold text-brand-ebony">
                            {idx + 1}. {ORDER_STATUS_META[step].label}
                          </p>
                        </div>
                      );
                    })}
                  </div>
                ) : (
                  <div className="p-3 rounded-button bg-status-danger/10 border border-status-danger/25 text-status-danger text-xs font-medium flex items-center gap-2">
                    <XCircle className="w-4 h-4 shrink-0" strokeWidth={1.5} />
                    Cette commande a été annulée et les métrages ont été remis en stock.
                  </div>
                )}

                <div className="grid grid-cols-1 md:grid-cols-2 gap-4 text-xs">
                  <div className="p-3.5 rounded-card bg-canvas-linen border border-neutral-sand">
                    <p className="font-semibold text-brand-ebony flex items-center gap-1.5 mb-1">
                      {order.delivery_method === "PICKUP" ? (
                        <>
                          <Store
                            className="w-4 h-4 text-brand-gold"
                            strokeWidth={1.5}
                          />
                          Retrait en boutique
                        </>
                      ) : order.delivery_method === "TAILOR_DELIVERY" ? (
                        <>
                          <Scissors
                            className="w-4 h-4 text-brand-gold"
                            strokeWidth={1.5}
                          />
                          Chez mon tailleur — {order.tailor_workshop_name || "Atelier"}
                        </>
                      ) : (
                        <>
                          <Truck
                            className="w-4 h-4 text-brand-gold"
                            strokeWidth={1.5}
                          />
                          Livraison à domicile — {order.delivery_zone_name}
                        </>
                      )}
                    </p>
                    <p className="text-neutral-taupe">
                      {order.delivery_address}
                      {order.tailor_phone ? ` • Tél. tailleur : ${order.tailor_phone}` : ""}
                    </p>
                  </div>

                  <div className="p-3.5 rounded-card bg-canvas-linen border border-neutral-sand">
                    <p className="font-semibold text-brand-ebony flex items-center gap-1.5 mb-1">
                      <Phone
                        className="w-4 h-4 text-brand-gold"
                        strokeWidth={1.5}
                      />
                      Informations livreur
                    </p>
                    {order.courier_name ? (
                      <p className="text-neutral-taupe">
                        <strong className="text-brand-ebony">
                          {order.courier_name}
                        </strong>{" "}
                        • {order.courier_phone}
                        {order.status === "IN_TRANSIT" &&
                          " — En route vers votre adresse"}
                      </p>
                    ) : order.delivery_method === "PICKUP" ? (
                      <p className="text-neutral-taupe">
                        Disponible à l’accueil de la boutique Sama Sagnsé Dakar Plateau.
                      </p>
                    ) : (
                      <p className="text-neutral-taupe">
                        En attente de prise en charge par un livreur. Le statut passera à « En cours d’expédition » au départ de la course.
                      </p>
                    )}
                  </div>
                </div>

                <div className="border border-neutral-sand rounded-card divide-y divide-neutral-sand text-xs">
                  {order.items.map((item) => (
                    <div key={item.id} className="p-3 flex justify-between">
                      <span>
                        <strong>{item.product_name}</strong> — {item.quantity}{" "}
                        {item.unit_label} × {formatFcfa(item.unit_price_fcfa)}
                      </span>
                      <span className="ss-price-fcfa">
                        {formatFcfa(item.line_total_fcfa)}
                      </span>
                    </div>
                  ))}
                </div>

                {order.review && (
                  <div className="p-3.5 rounded-card bg-status-success/10 border border-status-success/30 text-xs space-y-1">
                    <p className="font-semibold text-status-success">
                      Merci pour votre avis • Livraison {order.review.delivery_rating}/5 ★ • Produit {order.review.product_rating}/5 ★
                    </p>
                    {order.review.comment && (
                      <p className="text-neutral-taupe italic">
                        « {order.review.comment} »
                      </p>
                    )}
                  </div>
                )}

                {order.cancellation_request && order.status !== "CANCELLED" && (
                  <div
                    className={`p-3.5 rounded-card border text-xs space-y-1 ${
                      order.cancellation_request.status === "PENDING"
                        ? "bg-status-warning/12 border-status-warning/40 text-brand-ebony"
                        : "bg-canvas-linen border-neutral-sand text-neutral-taupe"
                    }`}
                  >
                    <p className="font-semibold">
                      {order.cancellation_request.status === "PENDING"
                        ? "Demande d’annulation en attente de validation par l’administrateur"
                        : "Demande d’annulation refusée par la boutique"}
                    </p>
                    <p className="italic">
                      Motif : « {order.cancellation_request.reason} »
                    </p>
                  </div>
                )}

                <div className="flex flex-wrap items-center justify-end gap-3">
                  {order.status === "VALIDATED" &&
                    order.cancellation_request?.status !== "PENDING" && (
                      <button
                        type="button"
                        onClick={() => {
                          setCancelReason("");
                          setCancelOrderTarget(order);
                        }}
                        className="px-3.5 py-2 rounded-button border border-status-danger/35 text-status-danger text-xs font-semibold hover:bg-status-danger/10"
                      >
                        Demander l’annulation
                      </button>
                    )}
                  {(order.status === "PREPARED" ||
                    order.status === "IN_TRANSIT") && (
                    <span className="text-[11px] italic text-neutral-taupe">
                      Tissu déjà préparé : l’annulation client n’est plus possible.
                    </span>
                  )}
                  {order.status === "COMPLETED" && !order.review && (
                    <button
                      type="button"
                      onClick={() => {
                        setDeliveryRating(5);
                        setProductRating(5);
                        setReviewComment("");
                        setReviewOrder(order);
                      }}
                      className="inline-flex items-center gap-1.5 px-4 py-2 rounded-button bg-brand-ebony text-white text-xs font-semibold hover:bg-brand-ebony/90"
                    >
                      <Star className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
                      Donner un avis
                    </button>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      )}

      {cancelOrderTarget && (
        <div
          className="fixed inset-0 z-50 bg-brand-ebony/75 flex items-center justify-center p-4"
          onClick={() => setCancelOrderTarget(null)}
        >
          <div
            className="bg-canvas-surface rounded-card max-w-md w-full p-6 border border-neutral-sand space-y-4"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="font-serif text-xl font-semibold">
              Demande d’annulation — {cancelOrderTarget.order_number}
            </h3>
            <p className="text-xs text-neutral-taupe leading-relaxed">
              Votre demande sera transmise à l’administrateur Sama Sagnsé. Seule
              l’administration peut annuler définitivement une commande, avant
              préparation du tissu.
            </p>
            <div>
              <label className="block text-xs font-semibold mb-1.5">
                Raison de la demande *
              </label>
              <textarea
                rows={3}
                value={cancelReason}
                onChange={(e) => setCancelReason(e.target.value)}
                placeholder="Expliquez brièvement pourquoi vous souhaitez annuler..."
                className="w-full px-3 py-2 text-xs rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
              />
            </div>
            <div className="flex justify-end gap-2 pt-1">
              <button
                type="button"
                onClick={() => setCancelOrderTarget(null)}
                className="px-4 py-2 rounded-button border border-neutral-sand text-xs font-semibold"
              >
                Fermer
              </button>
              <button
                type="button"
                disabled={submittingCancel}
                onClick={handleSubmitCancelRequest}
                className="px-5 py-2 rounded-button bg-status-danger text-white text-xs font-semibold disabled:opacity-50"
              >
                {submittingCancel ? "Envoi..." : "Envoyer la demande"}
              </button>
            </div>
          </div>
        </div>
      )}

      {reviewOrder && (
        <div
          className="fixed inset-0 z-50 bg-brand-ebony/75 flex items-center justify-center p-4"
          onClick={() => setReviewOrder(null)}
        >
          <div
            className="bg-canvas-surface rounded-card max-w-md w-full p-6 border border-neutral-sand space-y-4"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between">
              <h3 className="font-serif text-xl font-semibold">
                Votre avis — {reviewOrder.order_number}
              </h3>
              <button
                type="button"
                onClick={() => setReviewOrder(null)}
                className="text-xs font-semibold text-neutral-taupe"
              >
                Fermer
              </button>
            </div>

            <div className="space-y-3">
              <div>
                <p className="text-xs font-semibold mb-1.5">
                  Satisfaction livraison
                </p>
                <div className="flex gap-1.5">
                  {[1, 2, 3, 4, 5].map((n) => (
                    <button
                      key={n}
                      type="button"
                      onClick={() => setDeliveryRating(n)}
                      className="p-1"
                    >
                      <Star
                        className={`w-6 h-6 ${
                          n <= deliveryRating
                            ? "text-brand-gold fill-brand-gold"
                            : "text-neutral-sand"
                        }`}
                      />
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <p className="text-xs font-semibold mb-1.5">
                  Satisfaction produit / tissu
                </p>
                <div className="flex gap-1.5">
                  {[1, 2, 3, 4, 5].map((n) => (
                    <button
                      key={n}
                      type="button"
                      onClick={() => setProductRating(n)}
                      className="p-1"
                    >
                      <Star
                        className={`w-6 h-6 ${
                          n <= productRating
                            ? "text-brand-gold fill-brand-gold"
                            : "text-neutral-sand"
                        }`}
                      />
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <label className="block text-xs font-semibold mb-1">
                  Commentaire (optionnel)
                </label>
                <textarea
                  rows={2}
                  value={reviewComment}
                  onChange={(e) => setReviewComment(e.target.value)}
                  placeholder="Délai, emballage, qualité du tissu..."
                  className="w-full px-3 py-2 text-xs rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                />
              </div>
            </div>

            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setReviewOrder(null)}
                className="px-4 py-2 rounded-button border border-neutral-sand text-xs font-semibold"
              >
                Annuler
              </button>
              <button
                type="button"
                disabled={submittingReview}
                onClick={handleSubmitReview}
                className="px-5 py-2 rounded-button bg-brand-ebony text-white text-xs font-semibold disabled:opacity-50"
              >
                {submittingReview ? "Envoi..." : "Envoyer mon avis"}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
