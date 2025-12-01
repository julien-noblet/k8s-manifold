#!/bin/bash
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

# Se placer à la racine du projet si le script est lancé depuis le dossier scripts
if [[ $(basename "$PWD") == "scripts" ]]; then
    cd ..
fi

echo "Chiffrement de la configuration Rclone..."
kubectl create secret generic rclone-config \
    --namespace manyfold \
    --from-file=rclone.conf="$RCLONE_CONF_PATH" \
    --dry-run=client -o yaml | \
kubeseal \
    --format=yaml \
    --controller-name=sealed-secrets-controller \
    --controller-namespace=kube-system > k8s/base/sealed-secret-rclone.yaml

echo "✅ SealedSecret généré avec succès dans k8s/base/sealed-secret-rclone.yaml"
