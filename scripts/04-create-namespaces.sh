#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "${SCRIPT_DIR}")"

echo "============================================"
echo "  Step 4: Creating Namespaces and Project"
echo "============================================"

kubectl apply -f "${ROOT_DIR}/argocd/base/namespace.yaml"
echo ""
echo "Namespaces:"
kubectl get namespaces | grep -E "demo-|argocd"

echo ""
echo "Creating Argo CD AppProject..."
kubectl apply -f "${ROOT_DIR}/argocd/base/project.yaml"
echo ""
echo "AppProject:"
kubectl get appproject -n argocd
echo ""
echo "Step 4 complete."
