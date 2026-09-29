#!/usr/bin/env bash
set -e

# Vérifier les arguments
if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <chemin_vers_rclone.conf>"
    echo "Exemple: $0 ~/.config/rclone/rclone.conf"
    exit 1
fi

RCLONE_CONF_PATH=$1

if [ ! -f "$RCLONE_CONF_PATH" ]; then
    echo "Erreur: Le fichier $RCLONE_CONF_PATH n'existe pas."
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo "Chiffrement de la configuration Rclone..."
KUBESEAL_CMD="kubeseal"
if ! command -v kubeseal &>/dev/null; then
    if command -v nix &>/dev/null; then
        KUBESEAL_CMD="nix run nixpkgs#kubeseal --"
    else
        echo "Erreur: 'kubeseal' n'est pas installé." >&2
        exit 1
    fi
fi

kubectl create secret generic rclone-config \
    --namespace manyfold \
    --from-file=rclone.conf="$RCLONE_CONF_PATH" \
    --dry-run=client -o yaml | \
$KUBESEAL_CMD \
    --format=yaml \
    --controller-name=sealed-secrets \
    --controller-namespace=kube-system > "$PROJECT_ROOT/k8s/base/sealed-secret-rclone.yaml"

echo "✅ SealedSecret généré avec succès dans $PROJECT_ROOT/k8s/base/sealed-secret-rclone.yaml"
