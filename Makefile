SHELL := /bin/bash

NAMESPACE ?= manyfold
JOB_NAME ?= manyfold-sync-force-resync
MANUAL_SYNC_MANIFEST ?= manual-sync-job.yaml

.PHONY: help ManualSync Gdrive_to_local local_to_Gdrive

help:
	@echo "Cibles disponibles:"
	@echo "  make Gdrive_to_local      # Synchronisation Google Drive -> local"
	@echo "  make local_to_Gdrive      # Synchronisation local -> Google Drive"
	@echo "  make ManualSync DIRECTION=<from-gdrive|to-gdrive|bidirectional>"

ManualSync:
	@if [[ "$(DIRECTION)" != "from-gdrive" && "$(DIRECTION)" != "to-gdrive" && "$(DIRECTION)" != "bidirectional" ]]; then \
		echo "Erreur: DIRECTION doit être 'from-gdrive', 'to-gdrive' ou 'bidirectional'"; \
		exit 1; \
	fi
	@echo "Suppression de l'ancien job s'il existe..."
	@kubectl delete job $(JOB_NAME) -n $(NAMESPACE) --ignore-not-found --wait=true
	@echo "Lancement du job de synchronisation manuelle ($(DIRECTION))..."
	@sed "s/value: \"bidirectional\"/value: \"$(DIRECTION)\"/" $(MANUAL_SYNC_MANIFEST) | kubectl apply -f -
	@echo "Job lancé. Affichage des logs en direct..."
	@kubectl wait -n $(NAMESPACE) --for=create pod -l job-name=$(JOB_NAME) --timeout=5m
	@POD_NAME=$$(kubectl get pods -n $(NAMESPACE) -l job-name=$(JOB_NAME) --sort-by=.metadata.creationTimestamp -o name | tail -n 1 | cut -d/ -f2); \
	if [[ -z "$$POD_NAME" ]]; then \
		echo "Erreur: impossible de déterminer le pod du job $(JOB_NAME)"; \
		exit 1; \
	fi; \
	echo "Suivi des logs du pod $$POD_NAME"; \
	for attempt in $$(seq 1 150); do \
		if kubectl logs -n $(NAMESPACE) -f pod/$$POD_NAME -c rclone-sync --pod-running-timeout=30s; then \
			exit 0; \
		fi; \
		PHASE=$$(kubectl get pod $$POD_NAME -n $(NAMESPACE) -o jsonpath='{.status.phase}' 2>/dev/null || true); \
		if [[ "$$PHASE" == "Succeeded" ]]; then \
			echo "Job terminé avec succès."; \
			exit 0; \
		fi; \
		if [[ "$$PHASE" == "Failed" ]]; then \
			echo "Job terminé en échec."; \
			exit 1; \
		fi; \
		echo "Le conteneur rclone-sync n'est pas encore prêt (phase=$$PHASE), nouvelle tentative..."; \
		sleep 2; \
	done; \
	echo "Erreur: timeout en attente des logs du pod $$POD_NAME"; \
	exit 1

Gdrive_to_local:
	@$(MAKE) ManualSync DIRECTION=from-gdrive

local_to_Gdrive:
	@$(MAKE) ManualSync DIRECTION=to-gdrive