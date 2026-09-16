SHELL := bash

NAMESPACE ?= manyfold
JOB_NAME ?= manyfold-sync-force-resync
MANUAL_SYNC_MANIFEST ?= manual-sync-job.yaml

.PHONY: help ManualSync Gdrive_to_local local_to_Gdrive resync

help:
	@echo "Cibles disponibles:"
	@echo "  make resync               # Synchronisation bidirectionnelle avec déverrouillage automatique"
	@echo "  make Gdrive_to_local      # Synchronisation Google Drive -> local"
	@echo "  make local_to_Gdrive      # Synchronisation local -> Google Drive"
	@echo "  make ManualSync DIRECTION=<from-gdrive|to-gdrive|bidirectional>"

resync:
	@$(MAKE) ManualSync DIRECTION=bidirectional

ManualSync:
	@if [[ "$(DIRECTION)" != "from-gdrive" && "$(DIRECTION)" != "to-gdrive" && "$(DIRECTION)" != "bidirectional" ]]; then \
		echo "Erreur: DIRECTION doit être 'from-gdrive', 'to-gdrive' ou 'bidirectional'"; \
		exit 1; \
	fi
	@echo "Suppression de l'ancien job s'il existe..."
	@kubectl delete job $(JOB_NAME) -n $(NAMESPACE) --ignore-not-found --wait=true
	@echo "Lancement du job de synchronisation manuelle ($(DIRECTION))..."
	@sed "s/value: \"bidirectional\"/value: \"$(DIRECTION)\"/" $(MANUAL_SYNC_MANIFEST) | kubectl apply -f -
	@echo "Suivi des logs..."
	@kubectl wait -n $(NAMESPACE) --for=condition=ready pod -l job-name=$(JOB_NAME) --timeout=5m 2>/dev/null || true
	@kubectl logs -n $(NAMESPACE) -f job/$(JOB_NAME) -c rclone-sync --pod-running-timeout=5m

Gdrive_to_local:
	@$(MAKE) ManualSync DIRECTION=from-gdrive

local_to_Gdrive:
	@$(MAKE) ManualSync DIRECTION=to-gdrive