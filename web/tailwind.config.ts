import type { Config } from "tailwindcss";

/**
 * SAMA SAGNSÉ — "Boutique de tissus"
 * Configuration officielle Tailwind CSS conforme à la charte graphique stricte.
 * Design lumineux & épuré pensé pour respecter la fidélité chromatique des tissus.
 */
const config: Config = {
  content: ["./index.html", "./src/**/*.{js,ts,jsx,tsx}"],
  theme: {
    extend: {
      colors: {
        brand: {
          // Primaire : Marque / Boutons principaux / Navigation
          ebony: "var(--color-ebony, #1C1A19)",
          // Secondaire : Accent prestige / Badges / Icônes actives (L'Entrelacs S - ruban 1)
          gold: "var(--color-satin-gold, #C69C4E)",
          // Tertiaire : Chaleur / Promos / Étiquettes Nouveau (L'Entrelacs S - ruban 2)
          terracotta: "var(--color-terracotta, #9E4B3B)",
        },
        canvas: {
          // Fond principal : Lin Pur / Blanc Cassé
          linen: "var(--color-bg-linen, #FAF9F6)",
          // Surface : Cartes produits, modales, tiroir panier
          surface: "var(--color-surface, #FFFFFF)",
        },
        neutral: {
          // Texte secondaire
          taupe: "var(--color-text-taupe, #6E6862)",
          // Bordures & séparateurs fins
          sand: "var(--color-border-sand, #E5E0D8)",
        },
        status: {
          // Succès / Payé / Livré
          success: "var(--color-status-success, #2E6F4E)",
          // En cours / Préparation / En livraison
          warning: "var(--color-status-warning, #D9822B)",
          // Annulé / Rupture de stock
          danger: "var(--color-status-danger, #A62C2B)",
        },
      },
      fontFamily: {
        // Titres éditoriaux & Logo SAMA SAGNSÉ
        serif: ['"Playfair Display"', "Georgia", "Cambria", "serif"],
        // Interface, corps de texte & affichage des prix en FCFA
        sans: [
          '"Plus Jakarta Sans"',
          '"Inter"',
          "system-ui",
          "-apple-system",
          "sans-serif",
        ],
      },
      borderRadius: {
        // Cartes produits & modales : 10px stricts
        card: "10px",
        button: "8px",
        badge: "6px",
      },
      aspectRatio: {
        // Tissus portés (mise en valeur du tombé)
        "fabric-worn": "4 / 5",
        // Zoom texture & trame du tissu
        "fabric-texture": "1 / 1",
      },
      boxShadow: {
        // Ombres douces et neutres qui n'altèrent pas les teintes des tissus
        card: "0 2px 12px -2px rgba(28, 26, 25, 0.05)",
        "card-hover": "0 10px 24px -6px rgba(28, 26, 25, 0.09)",
        modal: "0 20px 40px -12px rgba(28, 26, 25, 0.16)",
      },
      strokeWidth: {
        // Icônes minimalistes Lucide / Phosphor (stroke 1.5px)
        icon: "1.5",
      },
    },
  },
  plugins: [],
};

export default config;
