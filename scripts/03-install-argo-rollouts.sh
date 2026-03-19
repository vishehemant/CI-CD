#!/usr/bin/env bash
set -euo pipefail

ROLLOUTS_VERSION="v1.7.1"

echo "============================================"
echo "  Step 3: Installing Argo Rollouts ${ROLLOUTS_VERSION}"
echo "============================================"

kubectl create namespace argo-rollouts --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -n argo-rollouts \
    -f "https://github.com/argoproj/argo-rollouts/releases/download/${ROLLOUTS_VERSION}/install.yaml"

echo "Waiting for Argo Rollouts controller..."
kubectl wait --for=condition=available deployment/argo-rollouts \
    -n argo-rollouts --timeout=300s

echo ""
echo "Argo Rollouts pods:"
kubectl get pods -n argo-rollouts
echo ""
echo "Step 3 complete."
