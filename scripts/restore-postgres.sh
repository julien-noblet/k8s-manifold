#!/bin/bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <dump-file(.dump|.dump.gz)>"
    exit 1
fi

DUMP_PATH="$1"
NAMESPACE="${NAMESPACE:-manyfold}"
DEPLOYMENT_NAME="${DEPLOYMENT_NAME:-manyfold-postgres}"
TARGET_HOST="${PGHOST:-${POSTGRES_HOST:-localhost}}"
TARGET_PORT="${PGPORT:-${POSTGRES_PORT:-5432}}"
TARGET_USER="${PGUSER:-${POSTGRES_USER:-}}"
TARGET_DB="${PGDATABASE:-${POSTGRES_DB:-}}"
TARGET_PASSWORD="${PGPASSWORD:-${POSTGRES_PASSWORD:-}}"
TEMP_DUMP=""

if [[ "$DUMP_PATH" != /* ]]; then
    DUMP_PATH="$PWD/$DUMP_PATH"
fi

if [[ ! -f "$DUMP_PATH" ]]; then
    echo "Erreur: fichier introuvable: $DUMP_PATH"
    exit 1
fi

get_env_from_deployment() {
    local env_name="$1"

    if ! command -v kubectl &> /dev/null; then
        return 0
    fi

    kubectl exec -n "$NAMESPACE" "deploy/$DEPLOYMENT_NAME" -- sh -c "printf '%s' \"\${$env_name:-}\"" 2>/dev/null || true
}

if [[ -z "$TARGET_USER" ]]; then
    TARGET_USER="$(get_env_from_deployment POSTGRES_USER)"
fi

if [[ -z "$TARGET_DB" ]]; then
    TARGET_DB="$(get_env_from_deployment POSTGRES_DB)"
fi

if [[ -z "$TARGET_PASSWORD" ]]; then
    TARGET_PASSWORD="$(get_env_from_deployment POSTGRES_PASSWORD)"
fi

if [[ -z "$TARGET_USER" ]]; then
    TARGET_USER="manyfold"
fi

if [[ -z "$TARGET_DB" ]]; then
    TARGET_DB="manyfold"
fi

export PGPASSWORD="$TARGET_PASSWORD"

if ! command -v psql &> /dev/null; then
    echo "Erreur: psql n'est pas installé."
    exit 1
fi

if ! command -v pg_restore &> /dev/null; then
    echo "Erreur: pg_restore n'est pas installé."
    exit 1
fi

cleanup() {
    if [[ -n "$TEMP_DUMP" && -f "$TEMP_DUMP" ]]; then
        rm -f "$TEMP_DUMP"
    fi
}

trap cleanup EXIT

RESTORE_SOURCE="$DUMP_PATH"
if [[ "$DUMP_PATH" == *.gz ]]; then
    if ! command -v gzip &> /dev/null; then
        echo "Erreur: gzip n'est pas installé."
        exit 1
    fi

    TEMP_DUMP="$(mktemp)"
    gzip -dc "$DUMP_PATH" > "$TEMP_DUMP"
    RESTORE_SOURCE="$TEMP_DUMP"
fi

echo "Vérification de l'accès PostgreSQL sur $TARGET_HOST:$TARGET_PORT..."
psql -h "$TARGET_HOST" -p "$TARGET_PORT" -U "$TARGET_USER" -d postgres -c '\q' > /dev/null

echo "Création de la base $TARGET_DB si nécessaire..."
if ! psql -h "$TARGET_HOST" -p "$TARGET_PORT" -U "$TARGET_USER" -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = '$TARGET_DB'" | grep -qx '1'; then
    psql -h "$TARGET_HOST" -p "$TARGET_PORT" -U "$TARGET_USER" -d postgres -c "CREATE DATABASE \"$TARGET_DB\""
fi

echo "Restauration du dump dans $TARGET_DB..."
pg_restore \
    -h "$TARGET_HOST" \
    -p "$TARGET_PORT" \
    -U "$TARGET_USER" \
    -d "$TARGET_DB" \
    --clean \
    --if-exists \
    --no-owner \
    --no-privileges \
    "$RESTORE_SOURCE"

echo "Restauration terminée dans $TARGET_DB"