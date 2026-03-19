# Argo CD & GitOps Hands-On Lab

A production-grade hands-on lab covering Argo CD, GitOps, Helm, Argo Rollouts, the App of Apps pattern, and ApplicationSets — all running on a local Kind cluster with a GitHub Actions CI pipeline.

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [Repository Structure](#repository-structure)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Step-by-Step Setup](#step-by-step-setup)
  - [Step 1: Create Kind Cluster](#step-1-create-kind-cluster)
  - [Step 2: Install Argo CD](#step-2-install-argo-cd)
  - [Step 3: Install Argo Rollouts](#step-3-install-argo-rollouts)
  - [Step 4: Create Namespaces and Project](#step-4-create-namespaces-and-project)
  - [Step 5: Build and Load the Application Image](#step-5-build-and-load-the-application-image)
  - [Step 6: Deploy with App of Apps](#step-6-deploy-with-app-of-apps)
  - [Step 7: Deploy with ApplicationSets](#step-7-deploy-with-applicationsets-alternative)
  - [Step 8: Test Argo Rollouts](#step-8-test-argo-rollouts)
- [CI Pipeline](#ci-pipeline)
- [Multi-Environment Strategy](#multi-environment-strategy)
- [Failure Scenarios to Test](#failure-scenarios-to-test)
- [Expected Outputs](#expected-outputs)
- [Cleanup](#cleanup)
- [Troubleshooting](#troubleshooting)

---

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────┐
│                      GitHub Repository                       │
│  ┌──────────┐  ┌──────────────┐  ┌────────────────────────┐ │
│  │  app/     │  │ helm-charts/ │  │ environments/          │ │
│  │  (Go app) │  │ (Helm chart) │  │  dev/ qa/ prod/        │ │
│  └─────┬────┘  └──────────────┘  └────────────────────────┘ │
│        │                                                     │
│  ┌─────▼──────────────────┐                                  │
│  │ .github/workflows/     │                                  │
│  │  CI Pipeline            │                                  │
│  │  Build → Scan → Push   │                                  │
│  │  → Update Manifests    │                                  │
│  └────────────────────────┘                                  │
└───────────────────────┬──────────────────────────────────────┘
                        │ Git webhook / poll
                        ▼
┌──────────────────────────────────────────────────────────────┐
│                    Kind Cluster                              │
│                                                              │
│  ┌─────────────────────────────────────────────────────┐     │
│  │  argocd namespace                                   │     │
│  │  ┌──────────┐  ┌──────────────┐  ┌──────────────┐  │     │
│  │  │ Argo CD  │  │ Root App     │  │ AppProject   │  │     │
│  │  │ Server   │  │ (App of Apps)│  │              │  │     │
│  │  └──────────┘  └──┬───┬───┬──┘  └──────────────┘  │     │
│  └───────────────────│───│───│─────────────────────────┘     │
│                      │   │   │                               │
│         ┌────────────┘   │   └────────────┐                  │
│         ▼                ▼                ▼                   │
│  ┌────────────┐  ┌────────────┐  ┌─────────────┐            │
│  │ demo-dev   │  │ demo-qa    │  │ demo-prod   │            │
│  │ Deployment │  │ Canary     │  │ Blue-Green  │            │
│  │ 1 replica  │  │ Rollout    │  │ Rollout     │            │
│  │            │  │ 2 replicas │  │ 3 replicas  │            │
│  └────────────┘  └────────────┘  └─────────────┘            │
│                                                              │
│  ┌─────────────────────────────────────────────────────┐     │
│  │  argo-rollouts namespace                            │     │
│  │  Rollouts Controller                                │     │
│  └─────────────────────────────────────────────────────┘     │
└──────────────────────────────────────────────────────────────┘
```

---

## Repository Structure

```
.
├── app/                                 # Application source code
│   ├── main.go                          #   Go HTTP server
│   ├── go.mod                           #   Go module definition
│   ├── Dockerfile                       #   Multi-stage Docker build
│   └── .dockerignore
│
├── helm-charts/
│   └── demo-app/                        # Helm chart
│       ├── Chart.yaml
│       ├── values.yaml                  #   Default values
│       └── templates/
│           ├── _helpers.tpl             #   Template helpers
│           ├── deployment.yaml          #   Standard Deployment
│           ├── service.yaml
│           ├── serviceaccount.yaml
│           ├── ingress.yaml
│           ├── hpa.yaml                 #   Horizontal Pod Autoscaler
│           ├── pdb.yaml                 #   Pod Disruption Budget
│           ├── networkpolicy.yaml
│           ├── rollout.yaml             #   Argo Rollout resource
│           ├── rollout-services.yaml    #   Canary/preview services
│           └── analysistemplate.yaml    #   Health-check analysis
│
├── environments/                        # Per-environment Helm values
│   ├── dev/
│   │   └── values.yaml                 #   1 replica, minimal resources
│   ├── qa/
│   │   └── values.yaml                 #   2 replicas, canary rollout
│   └── prod/
│       └── values.yaml                 #   3 replicas, blue-green, HPA
│
├── argocd/
│   ├── base/
│   │   ├── namespace.yaml              #   Namespace definitions
│   │   └── project.yaml                #   AppProject with RBAC
│   ├── app-of-apps/
│   │   ├── root-app.yaml               #   Root Application
│   │   └── children/
│   │       ├── demo-app-dev.yaml       #   Dev child app
│   │       ├── demo-app-qa.yaml        #   QA child app
│   │       └── demo-app-prod.yaml      #   Prod child app
│   └── applicationsets/
│       ├── multi-env-appset.yaml       #   List generator
│       ├── git-directory-appset.yaml   #   Git directory generator
│       └── matrix-appset.yaml          #   Matrix generator
│
├── rollouts/                            # Standalone rollout examples
│   ├── canary-rollout.yaml
│   ├── bluegreen-rollout.yaml
│   └── analysis-templates.yaml
│
├── scripts/                             # Automation scripts
│   ├── kind-config.yaml                #   Kind cluster config
│   ├── 01-create-cluster.sh
│   ├── 02-install-argocd.sh
│   ├── 03-install-argo-rollouts.sh
│   ├── 04-create-namespaces.sh
│   ├── 05-build-app-image.sh
│   ├── 06-deploy-app-of-apps.sh
│   ├── 07-deploy-applicationset.sh
│   ├── 08-deploy-rollouts.sh
│   ├── setup-all.sh                    #   Run everything in one go
│   └── teardown.sh                     #   Delete the cluster
│
└── .github/
    └── workflows/
        └── ci.yaml                     #   Full CI pipeline
```

---

## Prerequisites

Install these tools before starting:

| Tool | Version | Installation |
|------|---------|-------------|
| Docker | 24+ | https://docs.docker.com/get-docker/ |
| Kind | 0.22+ | `go install sigs.k8s.io/kind@latest` or `brew install kind` |
| kubectl | 1.28+ | https://kubernetes.io/docs/tasks/tools/ |
| Helm | 3.14+ | https://helm.sh/docs/intro/install/ |
| Argo CD CLI | 2.12+ | `brew install argocd` or [releases](https://github.com/argoproj/argo-cd/releases) |
| Argo Rollouts Plugin | 1.7+ | `brew install argoproj/tap/kubectl-argo-rollouts` or [releases](https://github.com/argoproj/argo-rollouts/releases) |
| Go | 1.22+ | https://go.dev/dl/ (only for local app development) |

Verify installations:

```bash
docker version
kind version
kubectl version --client
helm version
argocd version --client
kubectl argo rollouts version
```

---

## Quick Start

Run the entire lab in one command:

```bash
bash scripts/setup-all.sh https://github.com/YOUR_USERNAME/YOUR_REPO.git
```

This will:
1. Create a 3-node Kind cluster
2. Install Argo CD
3. Install Argo Rollouts
4. Create all namespaces and the AppProject
5. Build and load the Docker image
6. Deploy the App of Apps

---

## Step-by-Step Setup

### Step 1: Create Kind Cluster

```bash
bash scripts/01-create-cluster.sh
```

This creates a 3-node cluster (1 control-plane, 2 workers) with port mappings for ingress.

**Expected output:**

```
Creating cluster "argocd-lab" ...
 ✓ Ensuring node image (kindest/node:v1.29.2) 🖼
 ✓ Preparing nodes 📦 📦 📦
 ✓ Writing configuration 📜
 ✓ Starting control-plane 🕹️
 ✓ Installing CNI 🔌
 ✓ Installing StorageClass 💾
 ✓ Joining worker nodes 🚜
Set kubectl context to "kind-argocd-lab"

NAME                       STATUS   ROLES           AGE   VERSION
argocd-lab-control-plane   Ready    control-plane   30s   v1.29.2
argocd-lab-worker          Ready    <none>          15s   v1.29.2
argocd-lab-worker2         Ready    <none>          15s   v1.29.2
```

### Step 2: Install Argo CD

```bash
bash scripts/02-install-argocd.sh
```

Installs Argo CD v2.12.0 and waits for all pods to be ready.

**Access the UI:**

```bash
# Terminal 1 — keep running
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Terminal 2 — get the admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
    -o jsonpath="{.data.password}" | base64 -d; echo
```

Open https://localhost:8080 and log in with `admin` and the password.

**Login via CLI:**

```bash
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret \
    -o jsonpath="{.data.password}" | base64 -d)
argocd login localhost:8080 --insecure --username admin --password "${ARGOCD_PASSWORD}"
```

### Step 3: Install Argo Rollouts

```bash
bash scripts/03-install-argo-rollouts.sh
```

**Expected output:**

```
namespace/argo-rollouts created
...
deployment.apps/argo-rollouts condition met

NAME                             READY   STATUS    RESTARTS   AGE
argo-rollouts-xxxxxxxxxx-xxxxx   1/1     Running   0          10s
```

### Step 4: Create Namespaces and Project

```bash
bash scripts/04-create-namespaces.sh
```

Creates namespaces `demo-dev`, `demo-qa`, `demo-prod` and the Argo CD `AppProject`.

**Expected output:**

```
NAMESPACE   STATUS   AGE
argocd      Active   2m
demo-dev    Active   1s
demo-prod   Active   1s
demo-qa     Active   1s

NAME           AGE
demo-project   1s
```

### Step 5: Build and Load the Application Image

```bash
bash scripts/05-build-app-image.sh latest
```

Builds the Go application Docker image and loads it into the Kind cluster.

**Expected output:**

```
Building demo-app:latest...
[+] Building 15.2s (12/12) FINISHED
...
Loading image into Kind cluster...
Image: "demo-app:latest" with ID "sha256:..." not yet present on node "argocd-lab-control-plane", loading...
Image: "demo-app:latest" with ID "sha256:..." not yet present on node "argocd-lab-worker", loading...
Image: "demo-app:latest" with ID "sha256:..." not yet present on node "argocd-lab-worker2", loading...
```

### Step 6: Deploy with App of Apps

```bash
bash scripts/06-deploy-app-of-apps.sh https://github.com/YOUR_USERNAME/YOUR_REPO.git
```

Deploys the root Argo CD Application, which in turn creates child applications for dev, qa, and prod.

**Verify deployment:**

```bash
# List all Argo CD applications
kubectl get applications -n argocd

# Expected:
# NAME            SYNC STATUS   HEALTH STATUS
# root-app        Synced        Healthy
# demo-app-dev    Synced        Healthy
# demo-app-qa     Synced        Healthy
# demo-app-prod   Synced        Healthy

# Check pods in each namespace
kubectl get pods -n demo-dev
kubectl get pods -n demo-qa
kubectl get pods -n demo-prod
```

**Access the application:**

```bash
# Dev
kubectl port-forward svc/demo-app-dev-demo-app -n demo-dev 9001:80
# Open http://localhost:9001

# QA
kubectl port-forward svc/demo-app-qa-demo-app -n demo-qa 9002:80
# Open http://localhost:9002

# Prod
kubectl port-forward svc/demo-app-prod-demo-app -n demo-prod 9003:80
# Open http://localhost:9003
```

### Step 7: Deploy with ApplicationSets (Alternative)

ApplicationSets are an alternative to App of Apps that auto-generate Applications from generators.

```bash
bash scripts/07-deploy-applicationset.sh https://github.com/YOUR_USERNAME/YOUR_REPO.git
```

Three generator strategies are available:

| Generator | File | Description |
|-----------|------|-------------|
| List | `multi-env-appset.yaml` | Explicit list of environments with per-env settings |
| Git Directory | `git-directory-appset.yaml` | Auto-discovers environments from `environments/*` directories |
| Matrix | `matrix-appset.yaml` | Cross-product of clusters × environments |

**Verify:**

```bash
kubectl get applicationsets -n argocd
kubectl get applications -n argocd
```

### Step 8: Test Argo Rollouts

#### Canary Deployment (QA)

```bash
# Deploy the canary rollout
kubectl apply -f rollouts/analysis-templates.yaml
kubectl apply -f rollouts/canary-rollout.yaml

# Watch the rollout
kubectl argo rollouts get rollout demo-app-canary -n demo-qa --watch
```

**Trigger a new canary release:**

```bash
# Build a new image version
bash scripts/05-build-app-image.sh v2.0.0

# Update the rollout image
kubectl argo rollouts set image demo-app-canary demo-app=demo-app:v2.0.0 -n demo-qa

# Watch traffic shifting: 10% → 30% → 60% → 100%
kubectl argo rollouts get rollout demo-app-canary -n demo-qa --watch
```

**Manual promotion/abort:**

```bash
# Promote (skip waiting)
kubectl argo rollouts promote demo-app-canary -n demo-qa

# Abort (rollback)
kubectl argo rollouts abort demo-app-canary -n demo-qa
```

#### Blue-Green Deployment (Production)

```bash
# Deploy the blue-green rollout
kubectl apply -f rollouts/analysis-templates.yaml
kubectl apply -f rollouts/bluegreen-rollout.yaml

# Watch the rollout
kubectl argo rollouts get rollout demo-app-bluegreen -n demo-prod --watch
```

**Trigger a blue-green release:**

```bash
kubectl argo rollouts set image demo-app-bluegreen demo-app=demo-app:v2.0.0 -n demo-prod

# Preview service is available for testing
kubectl port-forward svc/demo-app-preview-svc -n demo-prod 9010:80

# After testing, promote
kubectl argo rollouts promote demo-app-bluegreen -n demo-prod
```

---

## CI Pipeline

The GitHub Actions pipeline (`.github/workflows/ci.yaml`) implements a full CI/CD flow:

```
Push to main
    │
    ├── Lint & Test (Go vet, build)
    ├── Helm Lint (all environments)
    │
    ├── Security Scan (Trivy)
    │
    └── Build & Push Image
         │
         └── Update dev manifests (auto-deploy)
              │
              └── Promote to QA (manual approval)
                   │
                   └── Promote to Prod (manual approval)
```

### Pipeline Features

- **Go linting and build verification** — ensures code compiles
- **Helm linting** — validates charts against all environment values
- **Trivy security scanning** — blocks CRITICAL/HIGH CVEs
- **Multi-arch builds** — linux/amd64 and linux/arm64
- **SBOM generation** — software bill of materials
- **GitOps manifest updates** — CI updates environment values, Argo CD deploys
- **Gated promotions** — QA and prod require environment approvals

### Setup GitHub Environments

1. Go to repo Settings → Environments
2. Create `qa` environment with required reviewers
3. Create `production` environment with required reviewers and deployment branch rules

---

## Multi-Environment Strategy

| Property | Dev | QA | Prod |
|----------|-----|----|----- |
| Replicas | 1 | 2 | 3 (HPA: 3-10) |
| CPU limit | 100m | 200m | 500m |
| Memory limit | 64Mi | 128Mi | 256Mi |
| Rollout strategy | Standard Deployment | Canary | Blue-Green |
| Auto-sync | Yes (prune + selfHeal) | Yes (prune + selfHeal) | selfHeal only (no prune) |
| PDB | Disabled | minAvailable: 1 | minAvailable: 2 |
| Network Policy | Disabled | Enabled | Enabled |
| HPA | Disabled | Disabled | Enabled |
| Sync wave | 1 | 2 | 3 (deployed last) |

---

## Failure Scenarios to Test

### 1. Drift Detection and Self-Healing

```bash
# Manually scale the dev deployment
kubectl scale deployment demo-app-dev-demo-app -n demo-dev --replicas=5

# Wait 30-60 seconds — Argo CD detects drift and reverts to 1 replica
kubectl get pods -n demo-dev -w
```

**Expected:** Argo CD detects the out-of-sync state and self-heals back to 1 replica.

### 2. Broken Image Rollback

```bash
# Set a non-existent image tag
kubectl -n demo-dev set image deployment/demo-app-dev-demo-app \
    demo-app=demo-app:nonexistent-tag

# Observe: pods go to ImagePullBackOff
kubectl get pods -n demo-dev -w

# Argo CD self-heals by re-syncing the desired state from Git
kubectl get applications demo-app-dev -n argocd
```

**Expected:** Pods enter `ImagePullBackOff`, Argo CD reverts to the correct image tag.

### 3. Canary Rollout Failure

```bash
# Build a "bad" image that never becomes ready
docker build --build-arg VERSION=broken -t demo-app:broken app/
kind load docker-image demo-app:broken --name argocd-lab

# Update the rollout with the broken image
kubectl argo rollouts set image demo-app-canary demo-app=demo-app:broken -n demo-qa

# Watch it fail analysis and automatically rollback
kubectl argo rollouts get rollout demo-app-canary -n demo-qa --watch
```

**Expected:** Analysis fails, rollout aborts, stable version remains serving traffic.

### 4. Blue-Green Promotion Failure

```bash
# Start a blue-green update
kubectl argo rollouts set image demo-app-bluegreen demo-app=demo-app:broken -n demo-prod

# Preview pods fail health checks
kubectl get pods -n demo-prod

# Abort the rollout
kubectl argo rollouts abort demo-app-bluegreen -n demo-prod
```

**Expected:** Active service never switches; traffic stays on the stable version.

### 5. Namespace Deletion Recovery

```bash
# Delete all resources in a namespace
kubectl delete all --all -n demo-dev

# Argo CD detects missing resources and recreates them
kubectl get applications demo-app-dev -n argocd
kubectl get pods -n demo-dev -w
```

**Expected:** Argo CD detects `OutOfSync` status and recreates all resources.

### 6. Argo CD Server Crash Recovery

```bash
# Delete the Argo CD server pod
kubectl delete pod -l app.kubernetes.io/name=argocd-server -n argocd

# The Deployment controller restarts it
kubectl get pods -n argocd -w

# All application state is preserved in the Kubernetes API
kubectl get applications -n argocd
```

**Expected:** New pod starts, all application state is intact (stored in CRDs).

### 7. Git Repository Unavailable

```bash
# Simulate by changing repo URL to something invalid
argocd app set demo-app-dev --repo https://github.com/nonexistent/repo.git

# Check sync status
argocd app get demo-app-dev

# Fix it
argocd app set demo-app-dev --repo https://github.com/YOUR_USERNAME/YOUR_REPO.git
```

**Expected:** Application shows `ComparisonError` but existing workloads keep running.

### 8. Resource Quota Exhaustion

```bash
# Apply a restrictive quota
kubectl apply -f - <<EOF
apiVersion: v1
kind: ResourceQuota
metadata:
  name: tight-quota
  namespace: demo-dev
spec:
  hard:
    pods: "0"
EOF

# Try to sync — Argo CD reports the error but doesn't crash
argocd app sync demo-app-dev
kubectl get events -n demo-dev --sort-by='.lastTimestamp' | tail -5

# Remove the quota
kubectl delete resourcequota tight-quota -n demo-dev
```

**Expected:** Sync fails with quota error, application shows `Degraded` health.

---

## Expected Outputs

### Argo CD Application List

```
$ kubectl get applications -n argocd
NAME             SYNC STATUS   HEALTH STATUS
root-app         Synced        Healthy
demo-app-dev     Synced        Healthy
demo-app-qa      Synced        Healthy
demo-app-prod    Synced        Healthy
```

### Dev Namespace Pods

```
$ kubectl get pods -n demo-dev
NAME                                    READY   STATUS    RESTARTS   AGE
demo-app-dev-demo-app-xxxxxxxxx-xxxxx   1/1     Running   0          2m
```

### QA Namespace (with Canary Rollout)

```
$ kubectl argo rollouts get rollout demo-app-canary -n demo-qa
Name:            demo-app-canary
Namespace:       demo-qa
Status:          ✔ Healthy
Strategy:        Canary
  Step:          8/8
  SetWeight:     100
  ActualWeight:  100
Images:          demo-app:latest (stable)
Replicas:
  Desired:       3
  Current:       3
  Updated:       3
  Ready:         3
  Available:     3
```

### Prod Namespace (with Blue-Green Rollout)

```
$ kubectl argo rollouts get rollout demo-app-bluegreen -n demo-prod
Name:            demo-app-bluegreen
Namespace:       demo-prod
Status:          ✔ Healthy
Strategy:        BlueGreen
ActiveRevision:  1
Images:          demo-app:latest (active)
Replicas:
  Desired:       3
  Current:       3
  Updated:       3
  Ready:         3
  Available:     3
```

### Application Health Check

```
$ curl http://localhost:9001/health | jq
{
  "status": "healthy",
  "version": "1.0.0",
  "environment": "dev",
  "hostname": "demo-app-dev-demo-app-xxxxxxxxx-xxxxx",
  "uptime": "5m23.456s",
  "go_version": "go1.22.0"
}
```

### Application Info

```
$ curl http://localhost:9001/info | jq
{
  "version": "1.0.0",
  "environment": "dev",
  "hostname": "demo-app-dev-demo-app-xxxxxxxxx-xxxxx",
  "build_date": "2025-01-15T10:30:00Z",
  "commit_sha": "abc1234",
  "go_version": "go1.22.0",
  "goos": "linux",
  "goarch": "amd64",
  "num_cpu": 2
}
```

---

## Cleanup

```bash
bash scripts/teardown.sh
```

Or manually:

```bash
kind delete cluster --name argocd-lab
```

---

## Troubleshooting

### Argo CD Shows "Unknown" Health

```bash
# Check the application details
argocd app get <app-name> -o yaml
kubectl describe application <app-name> -n argocd
```

### Pods Stuck in Pending

```bash
# Check node resources
kubectl describe nodes | grep -A 5 "Allocated resources"

# Check events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'
```

### Image Not Found in Kind

```bash
# Verify the image was loaded
docker exec -it argocd-lab-control-plane crictl images | grep demo-app

# Reload the image
kind load docker-image demo-app:latest --name argocd-lab
```

### Sync Errors

```bash
# Get detailed sync status
argocd app get <app-name>

# Force a sync
argocd app sync <app-name> --force

# Check Argo CD logs
kubectl logs -l app.kubernetes.io/name=argocd-application-controller -n argocd --tail=50
```

### Rollout Stuck

```bash
# Get rollout details
kubectl argo rollouts get rollout <name> -n <namespace>

# Check analysis runs
kubectl get analysisruns -n <namespace>

# Retry the rollout
kubectl argo rollouts retry rollout <name> -n <namespace>
```

---

## Key Concepts Covered

| Concept | Where |
|---------|-------|
| GitOps (Git as source of truth) | All environment configs in `environments/` |
| App of Apps pattern | `argocd/app-of-apps/` |
| ApplicationSet generators | `argocd/applicationsets/` (List, Git, Matrix) |
| Helm chart templating | `helm-charts/demo-app/` |
| Multi-environment deployment | `environments/{dev,qa,prod}/` |
| Canary deployments | `rollouts/canary-rollout.yaml`, QA values |
| Blue-green deployments | `rollouts/bluegreen-rollout.yaml`, Prod values |
| Progressive delivery | Analysis templates for automated validation |
| CI/CD pipeline | `.github/workflows/ci.yaml` |
| Security scanning | Trivy in CI pipeline |
| Pod Disruption Budgets | Enabled in QA and Prod |
| Horizontal Pod Autoscaling | Enabled in Prod |
| Network Policies | Enabled in QA and Prod |
| Self-healing | Argo CD auto-sync + selfHeal |
| Sync waves | Ordered deployment (dev → qa → prod) |
| RBAC (AppProject) | `argocd/base/project.yaml` |
