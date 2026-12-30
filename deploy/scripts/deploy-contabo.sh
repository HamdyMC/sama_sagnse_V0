#!/usr/bin/env bash
# ==============================================================================
# SAMA SAGNSÉ — Script de Déploiement Automatisé sur VPS Ubuntu 22.04/24.04 Contabo
# Usage : sudo bash deploy/scripts/deploy-contabo.sh
# ==============================================================================
set -euo pipefail

echo "=== [1/5] Vérification de Docker & Docker Compose ==="
if ! command -v docker >/dev/null 2>&1; then
  apt-get update
  apt-get install -y ca-certificates curl gnupg ufw
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg
  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
    $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | tee /etc/apt/sources.list.d/docker.list >/dev/null
  apt-get update
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi

echo "=== [2/5] Configuration du pare-feu UFW (SSH 22, HTTP 80, HTTPS 443) ==="
if command -v ufw >/dev/null 2>&1; then
  ufw allow OpenSSH
  ufw allow 80/tcp
  ufw allow 443/tcp
  ufw --force enable
fi

echo "=== [3/5] Vérification du fichier .env ==="
if [ ! -f .env ]; then
  cp .env.example .env
  echo "ATTENTION : .env créé depuis .env.example. Pensez à renseigner vos clés PayDunya et secrets JWT !"
fi

echo "=== [4/5] Build & Démarrage des conteneurs Sama Sagnsé ==="
docker compose up -d --build --remove-orphans

echo "=== [5/5] Vérification de l'état des services ==="
sleep 5
docker compose ps
echo "Déploiement Sama Sagnsé terminé avec succès."
