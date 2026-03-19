#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="argocd-lab"

echo "============================================"
echo "  Tearing Down Lab Environment"
echo "============================================"

read -p "This will delete the Kind cluster '${CLUSTER_NAME}'. Continue? (y/N): " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    echo "Aborted."
    exit 0
fi

echo "Deleting Kind cluster..."
kind delete cluster --name "${CLUSTER_NAME}"

echo ""
echo "Cleaning up Docker resources..."
docker system prune -f --filter "label=io.x-k8s.kind.cluster=${CLUSTER_NAME}" 2>/dev/null || true

echo ""
echo "Teardown complete."
