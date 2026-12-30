import { useMemo, useState } from "react";
import {
  CheckCircle2,
  CreditCard,
  ExternalLink,
  QrCode,
  Smartphone,
  X,
} from "lucide-react";
import { formatFcfa, type SimulatedPaymentMethod } from "../../types";

interface SimulatedPaymentBoxProps {
  amountFcfa: number;
  method: SimulatedPaymentMethod;
  onChangeMethod: (method: SimulatedPaymentMethod) => void;
  onConfirmPayment: () => Promise<void>;
  submitting: boolean;
  disabled?: boolean;
}

/**
 * Génère une matrice visuelle QR Code déterministe SVG (simulation de scan Wave / Max It).
 */
function SimulatedQrSvg({ seed, accentColor }: { seed: string; accentColor: string }) {
  const cells = useMemo(() => {
    const size = 21;
    let hash = 0;
    for (let i = 0; i < seed.length; i++) {
      hash = (hash * 31 + seed.charCodeAt(i)) | 0;
    }

    const isFinder = (r: number, c: number) => {
      const inBox = (br: number, bc: number) =>
        r >= br && r < br + 7 && c >= bc && c < bc + 7;
      return inBox(0, 0) || inBox(0, size - 7) || inBox(size - 7, 0);
    };

    const rects: Array<{ r: number; c: number }> = [];
    for (let r = 0; r < size; r++) {
      for (let c = 0; c < size; c++) {
        if (isFinder(r, c)) {
          const lr = r >= size - 7 ? r - (size - 7) : r;
          const lc = c >= size - 7 ? c - (size - 7) : c;
          const border = lr === 0 || lr === 6 || lc === 0 || lc === 6;
          const center = lr >= 2 && lr <= 4 && lc >= 2 && lc <= 4;
          if (border || center) rects.push({ r, c });
        } else {
          const v = Math.abs(Math.sin(hash + r * 17.3 + c * 31.7));
          if (v > 0.48) rects.push({ r, c });
        }
      }
    }
    return { size, rects };
  }, [seed]);

  return (
    <svg
      viewBox={`0 0 ${cells.size} ${cells.size}`}
      className="w-36 h-36 bg-white p-2 rounded-card border border-neutral-sand mx-auto"
      role="img"
      aria-label="QR Code de paiement simulé"
    >
      {cells.rects.map((cell) => (
        <rect
          key={`${cell.r}-${cell.c}`}
          x={cell.c}
          y={cell.r}
          width={0.92}
          height={0.92}
          rx={0.14}
          fill={accentColor}
        />
      ))}
    </svg>
  );
}

