#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "${SCRIPT_DIR}")"

echo "============================================"
echo "  Step 8: Deploying Argo Rollouts Examples"
echo "============================================"

echo "Choose a rollout strategy to deploy:"
echo "  1) Canary  (deploys to demo-qa namespace)"
echo "  2) Blue-Green (deploys to demo-prod namespace)"
echo "  3) Both"
echo ""
read -p "Selection (1/2/3) [1]: " choice
choice="${choice:-1}"

case "${choice}" in
    1)
        echo "Deploying canary rollout..."
        kubectl apply -f "${ROOT_DIR}/rollouts/analysis-templates.yaml" 2>/dev/null || true
        kubectl apply -f "${ROOT_DIR}/rollouts/canary-rollout.yaml"
        echo ""
        echo "Watch the rollout:"
        echo "  kubectl argo rollouts get rollout demo-app-canary -n demo-qa --watch"
        ;;
    2)
        echo "Deploying blue-green rollout..."
        kubectl apply -f "${ROOT_DIR}/rollouts/analysis-templates.yaml" 2>/dev/null || true
        kubectl apply -f "${ROOT_DIR}/rollouts/bluegreen-rollout.yaml"
        echo ""
        echo "Watch the rollout:"
        echo "  kubectl argo rollouts get rollout demo-app-bluegreen -n demo-prod --watch"
        ;;
    3)
        echo "Deploying both rollouts..."
        kubectl apply -f "${ROOT_DIR}/rollouts/analysis-templates.yaml"
        kubectl apply -f "${ROOT_DIR}/rollouts/canary-rollout.yaml"
        kubectl apply -f "${ROOT_DIR}/rollouts/bluegreen-rollout.yaml"
        echo ""
        echo "Watch rollouts:"
        echo "  kubectl argo rollouts get rollout demo-app-canary -n demo-qa --watch"
        echo "  kubectl argo rollouts get rollout demo-app-bluegreen -n demo-prod --watch"
        ;;
    *)
        echo "Invalid choice"
        exit 1
        ;;
esac

echo ""
echo "Step 8 complete."
