import { useEffect, useState } from "react";
import { useSearchParams } from "react-router-dom";
import { Search, SlidersHorizontal } from "lucide-react";
import { ProductCard } from "../../components/catalog/ProductCard";
import { UpcomingTailorTeaser } from "../../components/home/UpcomingTailorTeaser";
import { useAuth } from "../../context/AuthContext";
import { api } from "../../services/api";
import type { Category, Product } from "../../types";

export function CatalogPage() {
  const { session } = useAuth();
  const [searchParams, setSearchParams] = useSearchParams();
  const activeCategory = searchParams.get("categorie") || "";

  const [categories, setCategories] = useState<Category[]>([]);
  const [products, setProducts] = useState<Product[]>([]);
  const [allColors, setAllColors] = useState<string[]>([]);
  const [selectedColor, setSelectedColor] = useState("");
  const [search, setSearch] = useState("");
  const [inStockOnly, setInStockOnly] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api.getCategories().then(setCategories).catch(() => {});
    api
      .getProducts()
      .then((all) => {
        const set = new Set<string>();
        for (const p of all) {
          for (const c of p.colors || []) {
            if (c.trim()) set.add(c.trim());
          }
        }
        setAllColors(Array.from(set).sort());
      })
      .catch(() => {});
  }, []);

  useEffect(() => {
    setLoading(true);
    setError(null);
    api
      .getProducts({
        categorySlug: activeCategory || undefined,
        color: selectedColor || undefined,
        inStockOnly,
        search: search.trim() || undefined,
      })
      .then(setProducts)
      .catch((err) =>
        setError(err instanceof Error ? err.message : "Erreur de chargement.")
      )
      .finally(() => setLoading(false));
  }, [activeCategory, selectedColor, inStockOnly, search]);

  const selectCategory = (slug: string) => {
    if (!slug) {
      searchParams.delete("categorie");
    } else {
      searchParams.set("categorie", slug);
    }
    setSearchParams(searchParams);
  };

  return (
    <div>
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-10">
        <div className="mb-8 flex flex-col sm:flex-row sm:items-end justify-between gap-4">
          <div>
            <p className="text-xs uppercase tracking-[0.2em] text-neutral-taupe">
              Bienvenue {session?.user.first_name || ""} • Sama Sagnsé
            </p>
            <h1 className="font-serif text-3xl sm:text-4xl font-semibold mt-1">
              Nos tissus d’exception
            </h1>
            <p className="text-sm text-neutral-taupe mt-1">
              Sélectionnez votre étoffe, ajustez votre métrage entre le minimum autorisé et le stock disponible.
            </p>
          </div>
        </div>

        {/* Barre de filtres */}
        <div className="bg-canvas-surface border border-neutral-sand rounded-card p-4 mb-8 space-y-4">
          <div className="flex flex-col md:flex-row gap-4 justify-between">
            <div className="relative flex-1 max-w-md">
              <Search
                className="w-4 h-4 text-neutral-taupe absolute left-3.5 top-1/2 -translate-y-1/2"
                strokeWidth={1.5}
              />
              <input
                type="search"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Rechercher un tissu, matière ou couleur (Or, Prune, Émeraude...)"
                className="w-full pl-10 pr-4 py-2.5 text-sm rounded-button border border-neutral-sand bg-canvas-linen/50 focus:outline-none focus:border-brand-ebony"
              />
            </div>

            <label className="inline-flex items-center gap-2.5 text-sm text-brand-ebony cursor-pointer select-none">
              <input
                type="checkbox"
                checked={inStockOnly}
                onChange={(e) => setInStockOnly(e.target.checked)}
                className="w-4 h-4 accent-brand-ebony rounded"
              />
              <SlidersHorizontal className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
              En stock uniquement
            </label>
          </div>

          <div className="flex flex-wrap gap-2 pt-2 border-t border-neutral-sand">
            <button
              type="button"
              onClick={() => selectCategory("")}
              className={`px-3.5 py-1.5 rounded-button text-xs font-semibold transition ${
                activeCategory === ""
                  ? "bg-brand-ebony text-white"
                  : "bg-canvas-linen text-neutral-taupe hover:text-brand-ebony"
              }`}
            >
              Toutes les étoffes
            </button>
            {categories.map((cat) => (
              <button
                key={cat.id}
                type="button"
                onClick={() => selectCategory(cat.slug)}
                className={`px-3.5 py-1.5 rounded-button text-xs font-semibold transition ${
                  activeCategory === cat.slug
                    ? "bg-brand-ebony text-white"
                    : "bg-canvas-linen text-neutral-taupe hover:text-brand-ebony"
                }`}
              >
                {cat.name}
              </button>
            ))}
          </div>

          {allColors.length > 0 && (
            <div className="flex flex-wrap items-center gap-2 pt-2 border-t border-neutral-sand">
              <span className="text-[11px] font-semibold uppercase tracking-wider text-neutral-taupe mr-1">
                Couleur :
              </span>
              <button
                type="button"
                onClick={() => setSelectedColor("")}
                className={`px-3 py-1 rounded-button text-xs font-semibold transition ${
                  selectedColor === ""
                    ? "bg-brand-ebony text-white"
                    : "bg-canvas-linen text-neutral-taupe hover:text-brand-ebony"
                }`}
              >
                Toutes
              </button>
              {allColors.map((col) => (
                <button
                  key={col}
                  type="button"
                  onClick={() => setSelectedColor(col)}
                  className={`px-3 py-1 rounded-button text-xs font-semibold transition ${
                    selectedColor === col
                      ? "bg-brand-ebony text-white"
                      : "bg-canvas-linen text-neutral-taupe hover:text-brand-ebony"
                  }`}
                >
                  {col}
                </button>
              ))}
            </div>
          )}
        </div>

        {error && (
          <div className="mb-6 p-4 rounded-card bg-status-danger/10 border border-status-danger/30 text-status-danger text-sm">
            {error}
          </div>
        )}

        <p className="text-xs text-neutral-taupe mb-4">
          {products.length} {products.length > 1 ? "tissus proposés" : "tissu proposé"}
        </p>

        {loading ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-6">
            {[1, 2, 3, 4].map((i) => (
              <div
                key={i}
                className="aspect-fabric-worn rounded-card bg-canvas-surface border border-neutral-sand animate-pulse"
              />
            ))}
          </div>
        ) : products.length === 0 ? (
          <div className="bg-canvas-surface border border-neutral-sand rounded-card p-12 text-center">
            <p className="font-serif text-xl text-brand-ebony">
              Aucun tissu ne correspond à votre sélection.
            </p>
            <button
              type="button"
              onClick={() => {
                setSearch("");
                setInStockOnly(false);
                selectCategory("");
              }}
              className="mt-4 px-5 py-2.5 rounded-button bg-brand-ebony text-white text-xs font-semibold"
            >
              Réinitialiser les filtres
            </button>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-6">
            {products.map((product) => (
              <ProductCard key={product.id} product={product} />
            ))}
          </div>
        )}
      </div>

      {/* Teaser statique Phase 2 */}
      <UpcomingTailorTeaser />
    </div>
  );
}