export function SimulatedPaymentBox({
  amountFcfa,
  method,
  onChangeMethod,
  onConfirmPayment,
  submitting,
  disabled = false,
}: SimulatedPaymentBoxProps) {
  const [appModalOpen, setAppModalOpen] = useState<"WAVE" | "MAXIT" | null>(null);
  const [cardNumber, setCardNumber] = useState("4532 •••• •••• 8910");
  const [cardName, setCardName] = useState("");
  const [cardExp, setCardExp] = useState("09/28");
  const [cardCvv, setCardCvv] = useState("412");

  const isMobileMoney = method === "WAVE" || method === "MAXIT";

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <span className="text-[11px] font-semibold uppercase tracking-wider px-2.5 py-0.5 rounded-badge bg-brand-gold/15 text-brand-ebony border border-brand-gold/30">
          Simulation de paiement (Sans PayDunya)
        </span>
      </div>

      {/* Choix principal : Mobile Money OU Case "Payer par carte" */}
      <div className="space-y-2.5">
        <p className="text-xs font-semibold text-neutral-taupe uppercase tracking-wider">
          Mobile Money (Scan QR ou Application)
        </p>
        <div className="grid grid-cols-2 gap-2.5">
          <button
            type="button"
            onClick={() => onChangeMethod("WAVE")}
            className={`p-3 rounded-card border text-left transition ${
              method === "WAVE"
                ? "border-[#1DC4FF] bg-[#1DC4FF]/10 ring-1 ring-[#1DC4FF]/40"
                : "border-neutral-sand bg-canvas-surface hover:border-brand-ebony"
            }`}
          >
            <div className="flex items-center gap-2">
              <Smartphone className="w-4 h-4 text-[#0088C2]" strokeWidth={1.5} />
              <span className="text-sm font-bold text-brand-ebony">Wave</span>
            </div>
            <p className="text-[11px] text-neutral-taupe mt-1">
              Scan QR / Ouvrir Wave
            </p>
          </button>

          <button
            type="button"
            onClick={() => onChangeMethod("MAXIT")}
            className={`p-3 rounded-card border text-left transition ${
              method === "MAXIT"
                ? "border-[#FF6600] bg-[#FF6600]/10 ring-1 ring-[#FF6600]/40"
                : "border-neutral-sand bg-canvas-surface hover:border-brand-ebony"
            }`}
          >
            <div className="flex items-center gap-2">
              <Smartphone className="w-4 h-4 text-[#D95300]" strokeWidth={1.5} />
              <span className="text-sm font-bold text-brand-ebony">Max It</span>
            </div>
            <p className="text-[11px] text-neutral-taupe mt-1">
              Orange Money / QR
            </p>
          </button>
        </div>

        {/* Option cochable : Payer par carte */}
        <label
          className={`flex items-center gap-3 p-3.5 rounded-card border cursor-pointer transition ${
            method === "CARD"
              ? "border-brand-ebony bg-brand-gold/10"
              : "border-neutral-sand bg-canvas-surface hover:border-brand-gold"
          }`}
        >
          <input
            type="checkbox"
            checked={method === "CARD"}
            onChange={(e) => onChangeMethod(e.target.checked ? "CARD" : "WAVE")}
            className="w-4 h-4 accent-brand-ebony rounded"
          />
          <CreditCard className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
          <div>
            <p className="text-sm font-semibold text-brand-ebony">
              Payer par carte bancaire
            </p>
            <p className="text-[11px] text-neutral-taupe">
              Visa / Mastercard (saisie simulée sécurisée)
            </p>
          </div>
        </label>
      </div>

      {/* Détail interactif Wave / Max It : QR Code à scanner + Bouton ouvrir l'application */}
      {isMobileMoney && (
        <div className="p-4 rounded-card bg-canvas-linen border border-neutral-sand text-center space-y-3">
          <div className="inline-flex items-center gap-1.5 text-xs font-semibold text-brand-ebony">
            <QrCode className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
            Scannez ce code avec {method === "WAVE" ? "Wave" : "Max It"}
          </div>

          <SimulatedQrSvg
            seed={`SAMA-SAGNSE-${method}-${amountFcfa}`}
            accentColor={method === "WAVE" ? "#0B4F6C" : "#1C1A19"}
          />

          <p className="text-xs text-neutral-taupe">
            Montant :{" "}
            <strong className="text-brand-ebony">{formatFcfa(amountFcfa)}</strong>
          </p>

          <button
            type="button"
            disabled={disabled || submitting}
            onClick={() => setAppModalOpen(method)}
            className={`w-full inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-button text-xs font-semibold transition ${
              method === "WAVE"
                ? "bg-[#1DC4FF] text-[#0A2540] hover:opacity-95"
                : "bg-[#FF6600] text-white hover:opacity-95"
            } disabled:opacity-50`}
          >
            <ExternalLink className="w-3.5 h-3.5" strokeWidth={1.75} />
            Ouvrir l’application {method === "WAVE" ? "Wave" : "Max It"}
          </button>

          <button
            type="button"
            disabled={disabled || submitting}
            onClick={() => onConfirmPayment()}
            className="w-full inline-flex items-center justify-center gap-2 px-5 py-3.5 rounded-button bg-brand-ebony text-white text-sm font-semibold hover:bg-brand-ebony/90 disabled:opacity-50"
          >
            <CheckCircle2 className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
            {submitting
              ? "Validation en cours..."
              : `J'ai scanné et payé (${formatFcfa(amountFcfa)})`}
          </button>
        </div>
      )}

      {/* Détail Carte Bancaire */}
      {method === "CARD" && (
        <div className="p-4 rounded-card bg-canvas-linen border border-neutral-sand space-y-3">
          <div>
            <label className="block text-[11px] font-semibold mb-1">
              Numéro de carte (simulation)
            </label>
            <input
              type="text"
              value={cardNumber}
              onChange={(e) => setCardNumber(e.target.value)}
              className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand bg-canvas-surface font-mono"
            />
          </div>
          <div>
            <label className="block text-[11px] font-semibold mb-1">
              Nom du titulaire
            </label>
            <input
              type="text"
              value={cardName}
              onChange={(e) => setCardName(e.target.value)}
              placeholder="Ex: Aïssatou Ndiaye"
              className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand bg-canvas-surface"
            />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-[11px] font-semibold mb-1">
                Expiration
              </label>
              <input
                type="text"
                value={cardExp}
                onChange={(e) => setCardExp(e.target.value)}
                className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand bg-canvas-surface font-mono"
              />
            </div>
            <div>
              <label className="block text-[11px] font-semibold mb-1">CVV</label>
              <input
                type="text"
                value={cardCvv}
                onChange={(e) => setCardCvv(e.target.value)}
                maxLength={4}
                className="w-full px-3 py-2 text-sm rounded-button border border-neutral-sand bg-canvas-surface font-mono"
              />
            </div>
          </div>

          <button
            type="button"
            disabled={disabled || submitting}
            onClick={() => onConfirmPayment()}
            className="w-full inline-flex items-center justify-center gap-2 px-5 py-3.5 rounded-button bg-brand-ebony text-white text-sm font-semibold hover:bg-brand-ebony/90 disabled:opacity-50"
          >
            <CreditCard className="w-4 h-4 text-brand-gold" strokeWidth={1.5} />
            {submitting
              ? "Validation..."
              : `Valider le paiement carte (${formatFcfa(amountFcfa)})`}
          </button>
        </div>
      )}

      {/* Modale simulant l'ouverture de l'application mobile Wave / Max It */}
      {appModalOpen && (
        <div
          className="fixed inset-0 z-50 bg-brand-ebony/75 flex items-center justify-center p-4"
          onClick={() => setAppModalOpen(null)}
        >
          <div
            className="bg-canvas-surface rounded-card max-w-sm w-full overflow-hidden shadow-modal border border-neutral-sand"
            onClick={(e) => e.stopPropagation()}
          >
            <div
              className={`px-5 py-4 flex items-center justify-between ${
                appModalOpen === "WAVE"
                  ? "bg-[#1DC4FF] text-[#0A2540]"
                  : "bg-[#FF6600] text-white"
              }`}
            >
              <span className="font-bold text-base">
                {appModalOpen === "WAVE" ? "Wave Sénégal" : "Max It — Orange Money"}
              </span>
              <button
                type="button"
                onClick={() => setAppModalOpen(null)}
                aria-label="Fermer"
              >
                <X className="w-5 h-5" strokeWidth={1.75} />
              </button>
            </div>
            <div className="p-6 text-center space-y-4">
              <p className="text-xs uppercase tracking-wider text-neutral-taupe">
                Demande de paiement (Simulation)
              </p>
              <p className="font-serif text-xl font-semibold text-brand-ebony">
                Sama Sagnsé
              </p>
              <p className="ss-price-fcfa text-3xl text-brand-ebony">
                {formatFcfa(amountFcfa)}
              </p>
              <button
                type="button"
                disabled={submitting}
                onClick={async () => {
                  await onConfirmPayment();
                  setAppModalOpen(null);
                }}
                className="w-full py-3.5 rounded-button bg-status-success text-white text-sm font-semibold hover:opacity-95 disabled:opacity-50"
              >
                {submitting
                  ? "Confirmation..."
                  : `Confirmer le paiement ${
                      appModalOpen === "WAVE" ? "Wave" : "Max It"
                    }`}
              </button>
              <button
                type="button"
                onClick={() => setAppModalOpen(null)}
                className="w-full py-2 text-xs text-neutral-taupe hover:text-brand-ebony"
              >
                Annuler
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
