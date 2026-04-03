#!/bin/bash
set -euo pipefail

NAMESPACE="manyfold"
LABEL_SELECTOR="app=manyfold-postgres"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
DEFAULT_OUTPUT="manyfold-${TIMESTAMP}.dump.gz"
OUTPUT_PATH="${1:-$DEFAULT_OUTPUT}"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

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

echo "Recherche du pod PostgreSQL dans le namespace $NAMESPACE..."
POD_NAME=""
mapfile -t POD_CANDIDATES < <(kubectl get pods -n "$NAMESPACE" -l "$LABEL_SELECTOR" -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}')

for candidate in "${POD_CANDIDATES[@]}"; do
    [[ -z "$candidate" ]] && continue

    POD_PHASE="$(kubectl get pod "$candidate" -n "$NAMESPACE" -o jsonpath='{.status.phase}')"
    POD_READY="$(kubectl get pod "$candidate" -n "$NAMESPACE" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')"
    POD_DELETION_TIMESTAMP="$(kubectl get pod "$candidate" -n "$NAMESPACE" -o jsonpath='{.metadata.deletionTimestamp}')"

    if [[ "$POD_PHASE" == "Running" && "$POD_READY" == "True" && -z "$POD_DELETION_TIMESTAMP" ]]; then
        POD_NAME="$candidate"
        break
    fi
done

if [[ -z "$POD_NAME" ]]; then
    echo "Erreur: aucun pod PostgreSQL actif trouvé avec le label $LABEL_SELECTOR dans le namespace $NAMESPACE."
    exit 1
fi

echo "Pod PostgreSQL actif sélectionné: $POD_NAME"

echo "Création du dump PostgreSQL vers $OUTPUT_PATH..."
kubectl exec -n "$NAMESPACE" "$POD_NAME" -- sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" exec pg_dump --format=custom --no-owner --no-privileges -U "$POSTGRES_USER" -d "$POSTGRES_DB"' | gzip -c > "$OUTPUT_PATH"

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