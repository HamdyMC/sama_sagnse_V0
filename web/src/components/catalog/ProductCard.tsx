import { Link } from "react-router-dom";
import { ArrowUpRight } from "lucide-react";
import { formatFcfa, type Product } from "../../types";

export function ProductCard({ product }: { product: Product }) {
  const primaryImage =
    product.images.find((img) => img.is_primary) ||
    product.images.find((img) => img.aspect_type === "WORN_4_5") ||
    product.images[0];

  return (
    <Link
      to={`/tissus/${product.slug}`}
      className="ss-product-card group flex flex-col"
    >
      <div className="relative aspect-fabric-worn w-full bg-canvas-linen overflow-hidden">
        {primaryImage ? (
          <img
            src={primaryImage.image_url}
            alt={primaryImage.alt_text || product.name}
            loading="lazy"
            className="w-full h-full object-cover transition-transform duration-500 group-hover:scale-105"
          />
        ) : (
          <div className="w-full h-full flex items-center justify-center text-neutral-taupe text-xs">
            Aperçu tissu
          </div>
        )}

        <div className="absolute top-3 left-3 flex flex-col gap-1.5">
          {product.is_new_arrival && (
            <span className="px-2.5 py-1 rounded-badge bg-brand-terracotta text-white text-[11px] font-semibold uppercase tracking-wider">
              Nouveau
            </span>
          )}
          {product.is_featured && !product.is_new_arrival && (
            <span className="px-2.5 py-1 rounded-badge bg-brand-gold text-brand-ebony text-[11px] font-semibold uppercase tracking-wider">
              Sélection
            </span>
          )}
        </div>

        {(product.videos?.length ?? 0) > 0 && (
          <div className="absolute top-3 right-3 px-2 py-1 rounded-badge bg-brand-ebony/85 text-brand-gold text-[10px] font-semibold">
            ▶ Vidéo
          </div>
        )}

        <div className="absolute bottom-3 left-3">
          {!product.in_stock ? (
            <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-badge bg-canvas-surface/95 text-status-danger text-xs font-semibold border border-status-danger/25">
              <span className="w-1.5 h-1.5 rounded-full bg-status-danger" />
              Rupture
            </span>
          ) : product.is_low_stock ? (
            <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-badge bg-canvas-surface/95 text-status-warning text-xs font-semibold border border-status-warning/25">
              <span className="w-1.5 h-1.5 rounded-full bg-status-warning" />
              Max {product.stock_quantity} {product.unit_label}
            </span>
          ) : (
            <span className="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-badge bg-canvas-surface/95 text-status-success text-xs font-medium border border-neutral-sand">
              <span className="w-1.5 h-1.5 rounded-full bg-status-success" />
              En stock ({product.stock_quantity} {product.unit_label})
            </span>
          )}
        </div>
      </div>

      <div className="p-4 flex-1 flex flex-col justify-between">
        <div>
          <p className="text-[11px] uppercase tracking-[0.16em] text-neutral-taupe mb-1">
            {product.category?.name || "Collection Sama Sagnsé"}
          </p>
          <h3 className="font-serif text-lg font-semibold text-brand-ebony group-hover:text-brand-terracotta transition-colors line-clamp-2">
            {product.name}
          </h3>
          <p className="text-xs text-neutral-taupe mt-1">
            Min. {product.min_order_qty} {product.unit_label} • Max. {product.stock_quantity} {product.unit_label}
          </p>
          {(product.colors?.length ?? 0) > 0 && (
            <p className="text-[11px] text-brand-ebony/80 mt-1 truncate">
              Couleurs : {product.colors!.join(" • ")}
            </p>
          )}
        </div>

        <div className="mt-4 pt-3 border-t border-neutral-sand flex items-baseline justify-between">
          <div>
            <span className="ss-price-fcfa text-base">
              {formatFcfa(product.price_fcfa)}
            </span>
            <span className="text-xs text-neutral-taupe">
              {" "}
              / {product.unit_label}
            </span>
          </div>
          <span className="inline-flex items-center justify-center w-8 h-8 rounded-full border border-neutral-sand text-brand-ebony group-hover:bg-brand-ebony group-hover:text-white transition">
            <ArrowUpRight className="w-4 h-4" strokeWidth={1.5} />
          </span>
        </div>
      </div>
    </Link>
  );
}
