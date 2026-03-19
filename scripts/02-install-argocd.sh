#!/usr/bin/env bash
set -euo pipefail

ARGOCD_VERSION="v2.12.0"

echo "============================================"
echo "  Step 2: Installing Argo CD ${ARGOCD_VERSION}"
echo "============================================"

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -n argocd \
    -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"

echo "Waiting for Argo CD pods to be ready..."
kubectl wait --for=condition=available deployment/argocd-server \
    -n argocd --timeout=300s
kubectl wait --for=condition=available deployment/argocd-repo-server \
    -n argocd --timeout=300s
kubectl wait --for=condition=available deployment/argocd-applicationset-controller \
    -n argocd --timeout=300s

echo ""
echo "Argo CD pods:"
kubectl get pods -n argocd

ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret \
    -o jsonpath="{.data.password}" | base64 -d)

echo ""
echo "============================================"
echo "  Argo CD Credentials"
echo "============================================"
echo "  Username: admin"
echo "  Password: ${ARGOCD_PASSWORD}"
echo ""
echo "  To access the UI, run:"
echo "    kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "  Then open: https://localhost:8080"
echo ""
echo "  To login via CLI:"
echo "    argocd login localhost:8080 --insecure --username admin --password '${ARGOCD_PASSWORD}'"
echo ""
echo "Step 2 complete."
