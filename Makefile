SHELL := /bin/bash

NAMESPACE ?= manyfold
JOB_NAME ?= manyfold-sync-force-resync
MANUAL_SYNC_MANIFEST ?= manual-sync-job.yaml

.PHONY: help ManualSync OneDrive_to_local local_to_OneDrive

help:
	@echo "Cibles disponibles:"
	@echo "  make OneDrive_to_local    # Synchronisation OneDrive -> local"
	@echo "  make local_to_OneDrive    # Synchronisation local -> OneDrive"
	@echo "  make ManualSync DIRECTION=<from-onedrive|to-onedrive>"

ManualSync:
	@if [[ "$(DIRECTION)" != "from-onedrive" && "$(DIRECTION)" != "to-onedrive" ]]; then \
		echo "Erreur: DIRECTION doit être 'from-onedrive' ou 'to-onedrive'"; \
		exit 1; \
	fi
	@echo "Suppression de l'ancien job s'il existe..."
	@kubectl delete job $(JOB_NAME) -n $(NAMESPACE) --ignore-not-found
	@echo "Lancement du job de synchronisation manuelle ($(DIRECTION))..."
	@sed "s/value: \"to-onedrive\"/value: \"$(DIRECTION)\"/" $(MANUAL_SYNC_MANIFEST) | kubectl apply -f -
	@echo "Job lancé. Suivi des logs: kubectl logs -n $(NAMESPACE) -f job/$(JOB_NAME)"

OneDrive_to_local:
	@$(MAKE) ManualSync DIRECTION=from-onedrive

local_to_OneDrive:
	@$(MAKE) ManualSync DIRECTION=to-onedrive