import { useState, type FormEvent } from "react";
import { Link, Navigate, useNavigate } from "react-router-dom";
import {
  ArrowLeft,
  KeyRound,
  Lock,
  Phone,
  ShieldCheck,
  ShoppingBag,
  User as UserIcon,
} from "lucide-react";
import { useAuth } from "../../context/AuthContext";

/**
 * Portail d'authentification Web strictement séparé :
 * - `/connexion`   -> mode="CLIENT" (Clients uniquement)
 * - `/admin-ss-sn` -> mode="ADMIN"  (Administration Sama Sagnsé uniquement)
 * L'espace Livreur est exclusivement disponible sur l'application mobile.
 */
export function RolePortalPage({ mode }: { mode: "CLIENT" | "ADMIN" }) {
  const { session, login, register } = useAuth();
  const navigate = useNavigate();

  const [authMode, setAuthMode] = useState<"login" | "register">("login");
  const [firstName, setFirstName] = useState("");
  const [lastName, setLastName] = useState("");
  const [phone, setPhone] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [specialAdminId, setSpecialAdminId] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (session) {
    if (session.user.role === "ADMIN") {
      return <Navigate to="/admin" replace />;
    }
    if (session.user.role === "COURIER") {
      return <Navigate to="/livreur" replace />;
    }
    if (mode === "CLIENT") {
      return <Navigate to="/" replace />;
    }
  }

  const fillDemo = () => {
    setError(null);
    setAuthMode("login");
    if (mode === "CLIENT") {
      setPhone("774501234");
      setPassword("client1234");
    } else {
      setSpecialAdminId("SAMA-ADMIN-2026");
      setPhone("770000000");
      setPassword("admin1234");
    }
  };

  const handleSubmit = async (e: FormEvent) => {
    e.preventDefault();
    setError(null);
    setSubmitting(true);

    try {
      if (mode === "CLIENT" && authMode === "register") {
        await register({
          first_name: firstName.trim(),
          last_name: lastName.trim(),
          phone: phone.trim(),
          password,
          email: email.trim() || undefined,
          role: "CLIENT",
        });
        navigate("/");
      } else {
        await login({
          phone: phone.trim(),
          password,
          role: mode,
          special_admin_id:
            mode === "ADMIN" ? specialAdminId.trim() : undefined,
        });
        navigate(mode === "ADMIN" ? "/admin" : "/");
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : "Connexion impossible.");
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="min-h-screen bg-canvas-linen flex flex-col">
      <header className="sticky top-0 z-40 bg-canvas-surface/95 backdrop-blur border-b border-neutral-sand">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <Link to="/" className="flex items-center gap-3 text-left">
            <img
              src="/logo-mark.png"
              alt="Sama Sagnsé"
              className="w-10 h-10 object-contain"
            />
            <span className="font-serif text-lg font-semibold leading-none text-brand-ebony">
              SAMA SAGNSÉ
            </span>
          </Link>

          <Link
            to="/"
            className="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-button border border-neutral-sand text-xs font-semibold text-brand-ebony hover:border-brand-ebony"
          >
            <ArrowLeft className="w-3.5 h-3.5" strokeWidth={1.5} />
            Retour au catalogue
          </Link>
        </div>
      </header>

      <main className="flex-1 flex flex-col justify-center px-4 py-10">
        <div className="max-w-md w-full mx-auto">
          <div className="flex flex-col items-center text-center mb-7">
            <img
              src="/logo-sama-sagnse.png"
              alt="SAMA SAGNSÉ"
              className="h-20 w-auto object-contain mb-3"
            />
          </div>

          <div className="bg-canvas-surface border border-neutral-sand rounded-card p-7 shadow-card">
            <div className="mb-5">
              <span
                className={`inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-badge text-[10px] font-semibold uppercase tracking-[0.18em] border ${
                  mode === "ADMIN"
                    ? "bg-brand-ebony text-brand-gold border-brand-gold/40"
                    : "bg-brand-gold/15 text-brand-ebony border-brand-gold/30"
                }`}
              >
                {mode === "ADMIN" ? (
                  <>
                    <ShieldCheck className="w-3 h-3" strokeWidth={1.75} />
                    Administration
                  </>
                ) : (
                  <>
                    <ShoppingBag className="w-3 h-3" strokeWidth={1.75} />
                    Espace Client
                  </>
                )}
              </span>
              <h1 className="font-serif text-2xl font-semibold mt-2 text-brand-ebony">
                {mode === "ADMIN"
                  ? "Connexion Administration"
                  : "Connexion client"}
              </h1>
              <p className="text-xs text-neutral-taupe mt-1">
                {mode === "ADMIN"
                  ? "Accès réservé à l'équipe Sama Sagnsé (/admin-ss-sn)."
                  : "Connectez-vous avec votre numéro de téléphone pour retrouver vos commandes."}
              </p>
            </div>

            {mode === "CLIENT" && (
              <div className="grid grid-cols-2 gap-1 p-1 rounded-button bg-canvas-linen border border-neutral-sand mb-5">
                <button
                  type="button"
                  onClick={() => {
                    setAuthMode("login");
                    setError(null);
                  }}
                  className={`py-2 text-xs font-semibold rounded-button transition ${
                    authMode === "login"
                      ? "bg-brand-ebony text-white"
                      : "text-neutral-taupe hover:text-brand-ebony"
                  }`}
                >
                  Se connecter
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setAuthMode("register");
                    setError(null);
                  }}
                  className={`py-2 text-xs font-semibold rounded-button transition ${
                    authMode === "register"
                      ? "bg-brand-ebony text-white"
                      : "text-neutral-taupe hover:text-brand-ebony"
                  }`}
                >
                  Créer un compte
                </button>
              </div>
            )}

            <form onSubmit={handleSubmit} className="space-y-4">
              {mode === "ADMIN" && (
                <div>
                  <label className="block text-xs font-semibold mb-1.5">
                    Identifiant spécial Sama Sagnsé *
                  </label>
                  <div className="relative">
                    <KeyRound
                      className="w-4 h-4 text-brand-gold absolute left-3 top-1/2 -translate-y-1/2"
                      strokeWidth={1.5}
                    />
                    <input
                      type="text"
                      required
                      value={specialAdminId}
                      onChange={(e) => setSpecialAdminId(e.target.value)}
                      placeholder="Ex: SAMA-ADMIN-2026"
                      className="w-full pl-9 pr-3 py-2.5 text-sm rounded-button border border-neutral-sand uppercase focus:outline-none focus:border-brand-ebony"
                    />
                  </div>
                </div>
              )}

              {mode === "CLIENT" && authMode === "register" && (
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="block text-xs font-semibold mb-1.5">
                      Prénom *
                    </label>
                    <div className="relative">
                      <UserIcon
                        className="w-4 h-4 text-neutral-taupe absolute left-3 top-1/2 -translate-y-1/2"
                        strokeWidth={1.5}
                      />
                      <input
                        type="text"
                        required
                        value={firstName}
                        onChange={(e) => setFirstName(e.target.value)}
                        placeholder="Fatou"
                        className="w-full pl-9 pr-3 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                      />
                    </div>
                  </div>
                  <div>
                    <label className="block text-xs font-semibold mb-1.5">
                      Nom *
                    </label>
                    <input
                      type="text"
                      required
                      value={lastName}
                      onChange={(e) => setLastName(e.target.value)}
                      placeholder="Diop"
                      className="w-full px-3 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                    />
                  </div>
                </div>
              )}

              <div>
                <label className="block text-xs font-semibold mb-1.5">
                  Numéro de téléphone (identifiant) *
                </label>
                <div className="relative">
                  <Phone
                    className="w-4 h-4 text-neutral-taupe absolute left-3 top-1/2 -translate-y-1/2"
                    strokeWidth={1.5}
                  />
                  <input
                    type="tel"
                    required
                    value={phone}
                    onChange={(e) => setPhone(e.target.value)}
                    placeholder="Ex: 77 123 45 67"
                    className="w-full pl-9 pr-3 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                  />
                </div>
              </div>

              {mode === "CLIENT" && authMode === "register" && (
                <div>
                  <label className="block text-xs font-semibold mb-1.5">
                    Email{" "}
                    <span className="text-neutral-taupe font-normal">
                      (optionnel)
                    </span>
                  </label>
                  <input
                    type="email"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder="Facultatif"
                    className="w-full px-3 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                  />
                </div>
              )}

              <div>
                <label className="block text-xs font-semibold mb-1.5">
                  Mot de passe *
                </label>
                <div className="relative">
                  <Lock
                    className="w-4 h-4 text-neutral-taupe absolute left-3 top-1/2 -translate-y-1/2"
                    strokeWidth={1.5}
                  />
                  <input
                    type="password"
                    required
                    minLength={4}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder="••••••"
                    className="w-full pl-9 pr-3 py-2.5 text-sm rounded-button border border-neutral-sand focus:outline-none focus:border-brand-ebony"
                  />
                </div>
              </div>

              {error && (
                <div className="p-3 rounded-button bg-status-danger/10 border border-status-danger/30 text-status-danger text-xs font-medium">
                  {error}
                </div>
              )}

              <button
                type="submit"
                disabled={submitting}
                className="w-full py-3.5 rounded-button bg-brand-ebony text-white text-sm font-semibold hover:bg-brand-ebony/90 disabled:opacity-50 transition"
              >
                {submitting
                  ? "Connexion en cours..."
                  : mode === "CLIENT" && authMode === "register"
                  ? "Créer mon compte et continuer"
                  : mode === "ADMIN"
                  ? "Accéder au Back-Office"
                  : "Se connecter"}
              </button>
            </form>

            <div className="mt-5 pt-4 border-t border-neutral-sand flex items-center justify-between gap-2 text-xs text-neutral-taupe">
              <div className="leading-snug">
                {mode === "ADMIN" ? (
                  <>
                    ID :{" "}
                    <code className="font-semibold text-brand-ebony">
                      SAMA-ADMIN-2026
                    </code>
                    <br />
                    Tél :{" "}
                    <code className="font-semibold text-brand-ebony">
                      770000000
                    </code>{" "}
                    • MDP :{" "}
                    <code className="font-semibold text-brand-ebony">
                      admin1234
                    </code>
                  </>
                ) : (
                  <>
                    Compte démo :{" "}
                    <code className="font-semibold text-brand-ebony">
                      774501234
                    </code>{" "}
                    /{" "}
                    <code className="font-semibold text-brand-ebony">
                      client1234
                    </code>
                  </>
                )}
              </div>
              <button
                type="button"
                onClick={fillDemo}
                className="shrink-0 px-2.5 py-1.5 rounded-button border border-brand-gold bg-brand-gold/15 text-brand-ebony font-semibold hover:bg-brand-gold/25"
              >
                Pré-remplir
              </button>
            </div>
          </div>
        </div>
      </main>
    </div>
  );
}
