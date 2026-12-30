import { useState, type ReactNode } from "react";
import { Link, NavLink, useNavigate } from "react-router-dom";
import {
  LogIn,
  LogOut,
  Menu,
  PackageCheck,
  ShoppingBag,
  User as UserIcon,
  X,
} from "lucide-react";
import { useAuth } from "../../context/AuthContext";
import { useCart } from "../../context/CartContext";

export function StoreLayout({ children }: { children: ReactNode }) {
  const { session, logout } = useAuth();
  const { totalItemsCount } = useCart();
  const navigate = useNavigate();
  const [mobileOpen, setMobileOpen] = useState(false);

  const navLinkClass = ({ isActive }: { isActive: boolean }) =>
    `text-sm font-medium transition-colors ${
      isActive
        ? "text-brand-ebony border-b-2 border-brand-gold pb-0.5"
        : "text-neutral-taupe hover:text-brand-ebony"
    }`;

  const handleLogout = () => {
    logout();
    navigate("/");
  };

  return (
    <div className="min-h-screen flex flex-col bg-canvas-linen text-brand-ebony pb-20 md:pb-0">
      {/* Bandeau boutique */}
      <div className="bg-brand-ebony text-canvas-linen text-xs py-2 px-4 text-center tracking-wide">
        Retrait gratuit en boutique Dakar Plateau ou livraison géolocalisée OpenStreetMap • Paiement simulé{" "}
        <span className="text-brand-gold font-medium">
          Wave, Max It & Carte Bancaire
        </span>
      </div>

      {/* Header principal épuré */}
      <header className="sticky top-0 z-40 bg-canvas-surface/95 backdrop-blur border-b border-neutral-sand">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-20 flex items-center justify-between">
          <Link to="/" className="flex items-center gap-3.5 group">
            <img
              src="/logo-mark.png"
              alt="Sama Sagnsé — L'Entrelacs S"
              className="w-12 h-12 object-contain transition-transform duration-300 group-hover:scale-105"
            />
            <div>
              <span className="block font-serif text-xl sm:text-2xl font-semibold tracking-wide text-brand-ebony leading-none">
                SAMA SAGNSÉ
              </span>
            </div>
          </Link>

          <nav className="hidden md:flex items-center gap-8">
            <NavLink to="/" end className={navLinkClass}>
              Catalogue
            </NavLink>
            <NavLink to="/panier" className={navLinkClass}>
              Panier {totalItemsCount > 0 ? `(${totalItemsCount})` : ""}
            </NavLink>
            <NavLink to="/commandes" className={navLinkClass}>
              Mes commandes
            </NavLink>
          </nav>

          <div className="flex items-center gap-2.5">
            {session ? (
              <>
                <div className="hidden sm:flex items-center gap-2 px-3 py-1.5 rounded-button border border-neutral-sand bg-canvas-linen text-xs">
                  <UserIcon className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
                  <span className="font-semibold">{session.user.full_name}</span>
                </div>

                {session.user.role === "CLIENT" && (
                  <Link
                    to="/panier"
                    className="relative inline-flex items-center gap-2 px-3.5 py-2 rounded-button bg-brand-ebony text-canvas-surface text-sm font-medium hover:bg-brand-ebony/90 transition"
                  >
                    <ShoppingBag className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                    <span className="hidden sm:inline">Panier</span>
                    {totalItemsCount > 0 && (
                      <span className="inline-flex items-center justify-center min-w-[20px] h-5 px-1.5 text-xs font-semibold rounded-full bg-brand-terracotta text-white">
                        {totalItemsCount}
                      </span>
                    )}
                  </Link>
                )}

                {session.user.role !== "CLIENT" && (
                  <Link
                    to={session.user.role === "ADMIN" ? "/admin" : "/livreur"}
                    className="px-3.5 py-2 rounded-button bg-brand-ebony text-white text-xs font-semibold"
                  >
                    Mon espace
                  </Link>
                )}

                <button
                  type="button"
                  onClick={handleLogout}
                  title="Déconnexion"
                  className="hidden sm:inline-flex items-center gap-1.5 px-3 py-2 rounded-button border border-neutral-sand text-xs font-medium text-neutral-taupe hover:text-brand-ebony hover:border-brand-ebony"
                >
                  <LogOut className="w-3.5 h-3.5" strokeWidth={1.5} />
                  Quitter
                </button>
              </>
            ) : (
              <>
                <Link
                  to="/panier"
                  className="relative inline-flex items-center gap-2 px-3.5 py-2 rounded-button border border-neutral-sand bg-canvas-linen text-brand-ebony text-sm font-medium hover:border-brand-ebony transition"
                >
                  <ShoppingBag className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                  <span className="hidden sm:inline">Panier</span>
                  {totalItemsCount > 0 && (
                    <span className="inline-flex items-center justify-center min-w-[20px] h-5 px-1.5 text-xs font-semibold rounded-full bg-brand-terracotta text-white">
                      {totalItemsCount}
                    </span>
                  )}
                </Link>
                <Link
                  to="/connexion"
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-button bg-brand-ebony text-canvas-surface text-sm font-semibold hover:bg-brand-ebony/90 transition"
                >
                  <LogIn className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
                  Connexion
                </Link>
              </>
            )}

            <button
              type="button"
              onClick={() => setMobileOpen((v) => !v)}
              className="md:hidden p-2 rounded-button border border-neutral-sand text-brand-ebony"
              aria-label="Menu"
            >
              {mobileOpen ? (
                <X className="w-5 h-5" strokeWidth={1.5} />
              ) : (
                <Menu className="w-5 h-5" strokeWidth={1.5} />
              )}
            </button>
          </div>
        </div>

        {mobileOpen && (
          <div className="md:hidden bg-canvas-surface border-t border-neutral-sand px-4 py-4 space-y-2">
            {session && (
              <p className="text-xs text-neutral-taupe pb-2 border-b border-neutral-sand">
                Connecté : <strong className="text-brand-ebony">{session.user.full_name}</strong> ({session.user.phone})
              </p>
            )}
            <Link
              to="/"
              onClick={() => setMobileOpen(false)}
              className="block py-2 text-sm font-medium text-brand-ebony"
            >
              Catalogue des tissus
            </Link>
            <Link
              to="/commandes"
              onClick={() => setMobileOpen(false)}
              className="flex items-center gap-2 py-2 text-sm font-medium text-brand-ebony"
            >
              <PackageCheck className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
              Mes commandes & suivi
            </Link>
            {session ? (
              <button
                type="button"
                onClick={() => {
                  setMobileOpen(false);
                  handleLogout();
                }}
                className="block w-full text-left py-2 text-xs text-status-danger border-t border-neutral-sand pt-3"
              >
                Déconnexion
              </button>
            ) : (
              <Link
                to="/connexion"
                onClick={() => setMobileOpen(false)}
                className="flex items-center gap-2 py-2 text-sm font-semibold text-brand-terracotta border-t border-neutral-sand pt-3"
              >
                <LogIn className="w-4 h-4" strokeWidth={1.5} />
                Connexion client
              </Link>
            )}
          </div>
        )}
      </header>

      <main className="flex-1">{children}</main>

      <footer className="bg-canvas-surface border-t border-neutral-sand mt-16 py-8">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 flex flex-col sm:flex-row items-center justify-between gap-4 text-xs text-neutral-taupe">
          <div className="flex items-center gap-2.5">
            <img src="/logo-mark.png" alt="Sama Sagnsé" className="w-7 h-7 object-contain" />
            <span>© {new Date().getFullYear()} SAMA SAGNSÉ — Sénégal.</span>
          </div>
          <span>Retrait Dakar Plateau • Livraison OpenStreetMap • Wave, Max It & Carte</span>
        </div>
      </footer>

      {/* Barre de navigation inférieure fixe sur mobile */}
      <nav className="md:hidden fixed bottom-0 inset-x-0 z-40 bg-canvas-surface border-t border-neutral-sand grid grid-cols-4 h-16">
        <NavLink
          to="/"
          end
          className={({ isActive }) =>
            `flex flex-col items-center justify-center gap-0.5 text-[11px] font-semibold ${
              isActive ? "text-brand-ebony" : "text-neutral-taupe"
            }`
          }
        >
          {({ isActive }) => (
            <>
              <Menu
                className={`w-5 h-5 ${isActive ? "text-brand-gold" : ""}`}
                strokeWidth={1.5}
              />
              Catalogue
            </>
          )}
        </NavLink>
        <NavLink
          to="/panier"
          className={({ isActive }) =>
            `relative flex flex-col items-center justify-center gap-0.5 text-[11px] font-semibold ${
              isActive ? "text-brand-ebony" : "text-neutral-taupe"
            }`
          }
        >
          {({ isActive }) => (
            <>
              <span className="relative">
                <ShoppingBag
                  className={`w-5 h-5 ${isActive ? "text-brand-gold" : ""}`}
                  strokeWidth={1.5}
                />
                {totalItemsCount > 0 && (
                  <span className="absolute -top-1.5 -right-2.5 min-w-[16px] h-4 px-1 text-[10px] rounded-full bg-brand-terracotta text-white flex items-center justify-center">
                    {totalItemsCount}
                  </span>
                )}
              </span>
              Panier
            </>
          )}
        </NavLink>
        <NavLink
          to="/commandes"
          className={({ isActive }) =>
            `flex flex-col items-center justify-center gap-0.5 text-[11px] font-semibold ${
              isActive ? "text-brand-ebony" : "text-neutral-taupe"
            }`
          }
        >
          {({ isActive }) => (
            <>
              <PackageCheck
                className={`w-5 h-5 ${isActive ? "text-brand-gold" : ""}`}
                strokeWidth={1.5}
              />
              Commandes
            </>
          )}
        </NavLink>
        {session ? (
          <button
            type="button"
            onClick={handleLogout}
            className="flex flex-col items-center justify-center gap-0.5 text-[11px] font-semibold text-neutral-taupe"
          >
            <LogOut className="w-5 h-5" strokeWidth={1.5} />
            Quitter
          </button>
        ) : (
          <NavLink
            to="/connexion"
            className="flex flex-col items-center justify-center gap-0.5 text-[11px] font-semibold text-brand-ebony"
          >
            <LogIn className="w-5 h-5 text-brand-gold" strokeWidth={1.5} />
            Connexion
          </NavLink>
        )}
      </nav>
    </div>
  );
}
