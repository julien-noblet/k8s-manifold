# Manyfold — Directives de l'Agent

Ce dépôt contient les manifestes Kubernetes pour **Manyfold** (gestionnaire et archivage de modèles d'impression 3D).

---

## 1. Architecture Applicative

- **Workload** : Déploiement Kustomize dans `k8s/` (Rails backend, Puma, PostgreSQL).
- **Gestion des Secrets** : Utilisation de **Sealed Secrets** (`k8s/base/sealed-secrets.yaml`) générés via les scripts sous [`scripts/`](scripts/).
- **Synchronisation & Stockage** : Volume persistant Longhorn + synchronisation externe via `rclone` (secret scellé `k8s/base/sealed-secret-rclone.yaml`).

---

## 2. Déploiement GitOps (ArgoCD)

> [!IMPORTANT]
> Le déploiement sur le cluster est orchestré de manière continue par **ArgoCD** depuis le Control Repository **`home-lab`** ([`manyfold.yaml`](file:///home/julien/projects/home-lab/kubernetes/primitives/argocd/applications/manyfold.yaml)).

- **Namespace** : `manyfold`.
- **Branche surveillée** : `main`.
- **Répertoire Kustomize surveillé** : `k8s/`.
- Les anciens fichiers résiduels `argocd/` ont été nettoyés au profit de la déclaration centralisée dans `home-lab`.
