#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLUSTER_NAME="argocd-lab"

echo "============================================"
echo "  Step 1: Creating Kind Cluster"
echo "============================================"

if kind get clusters 2>/dev/null | grep -q "^${CLUSTER_NAME}$"; then
    echo "Cluster '${CLUSTER_NAME}' already exists. Delete it first with:"
    echo "  kind delete cluster --name ${CLUSTER_NAME}"
    echo ""
    read -p "Delete and recreate? (y/N): " confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        kind delete cluster --name "${CLUSTER_NAME}"
    else
        echo "Using existing cluster."
        kubectl cluster-info --context "kind-${CLUSTER_NAME}"
        exit 0
    fi
fi

kind create cluster --config "${SCRIPT_DIR}/kind-config.yaml" --wait 120s

echo ""
echo "Cluster created. Verifying..."
kubectl cluster-info --context "kind-${CLUSTER_NAME}"
kubectl get nodes
echo ""
echo "Step 1 complete."
