#!/bin/bash
set -e

JOB_NAME="manyfold-sync-force-resync-unlock"
NAMESPACE="manyfold"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
YAML_PATH="$SCRIPT_DIR/../manual-sync-job-unlock.yaml"

echo "Suppression de l'ancien job s'il existe..."
kubectl delete job $JOB_NAME -n $NAMESPACE --ignore-not-found

echo "Lancement du job de déverrouillage..."
kubectl apply -f "$YAML_PATH"

echo "Job lancé ! Pour suivre les logs :"
echo "kubectl logs -n $NAMESPACE -f job/$JOB_NAME"
