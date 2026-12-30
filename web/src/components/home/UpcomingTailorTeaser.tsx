import { Scissors, Sparkles, Truck } from "lucide-react";

/**
 * Teaser statique "Fonctionnalités à venir" (Section 2.A.6 & Section 3 Hors Périmètre)
 * Strictement informatif — aucune logique ni route de gestion de tailleurs.
 */
export function UpcomingTailorTeaser() {
  return (
    <section
      aria-labelledby="upcoming-tailor-heading"
      className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 my-16"
    >
      <div className="relative overflow-hidden rounded-card bg-brand-ebony text-canvas-linen p-8 sm:p-12 border border-brand-gold/30">
        <div className="max-w-3xl">
          <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-badge bg-brand-terracotta text-white text-xs font-semibold uppercase tracking-widest mb-4">
            <Sparkles className="w-3.5 h-3.5" strokeWidth={1.5} />
            Fonctionnalités à venir — Phase 2
          </span>

          <h2
            id="upcoming-tailor-heading"
            className="font-serif text-2xl sm:text-3xl font-semibold text-white leading-snug"
          >
            Bientôt sur Sama Sagnsé : du choix du tissu jusqu’à votre tenue
            confectionnée, sans vous déplacer.
          </h2>

          <p className="text-sm sm:text-base text-neutral-sand/85 mt-3 leading-relaxed">
            Dans nos prochaines évolutions, vous pourrez confier directement
            l’étoffe commandée à un atelier de couture et suivre chaque étape
            depuis votre téléphone.
          </p>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mt-8 pt-8 border-t border-white/10">
          <div className="flex items-start gap-3.5">
            <div className="p-2.5 rounded-button bg-brand-gold/15 text-brand-gold shrink-0">
              <Scissors className="w-5 h-5" strokeWidth={1.5} />
            </div>
            <div>
              <h3 className="font-serif text-base font-semibold text-white">
                1. Envoi direct chez le tailleur
              </h3>
              <p className="text-xs text-neutral-sand/75 mt-1 leading-relaxed">
                Expédition directe de votre coupon ou métrage vers votre
                tailleur dès validation de l’achat.
              </p>
            </div>
          </div>

          <div className="flex items-start gap-3.5">
            <div className="p-2.5 rounded-button bg-brand-gold/15 text-brand-gold shrink-0">
              <Sparkles className="w-5 h-5" strokeWidth={1.5} />
            </div>
            <div>
              <h3 className="font-serif text-base font-semibold text-white">
                2. Suivi de confection en ligne
              </h3>
              <p className="text-xs text-neutral-sand/75 mt-1 leading-relaxed">
                Visibilité claire sur l’avancement de la coupe, de la broderie
                et des finitions.
              </p>
            </div>
          </div>

          <div className="flex items-start gap-3.5">
            <div className="p-2.5 rounded-button bg-brand-gold/15 text-brand-gold shrink-0">
              <Truck className="w-5 h-5" strokeWidth={1.5} />
            </div>
            <div>
              <h3 className="font-serif text-base font-semibold text-white">
                3. Livraison à domicile
              </h3>
              <p className="text-xs text-neutral-sand/75 mt-1 leading-relaxed">
                Réception de votre tenue prête à porter directement chez vous,
                partout au Sénégal.
              </p>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
