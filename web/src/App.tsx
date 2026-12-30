import { type ReactNode } from "react";
import { BrowserRouter, Navigate, Route, Routes } from "react-router-dom";
import { StoreLayout } from "./components/layout/StoreLayout";
import { AuthProvider, useAuth } from "./context/AuthContext";
import { CartProvider } from "./context/CartContext";
import { AdminDashboardPage } from "./pages/admin/AdminDashboardPage";
import { CourierDashboardPage } from "./pages/courier/CourierDashboardPage";
import { RolePortalPage } from "./pages/portal/RolePortalPage";
import { CartCheckoutPage } from "./pages/storefront/CartCheckoutPage";
import { CatalogPage } from "./pages/storefront/CatalogPage";
import { ClientOrdersPage } from "./pages/storefront/ClientOrdersPage";
import { ProductDetailPage } from "./pages/storefront/ProductDetailPage";

function PublicStore({ children }: { children: ReactNode }) {
  return <StoreLayout>{children}</StoreLayout>;
}

function RequireClient({ children }: { children: ReactNode }) {
  const { session, checking } = useAuth();
  if (checking) return null;
  if (!session) return <Navigate to="/connexion?role=CLIENT" replace />;
  if (session.user.role !== "CLIENT") {
    return (
      <Navigate
        to={session.user.role === "ADMIN" ? "/admin" : "/livreur"}
        replace
      />
    );
  }
  return <StoreLayout>{children}</StoreLayout>;
}

export default function App() {
  return (
    <AuthProvider>
      <CartProvider>
        <BrowserRouter>
          <Routes>
            {/* Accueil & Catalogue accessibles AVANT connexion */}
            <Route
              path="/"
              element={
                <PublicStore>
                  <CatalogPage />
                </PublicStore>
              }
            />
            <Route
              path="/tissus/:slug"
              element={
                <PublicStore>
                  <ProductDetailPage />
                </PublicStore>
              }
            />

            {/* Portail Client strictement réservé aux achats Web */}
            <Route
              path="/connexion"
              element={<RolePortalPage mode="CLIENT" />}
            />
            {/* Accès Administration dédié */}
            <Route
              path="/admin-ss-sn"
              element={<RolePortalPage mode="ADMIN" />}
            />
            <Route
              path="/admin/login"
              element={<Navigate to="/admin-ss-sn" replace />}
            />

            {/* Alias rétro-compatibles */}
            <Route path="/boutique" element={<Navigate to="/" replace />} />
            <Route
              path="/boutique/tissus/:slug"
              element={
                <PublicStore>
                  <ProductDetailPage />
                </PublicStore>
              }
            />

            {/* Panier librement accessible avant connexion (identification à l'étape paiement) */}
            <Route
              path="/panier"
              element={
                <PublicStore>
                  <CartCheckoutPage />
                </PublicStore>
              }
            />
            <Route
              path="/boutique/panier"
              element={<Navigate to="/panier" replace />}
            />
            <Route
              path="/commandes"
              element={
                <RequireClient>
                  <ClientOrdersPage />
                </RequireClient>
              }
            />
            <Route
              path="/boutique/commandes"
              element={<Navigate to="/commandes" replace />}
            />

            {/* Espace Livreur connecté */}
            <Route path="/livreur" element={<CourierDashboardPage />} />

            {/* Espace Admin Sama Sagnsé connecté */}
            <Route path="/admin" element={<AdminDashboardPage />} />

            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </BrowserRouter>
      </CartProvider>
    </AuthProvider>
  );
}
