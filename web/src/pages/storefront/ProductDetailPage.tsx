import { useEffect, useRef, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import {
  ArrowLeft,
  Check,
  Minus,
  Plus,
  ShoppingBag,
  ZoomIn,
} from "lucide-react";
import { useCart } from "../../context/CartContext";
import { api } from "../../services/api";
import { formatFcfa, type Product, type ProductImage } from "../../types";

export function ProductDetailPage() {
  const { slug } = useParams<{ slug: string }>();
  const navigate = useNavigate();
  const { addItem } = useCart();

  const [product, setProduct] = useState<Product | null>(null);
  const [selectedImage, setSelectedImage] = useState<ProductImage | null>(null);
  const [selectedVideo, setSelectedVideo] = useState<string | null>(null);
  const [textureZoomOpen, setTextureZoomOpen] = useState(false);
  const [zoomScale, setZoomScale] = useState(2);
  const [panOffset, setPanOffset] = useState({ x: 0, y: 0 });
  const dragStartRef = useRef<{ x: number; y: number } | null>(null);
  const [quantity, setQuantity] = useState<number>(1);
  const [qtyInput, setQtyInput] = useState<string>("1");
  const [addedFeedback, setAddedFeedback] = useState(false);
  const [loading, setLoading] = useState(true);
  const viewedProductIdRef = useRef<string | null>(null);

  useEffect(() => {
    if (!slug) return;
    setLoading(true);
    api
      .getProductBySlug(slug)
      .then((prod) => {
        setProduct(prod);
        setQuantity(prod.min_order_qty);
        setQtyInput(String(prod.min_order_qty));
        const primary =
          prod.images.find((i) => i.is_primary) || prod.images[0] || null;
        setSelectedImage(primary);
        if (viewedProductIdRef.current !== prod.id) {
          viewedProductIdRef.current = prod.id;
          api.recordProductView(prod.id).catch(() => {});
        }
      })
      .catch(() => setProduct(null))
      .finally(() => setLoading(false));
  }, [slug]);

  if (loading) {
    return (
      <div className="max-w-7xl mx-auto px-4 py-12">
        <div className="h-96 rounded-card bg-canvas-surface border border-neutral-sand animate-pulse" />
      </div>
    );
  }

  if (!product) {
    return (
      <div className="max-w-3xl mx-auto px-4 py-16 text-center">
        <h1 className="font-serif text-2xl font-semibold">Tissu introuvable</h1>
        <Link
          to="/"
          className="inline-block mt-4 px-5 py-2.5 rounded-button bg-brand-ebony text-white text-sm"
        >
          Retour au catalogue
        </Link>
      </div>
    );
  }

  const textureImage =
    product.images.find((i) => i.aspect_type === "TEXTURE_1_1") ||
    selectedImage;

  const clampQty = (raw: number) => {
    if (Number.isNaN(raw)) return product.min_order_qty;
    const clamped = Math.max(
      product.min_order_qty,
      Math.min(product.stock_quantity, raw)
    );
    return Number(clamped.toFixed(2));
  };

  const setSyncedQty = (next: number) => {
    const clamped = clampQty(next);
    setQuantity(clamped);
    setQtyInput(String(clamped));
  };

  const dynamicTotalFcfa = Math.round(quantity * product.price_fcfa);

  const handleAddToCart = () => {
    if (!product.in_stock) return;
    const parsed = Number(qtyInput.replace(",", "."));
    const finalQty = Number.isNaN(parsed) ? quantity : clampQty(parsed);
    setSyncedQty(finalQty);
    addItem(product, finalQty);
    setAddedFeedback(true);
    setTimeout(() => setAddedFeedback(false), 3000);
  };

  return (
    <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-10">
      <Link
        to="/"
        className="inline-flex items-center gap-2 text-xs font-medium text-neutral-taupe hover:text-brand-ebony mb-6"
      >
        <ArrowLeft className="w-4 h-4" strokeWidth={1.5} />
        Retour au catalogue
      </Link>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-10">
        {/* Galerie photos : 4:5 + Zoom 1:1 + Vidéos */}
        <div className="lg:col-span-6 space-y-4">
          <div className="relative rounded-card overflow-hidden bg-canvas-surface border border-neutral-sand">
            <div
              className={
                selectedImage?.aspect_type === "TEXTURE_1_1" && !selectedVideo
                  ? "aspect-fabric-texture"
                  : "aspect-fabric-worn"
              }
            >
              {selectedVideo ? (
                <video
                  key={selectedVideo}
                  src={selectedVideo}
                  controls
                  playsInline
                  className="w-full h-full object-cover bg-brand-ebony"
                />
              ) : (
                selectedImage && (
                  <img
                    src={selectedImage.image_url}
                    alt={selectedImage.alt_text || product.name}
                    className="w-full h-full object-cover"
                  />
                )
              )}
            </div>

            {textureImage && !selectedVideo && (
              <button
                type="button"
                onClick={() => setTextureZoomOpen(true)}
                className="absolute bottom-4 right-4 inline-flex items-center gap-2 px-3.5 py-2 rounded-button bg-canvas-surface/95 backdrop-blur border border-neutral-sand text-xs font-semibold text-brand-ebony shadow-card hover:border-brand-ebony"
              >
                <ZoomIn className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                Zoom Texture 1:1
              </button>
            )}
          </div>

          {(product.images.length > 1 || (product.videos?.length ?? 0) > 0) && (
            <div className="flex flex-wrap gap-3">
              {product.images.map((img) => (
                <button
                  key={img.id}
                  type="button"
                  onClick={() => {
                    setSelectedVideo(null);
                    setSelectedImage(img);
                  }}
                  className={`relative w-20 h-20 rounded-card overflow-hidden border-2 transition ${
                    !selectedVideo && selectedImage?.id === img.id
                      ? "border-brand-gold"
                      : "border-neutral-sand opacity-75 hover:opacity-100"
                  }`}
                >
                  <img
                    src={img.image_url}
                    alt={img.alt_text || ""}
                    className="w-full h-full object-cover"
                  />
                  <span className="absolute bottom-0 inset-x-0 bg-brand-ebony/75 text-white text-[9px] py-0.5 text-center">
                    {img.aspect_type === "TEXTURE_1_1" ? "Zoom 1:1" : "Photo"}
                  </span>
                </button>
              ))}
              {(product.videos || []).map((vid, vIdx) => (
                <button
                  key={`vid-${vIdx}`}
                  type="button"
                  onClick={() => setSelectedVideo(vid)}
                  className={`relative w-20 h-20 rounded-card overflow-hidden border-2 bg-brand-ebony text-white flex flex-col items-center justify-center gap-1 transition ${
                    selectedVideo === vid
                      ? "border-brand-gold"
                      : "border-neutral-sand opacity-80 hover:opacity-100"
                  }`}
                >
                  <span className="text-brand-gold text-lg leading-none">▶</span>
                  <span className="text-[10px] font-semibold">
                    Vidéo {vIdx + 1}
                  </span>
                </button>
              ))}
            </div>
          )}
        </div>

        {/* Fiche & Choix strict du métrage [min_order_qty, stock_quantity] */}
        <div className="lg:col-span-6">
          <div className="bg-canvas-surface border border-neutral-sand rounded-card p-6 sm:p-8">
            <div className="flex flex-wrap items-center gap-2 mb-3">
              <span className="text-xs uppercase tracking-[0.18em] text-neutral-taupe">
                {product.category?.name || "Tissu d'exception"}
              </span>
              {product.is_new_arrival && (
                <span className="px-2.5 py-0.5 rounded-badge bg-brand-terracotta text-white text-[11px] font-semibold">
                  Nouveau
                </span>
              )}
            </div>

            <h1 className="font-serif text-2xl sm:text-3xl font-semibold text-brand-ebony">
              {product.name}
            </h1>
            <p className="text-xs text-neutral-taupe mt-1">Réf. {product.sku}</p>

            {(product.colors?.length ?? 0) > 0 && (
              <div className="mt-3 flex flex-wrap items-center gap-1.5">
                <span className="text-[11px] text-neutral-taupe mr-1">Couleurs :</span>
                {product.colors!.map((col) => (
                  <span
                    key={col}
                    className="px-2.5 py-0.5 rounded-badge bg-canvas-linen border border-neutral-sand text-xs font-semibold text-brand-ebony"
                  >
                    {col}
                  </span>
                ))}
              </div>
            )}

            <div className="mt-5 pb-5 border-b border-neutral-sand flex items-baseline gap-3">
              <span className="ss-price-fcfa text-2xl sm:text-3xl">
                {formatFcfa(product.price_fcfa)}
              </span>
              <span className="text-sm text-neutral-taupe">
                par {product.unit_label}
              </span>
              {product.compare_at_fcfa && (
                <span className="text-sm text-neutral-taupe line-through ml-auto">
                  {formatFcfa(product.compare_at_fcfa)}
                </span>
              )}
            </div>

            <p className="text-sm text-brand-ebony/90 leading-relaxed mt-5">
              {product.description || product.short_description}
            </p>

            <dl className="grid grid-cols-2 gap-3 mt-6 p-4 rounded-card bg-canvas-linen border border-neutral-sand text-xs">
              <div>
                <dt className="text-neutral-taupe">Composition</dt>
                <dd className="font-semibold text-brand-ebony mt-0.5">
                  {product.material || "Sélection Sama Sagnsé"}
                </dd>
              </div>
              <div>
                <dt className="text-neutral-taupe">Laize (Largeur)</dt>
                <dd className="font-semibold text-brand-ebony mt-0.5">
                  {product.width_cm ? `${product.width_cm} cm` : "140 cm"}
                </dd>
              </div>
              <div>
                <dt className="text-neutral-taupe">Origine</dt>
                <dd className="font-semibold text-brand-ebony mt-0.5">
                  {product.origin || "Dakar / Import"}
                </dd>
              </div>
              <div>
                <dt className="text-neutral-taupe">Bornes de commande</dt>
                <dd className="font-semibold text-brand-ebony mt-0.5">
                  Min {product.min_order_qty} — Max {product.stock_quantity} {product.unit_label}
                </dd>
              </div>
            </dl>

            {product.in_stock ? (
              <div className="mt-6 space-y-5">
                <div className="p-4 rounded-card border border-neutral-sand bg-canvas-linen space-y-3">
                  <div className="flex flex-wrap justify-between gap-2 text-xs">
                    <span className="font-semibold text-brand-ebony">
                      Nombre de {product.unit_label}s à acheter
                    </span>
                    <span className="text-neutral-taupe">
                      Minimum : <strong>{product.min_order_qty}</strong> • Maximum (stock) :{" "}
                      <strong className="text-status-success">{product.stock_quantity}</strong>
                    </span>
                  </div>

                  {/* Sélecteur - / saisie directe / + */}
                  <div className="flex items-center justify-between gap-4">
                    <div className="flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => setSyncedQty(quantity - product.qty_step)}
                        disabled={quantity <= product.min_order_qty}
                        className="w-10 h-10 rounded-button bg-canvas-surface border border-neutral-sand flex items-center justify-center disabled:opacity-40 hover:border-brand-ebony"
                        aria-label="Diminuer le métrage"
                      >
                        <Minus className="w-4 h-4" strokeWidth={1.5} />
                      </button>

                      <input
                        type="number"
                        inputMode="decimal"
                        min={product.min_order_qty}
                        max={product.stock_quantity}
                        step={product.qty_step}
                        value={qtyInput}
                        onChange={(e) => {
                          const raw = e.target.value;
                          setQtyInput(raw);
                          const parsed = Number(raw.replace(",", "."));
                          if (
                            raw !== "" &&
                            !Number.isNaN(parsed) &&
                            parsed >= product.min_order_qty &&
                            parsed <= product.stock_quantity
                          ) {
                            setQuantity(Number(parsed.toFixed(2)));
                          }
                        }}
                        onBlur={(e) => {
                          const parsed = Number(e.target.value.replace(",", "."));
                          setSyncedQty(
                            e.target.value === "" || Number.isNaN(parsed)
                              ? product.min_order_qty
                              : parsed
                          );
                        }}
                        className="w-24 h-10 text-center rounded-button border border-neutral-sand bg-canvas-surface ss-price-fcfa text-base focus:outline-none focus:border-brand-ebony"
                      />

                      <button
                        type="button"
                        onClick={() => setSyncedQty(quantity + product.qty_step)}
                        disabled={quantity + product.qty_step > product.stock_quantity}
                        className="w-10 h-10 rounded-button bg-canvas-surface border border-neutral-sand flex items-center justify-center disabled:opacity-40 hover:border-brand-ebony"
                        aria-label="Augmenter le métrage"
                      >
                        <Plus className="w-4 h-4" strokeWidth={1.5} />
                      </button>
                    </div>

                    <div className="text-right">
                      <span className="block text-[11px] text-neutral-taupe">
                        Total ({quantity} {product.unit_label})
                      </span>
                      <span className="ss-price-fcfa text-xl text-brand-ebony">
                        {formatFcfa(dynamicTotalFcfa)}
                      </span>
                    </div>
                  </div>

                  {/* Curseur borné [min_order_qty, stock_quantity] */}
                  {product.stock_quantity > product.min_order_qty && (
                    <input
                      type="range"
                      min={product.min_order_qty}
                      max={product.stock_quantity}
                      step={product.qty_step}
                      value={quantity}
                      onChange={(e) => setSyncedQty(Number(e.target.value))}
                      className="w-full accent-brand-gold cursor-pointer"
                    />
                  )}
                </div>

                <div className="flex flex-col sm:flex-row gap-3">
                  <button
                    type="button"
                    onClick={handleAddToCart}
                    className="flex-1 inline-flex items-center justify-center gap-2.5 px-6 py-4 rounded-button bg-brand-ebony text-white text-sm font-semibold hover:bg-brand-ebony/90 transition"
                  >
                    {addedFeedback ? (
                      <>
                        <Check className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                        Ajouté au panier !
                      </>
                    ) : (
                      <>
                        <ShoppingBag
                          className="w-4 h-4 text-brand-gold"
                          strokeWidth={1.5}
                        />
                        {`Ajouter au panier • ${formatFcfa(dynamicTotalFcfa)}`}
                      </>
                    )}
                  </button>

                  {addedFeedback && (
                    <button
                      type="button"
                      onClick={() => navigate("/panier")}
                      className="px-5 py-4 rounded-button border border-brand-gold bg-brand-gold/15 text-brand-ebony text-sm font-semibold"
                    >
                      Voir mon panier
                    </button>
                  )}
                </div>
              </div>
            ) : (
              <div className="mt-6 p-4 rounded-button bg-status-danger/10 border border-status-danger/30 text-status-danger text-sm font-medium">
                Ce tissu est momentanément en rupture de stock.
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Modale Zoom Texture 1:1 interactive (niveaux, curseur & glisser) */}
      {textureZoomOpen && textureImage && (
        <div
          className="fixed inset-0 z-50 bg-brand-ebony/85 backdrop-blur-sm flex items-center justify-center p-4"
          onClick={() => setTextureZoomOpen(false)}
        >
          <div
            className="bg-canvas-surface rounded-card max-w-2xl w-full p-4 border border-neutral-sand shadow-modal space-y-3"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between">
              <div>
                <h3 className="font-serif text-lg font-semibold">
                  Inspection Texture & Trame (Ratio 1:1)
                </h3>
                <p className="text-xs text-neutral-taupe">
                  {product.name} • Glissez l’image pour inspecter les détails ({zoomScale.toFixed(1)}×)
                </p>
              </div>
              <button
                type="button"
                onClick={() => {
                  setTextureZoomOpen(false);
                  setPanOffset({ x: 0, y: 0 });
                }}
                className="px-3 py-1.5 text-xs font-semibold rounded-button border border-neutral-sand"
              >
                Fermer
              </button>
            </div>

            <div
              className="aspect-fabric-texture max-h-[60vh] mx-auto rounded-card overflow-hidden border border-neutral-sand bg-canvas-linen select-none cursor-grab active:cursor-grabbing"
              onPointerDown={(e) => {
                (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
                dragStartRef.current = {
                  x: e.clientX - panOffset.x,
                  y: e.clientY - panOffset.y,
                };
              }}
              onPointerMove={(e) => {
                if (!dragStartRef.current || zoomScale <= 1) return;
                setPanOffset({
                  x: e.clientX - dragStartRef.current.x,
                  y: e.clientY - dragStartRef.current.y,
                });
              }}
              onPointerUp={() => {
                dragStartRef.current = null;
              }}
              onDoubleClick={() => {
                setZoomScale((s) => (s > 1.5 ? 1 : 2.5));
                setPanOffset({ x: 0, y: 0 });
              }}
            >
              <img
                src={textureImage.image_url}
                alt={`Texture 1:1 ${product.name}`}
                draggable={false}
                className="w-full h-full object-cover transition-transform duration-150"
                style={{
                  transform: `translate(${panOffset.x}px, ${panOffset.y}px) scale(${zoomScale})`,
                }}
              />
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 pt-1">
              <div className="flex items-center gap-1.5">
                {[1, 2, 3, 4].map((lvl) => (
                  <button
                    key={lvl}
                    type="button"
                    onClick={() => {
                      setZoomScale(lvl);
                      if (lvl === 1) setPanOffset({ x: 0, y: 0 });
                    }}
                    className={`px-3 py-1.5 rounded-button text-xs font-semibold border ${
                      Math.abs(zoomScale - lvl) < 0.25
                        ? "bg-brand-ebony text-white border-brand-ebony"
                        : "bg-canvas-linen border-neutral-sand text-brand-ebony"
                    }`}
                  >
                    {lvl}×
                  </button>
                ))}
              </div>
              <input
                type="range"
                min={1}
                max={4}
                step={0.1}
                value={zoomScale}
                onChange={(e) => {
                  const val = Number(e.target.value);
                  setZoomScale(val);
                  if (val === 1) setPanOffset({ x: 0, y: 0 });
                }}
                className="w-44 accent-brand-gold cursor-pointer"
              />
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
