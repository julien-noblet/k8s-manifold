#!/bin/bash
set -e

# Vérifier si kubeseal est installé
if ! command -v kubeseal &> /dev/null; then
    echo "Erreur: kubeseal n'est pas installé."
    exit 1
fi

# Se placer à la racine du projet si le script est lancé depuis le dossier scripts
if [[ $(basename "$PWD") == "scripts" ]]; then
    cd ..
fi

echo "Génération des mots de passe aléatoires..."
SECRET_KEY_BASE=$(openssl rand -hex 64)
DB_PASSWORD=$(openssl rand -hex 16)

echo "Création du SealedSecret..."
# On crée un Secret en mémoire (--dry-run) et on le passe directement à kubeseal
kubectl create secret generic manyfold-secrets \
    --namespace manyfold \
    --from-literal=SECRET_KEY_BASE="$SECRET_KEY_BASE" \
    --from-literal=DATABASE_PASSWORD="$DB_PASSWORD" \
    --from-literal=POSTGRES_PASSWORD="$DB_PASSWORD" \
    --dry-run=client -o yaml | \
kubeseal \
    --format=yaml \
    --controller-name=sealed-secrets-controller \
    --controller-namespace=kube-system > k8s/base/sealed-secrets.yaml

echo "✅ SealedSecret généré avec succès dans k8s/base/sealed-secrets.yaml"
echo "   SECRET_KEY_BASE et mots de passe base de données ont été initialisés."
