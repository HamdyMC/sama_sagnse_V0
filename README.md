# SAMA SAGNSÉ — Boutique de tissus (MVP E-Commerce Sénégal)

Plateforme e-commerce omnicanale **Sama Sagnsé** (Site Web Responsive, Back-Office Administration JWT/RBAC, Application Mobile Flutter Android & iOS, API REST FastAPI, PostgreSQL 16 & intégration PayDunya), conçue pour un déploiement sur **VPS Ubuntu Contabo (Nginx + Docker)**.

---

## 1. Identité & Charte Graphique Appliquée
- **Logo** : Option 08 — *« L'Entrelacs S »* (`web/public/logo-entrelacs-s.svg` & `EntrelacsLogo` Flutter).
- **Palette stricte** :
  - Primaire : Noir Ébène `#1C1A19`
  - Secondaire : Or Satiné `#C69C4E`
  - Tertiaire : Terracotta Velours `#9E4B3B`
  - Fond principal : Lin Pur `#FAF9F6` • Surface : Blanc Pur `#FFFFFF`
  - Texte secondaire : Gris Taupe `#6E6862` • Bordures : Sable `#E5E0D8`
  - Statuts : Succès/Payé/Livré `#2E6F4E`, En cours/Préparation `#D9822B`, Annulé/Rupture `#A62C2B`
- **Typographies** : `Playfair Display` (Titres & Logo) + `Plus Jakarta Sans` (Interface & Prix en FCFA).
- **Design UI** : Cartes produits à coins arrondis `10px`, visuels portés `4:5`, zoom texture `1:1`, icônes minimalistes `1.5px`.

---

## 2. Architecture du Monorepo
- `backend/` : API FastAPI (Python 3.11+), SQLAlchemy 2.0 Async, PostgreSQL 16, Auth Admin JWT/RBAC, Catalogue/Stock, Livraison par zone, Service PayDunya Sandbox/Live & Webhook IPN SHA-512.
- `web/` : Application React 18 + TypeScript + Vite + Tailwind CSS regroupant le **Storefront Client** (`/`, `/catalogue`, `/tissus/:slug`, `/panier`, `/suivi`) et le **Back-Office Admin** (`/admin/login`, `/admin`).
- `mobile/` : Application Flutter Material 3 (Android & iOS) avec Bottom Navigation à 4 onglets (*Accueil, Catalogue, Panier, Commandes*).
- `deploy/` & `docker-compose.yml` : Reverse-proxy Nginx (HTTP + template HTTPS Certbot) et scripts d'exploitation VPS Contabo.

---

## 3. Lancement

### A. Déploiement Complet (VPS Ubuntu Contabo / Docker)
```bash
cp .env.example .env
# Éditer .env (mots de passe PostgreSQL, JWT_SECRET_KEY, clés PayDunya)
sudo bash deploy/scripts/deploy-contabo.sh
```
- Boutique Web : `http://<IP_OU_DOMAINE>/`
- Back-Office Admin : `http://<IP_OU_DOMAINE>/admin`
- Documentation Swagger API : `http://<IP_OU_DOMAINE>/docs`

### B. Développement Local Web (Storefront + Admin)
```bash
cd web
npm install
npm run dev
```
Ouvrir `http://localhost:5173` (identifiants démo Back-Office : `admin@samasagnse.sn` / `ChangeMe_AdminSamaSagnse!`).

### C. Développement Mobile Flutter (Android & iOS)
```bash
cd mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```
