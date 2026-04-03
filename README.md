# Manyfold Kubernetes Manifests

A production-ready Kubernetes deployment for [Manyfold](https://manyfold.app) — an open-source 3D model library platform — with integrated cloud synchronization, automated updates, and GitOps workflow via ArgoCD.

## 🎯 Overview

This repository contains all the necessary Kubernetes manifests to deploy and manage a complete Manyfold instance on K3s with:

- **Application Server**: Manyfold web application with health checks and resource management
- **Database**: PostgreSQL with persistent storage
- **Cache Layer**: Redis for session and job management
- **Cloud Sync**: Automated OneDrive synchronization with rclone and bisync
- **Secrets Management**: SealedSecrets for secure credential handling
- **GitOps**: ArgoCD for declarative, automated deployment management
- **Image Updates**: Automated digest pinning and updates via GitHub Actions

## 📋 Prerequisites

- **Kubernetes Cluster**: K3s or any Kubernetes 1.20+ (tested on K3s)
- **Storage**: Local persistent storage (local-path storage class)
- **ArgoCD**: Installed in the cluster (`argocd` namespace)
- **SealedSecrets**: Operator installed in the cluster (`kube-system` namespace)
- **Tools** (for management scripts):
  - `kubectl`
  - `kubeseal`
  - `rclone` (optional, for local testing)

## 🚀 Quick Start

### 1. Clone the Repository

```bash
git clone git@github.com:julien-noblet/k8s-manifold.git
cd k8s-manifold
```

### 2. Deploy via ArgoCD (Recommended)

Configure repository credentials, then register the application in ArgoCD:

```bash
cp argocd/repository-secret.template.yaml argocd/repository-secret.yaml
# Edit argocd/repository-secret.yaml and replace REPLACE_WITH_YOUR_PRIVATE_KEY
kubectl apply -f argocd/repository-secret.yaml
```

Then register the application:

```bash
kubectl apply -f argocd/application.yaml
```

ArgoCD will automatically sync and maintain the deployment using GitOps principles.

### 3. Manual Deployment (Alternative)

Apply Kustomize overlays directly:

```bash
kubectl apply -k k8s/overlays/prod
```

## 📁 Project Structure

```
k8s-manifold/
├── argocd/
│   ├── application.yaml           # ArgoCD Application manifest
│   └── repository-secret.template.yaml # ArgoCD private Git repository credentials template
├── k8s/
│   ├── base/                      # Kustomize base manifests
│   │   ├── namespace.yaml
│   │   ├── manyfold.yaml          # Main Deployment + Service
│   │   ├── postgres.yaml          # PostgreSQL Deployment + Service
│   │   ├── redis.yaml             # Redis Deployment + Service
│   │   ├── pvcs.yaml              # PersistentVolumeClaims
│   │   ├── pvc-bisync.yaml        # Bisync workdir PVC
│   │   ├── ingressroute.yaml      # Traefik IngressRoute
│   │   ├── sealed-secrets.yaml    # Encrypted secrets
│   │   ├── sealed-secret-rclone.yaml # Encrypted rclone config
│   │   ├── cronjob-sync.yaml      # Hourly sync CronJob
│   │   ├── configmap-rclone-sync.yaml # Sync script
│   │   ├── kustomization.yaml     # Kustomize configuration with image digests
│   └── overlays/
│       └── prod/                  # Production overlay
│           └── kustomization.yaml
├── scripts/
│   ├── init-sealed-secrets.sh     # Generate SealedSecrets
│   ├── create-rclone-secret.sh    # Create rclone config secret
│   └── run-unlock-job.sh          # Run unlock synchronization job
├── .github/
│   └── scripts/
│       └── check_update_images.py # GitHub Action for image updates
├── images.yaml                    # Image tracking configuration
├── manual-sync-job.yaml           # Manual sync job
└── manual-sync-job-unlock.yaml    # Manual sync with lock cleanup
```

## ⚙️ Configuration

### 1. Secrets Initialization

Initialize SealedSecrets with random passwords:

```bash
./scripts/init-sealed-secrets.sh
```

This generates encrypted secrets for:
- `DATABASE_PASSWORD`
- `POSTGRES_PASSWORD`
- `SECRET_KEY_BASE`

### 2. rclone Configuration

Create the encrypted rclone configuration:

```bash
./scripts/create-rclone-secret.sh
```

You'll be prompted to set up your OneDrive authentication.

### 3. Node Affinity

By default, all workloads are scheduled on `aspire3` node:

```yaml
nodeSelector:
  kubernetes.io/hostname: aspire3
```

Modify this in the respective manifest files to match your node names.

## 🔄 Synchronization

### Automated Hourly Sync

A CronJob automatically syncs libraries from/to OneDrive every hour:

```yaml
schedule: "0 */1 * * *"
```

Edit `k8s/base/cronjob-sync.yaml` to change the schedule.

### Manual Synchronization

Trigger an immediate sync:

```bash
./scripts/run-unlock-job.sh
```

Monitor logs:

```bash
kubectl logs -n manyfold -f job/manyfold-sync-force-resync-unlock
```

### Retrieve Database Credentials

Extract secrets from the cluster:

```bash
kubectl get secret manyfold-secrets -n manyfold -o go-template='{{range $k,$v := .data}}{{$k}}={{"\n"}}{{$v|base64decode}}{{"\n\n"}}{{end}}'
```

## 🖼️ Accessing Manyfold

### Via Traefik Ingress

The application is accessible at:
- **HTTP**: `http://manyfold.local:8080` or `http://manyfold3d.local:8080`
- **HTTPS**: Configured in `k8s/base/ingressroute.yaml`

### Port Forwarding (Debug)

```bash
kubectl port-forward -n manyfold svc/manyfold 3214:3214
# Access at http://localhost:3214
```

## 📊 Resource Requirements

### CPU & Memory Limits

| Component  | Requests | Limits |
|-----------|----------|--------|
| Manyfold  | 256Mi / N/A | 1Gi / N/A |
| PostgreSQL | 128Mi / 100m | 512Mi / 500m |
| Redis     | 32Mi / 50m | 128Mi / 250m |
| rclone    | 256Mi / 100m | 512Mi / 1 |

### Storage

| Component  | Size |
|-----------|------|
| Libraries | 100Gi |
| PostgreSQL | 10Gi |
| Bisync Workdir | 1Gi |

## 🔐 Security Features

- **SealedSecrets**: Credentials are encrypted at rest in git
- **Read-Only Mounts**: Configuration and scripts mounted as read-only
- **Non-Root Execution**: Containers run as UID 1000
- **Pod Security Context**: Enforced user/group context

## 🤖 Automated Image Updates

The GitHub Actions workflow automatically:

1. Tracks configured image tags (defined in `images.yaml`)
2. Fetches current digest hashes using skopeo
3. Updates `k8s/base/kustomization.yaml` with pinned digests
4. Creates a pull request for review and merge

**Workflow file**: `.github/workflows/` (check your repository)

**Configuration**: Edit `images.yaml` to track additional images.

## 🐛 Troubleshooting

### SealedSecrets Not Decrypting

Ensure the SealedSecrets controller is running:

```bash
kubectl get pods -n kube-system -l app.kubernetes.io/name=sealed-secrets
```

### Sync Job Fails

Check logs:

```bash
kubectl logs -n manyfold -l app=manyfold-sync --tail=50
```

Verify rclone config is valid:

```bash
kubectl get secret rclone-config -n manyfold -o jsonpath='{.data.rclone\.conf}' | base64 -d
```

### Pod Not Scheduling

Verify node selector matches available nodes:

```bash
kubectl get nodes --show-labels
```

### Database Connection Issues

Test PostgreSQL connectivity:

```bash
kubectl run -it --rm debug --image=postgres:15-alpine --restart=Never -- \
  psql -h manyfold-postgres -U manyfold -d manyfold
```

## 📚 Documentation

- [Manyfold GitHub](https://github.com/manyfold3d/manyfold)
- [K3s Documentation](https://docs.k3s.io/)
- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [Kustomize Guide](https://kustomize.io/)
- [SealedSecrets Docs](https://github.com/bitnami-labs/sealed-secrets)

## 🔄 Git Workflow

This project uses GitOps with ArgoCD:

1. **Make changes** to manifests in the repository
2. **Commit and push** to the main branch
3. **ArgoCD automatically syncs** within 3 minutes (or manually trigger sync)
4. **Monitor sync status** in ArgoCD UI

```bash
# Manual sync via CLI
argocd app sync manyfold

# Check sync status
argocd app get manyfold
```

## 📝 License

This repository contains Kubernetes manifests for deploying Manyfold. Refer to the [Manyfold license](https://github.com/manyfold3d/manyfold/blob/main/LICENSE) for the application itself.

## 👤 Author

Created by [julien-noblet](https://github.com/julien-noblet)

---

**Questions or issues?** Open an issue or check the [Manyfold community](https://discord.gg/manyfold).
