import { Link, useNavigate } from "react-router-dom";
import { ArrowLeft, LogOut, Smartphone } from "lucide-react";
import { useAuth } from "../../context/AuthContext";

/**
 * L'espace Livreur est strictement réservé à l'application mobile Sama Sagnsé
 * (Android & iOS) pour garantir le suivi GPS, la boussole moto et les appels directs.
 */
export function CourierDashboardPage() {
  const { session, logout } = useAuth();
  const navigate = useNavigate();

  return (
    <div className="min-h-screen bg-canvas-linen flex flex-col items-center justify-center px-4 py-12">
      <div className="max-w-md w-full bg-canvas-surface border border-neutral-sand rounded-card p-8 shadow-card text-center space-y-5">
        <img
          src="/logo-sama-sagnse.png"
          alt="SAMA SAGNSÉ"
          className="h-16 w-auto mx-auto object-contain"
        />

        <div className="w-14 h-14 mx-auto rounded-full bg-brand-gold/15 border border-brand-gold/40 flex items-center justify-center">
          <Smartphone className="w-7 h-7 text-brand-ebony" strokeWidth={1.5} />
        </div>

        <div className="space-y-2">
          <h1 className="font-serif text-2xl font-semibold text-brand-ebony">
            Espace Livreur sur l’application mobile
          </h1>
          <p className="text-sm text-neutral-taupe leading-relaxed">
            Pour assurer le suivi GPS en direct, l’itinéraire OSRM plein écran et
            l’appel direct des clients et tailleurs, l’interface Livreur est
            exclusivement accessible depuis l’application mobile{" "}
            <strong className="text-brand-ebony">Sama Sagnsé</strong> (Android &amp;
            iOS).
          </p>
        </div>

        <div className="pt-2 flex flex-col gap-2.5">
          <Link
            to="/"
            className="inline-flex items-center justify-center gap-2 px-5 py-3 rounded-button bg-brand-ebony text-white text-sm font-semibold hover:bg-brand-ebony/90"
          >
            <ArrowLeft className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
            Retour au catalogue
          </Link>

          {session?.user.role === "COURIER" && (
            <button
              type="button"
              onClick={() => {
                logout();
                navigate("/");
              }}
              className="inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-button border border-neutral-sand text-xs font-semibold text-status-danger"
            >
              <LogOut className="w-3.5 h-3.5" strokeWidth={1.5} />
              Se déconnecter du navigateur
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
