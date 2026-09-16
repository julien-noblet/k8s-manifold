#!/bin/bash
set -euo pipefail

NAMESPACE="manyfold"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
DEFAULT_OUTPUT="manyfold-${TIMESTAMP}.dump.gz"
OUTPUT_PATH="${1:-$DEFAULT_OUTPUT}"

if [[ $(basename "$PWD") == "scripts" ]]; then
    cd ..
fi

if ! command -v kubectl &> /dev/null; then
    echo "Erreur: kubectl n'est pas installé."
    exit 1
fi

if ! command -v gzip &> /dev/null; then
    echo "Erreur: gzip n'est pas installé."
    exit 1
fi

if [[ "$OUTPUT_PATH" != /* ]]; then
    OUTPUT_PATH="$PWD/$OUTPUT_PATH"
fi

mkdir -p "$(dirname "$OUTPUT_PATH")"

echo "Création du dump PostgreSQL vers $OUTPUT_PATH..."
kubectl exec -n "$NAMESPACE" deploy/manyfold-postgres -c postgres -- sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" exec pg_dump --format=custom --no-owner --no-privileges -U "$POSTGRES_USER" -d "$POSTGRES_DB"' | gzip -c > "$OUTPUT_PATH"

if [[ ! -s "$OUTPUT_PATH" ]]; then
    echo "Erreur: le dump a échoué ou le fichier est vide."
    exit 1
fi

if ! gzip -t "$OUTPUT_PATH"; then
    echo "Erreur: le fichier gzip généré est invalide."
    exit 1
fi

echo "Dump terminé: $OUTPUT_PATH"
echo "Restauration exemple: ./scripts/restore-postgres.sh \"$OUTPUT_PATH\""