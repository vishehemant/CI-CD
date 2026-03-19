#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "╔══════════════════════════════════════════╗"
echo "║  Argo CD GitOps Lab — Full Setup         ║"
echo "╚══════════════════════════════════════════╝"
echo ""

REPO_URL="${1:-}"
if [ -z "${REPO_URL}" ]; then
    REPO_URL=$(git config --get remote.origin.url 2>/dev/null || echo "")
fi

if [ -z "${REPO_URL}" ]; then
    echo "Usage: $0 <git-repo-url>"
    echo "Example: $0 https://github.com/user/repo.git"
    exit 1
fi

echo "Repository: ${REPO_URL}"
echo ""

bash "${SCRIPT_DIR}/01-create-cluster.sh"
echo ""

bash "${SCRIPT_DIR}/02-install-argocd.sh"
echo ""

bash "${SCRIPT_DIR}/03-install-argo-rollouts.sh"
echo ""

bash "${SCRIPT_DIR}/04-create-namespaces.sh"
echo ""

bash "${SCRIPT_DIR}/05-build-app-image.sh" latest
echo ""

bash "${SCRIPT_DIR}/06-deploy-app-of-apps.sh" "${REPO_URL}"
echo ""

echo "╔══════════════════════════════════════════╗"
echo "║  Setup Complete!                         ║"
echo "╚══════════════════════════════════════════╝"
echo ""
echo "Next steps:"
echo "  1. Port-forward Argo CD UI:"
echo "     kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo ""
echo "  2. Open: https://localhost:8080"
echo ""
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret \
    -o jsonpath="{.data.password}" | base64 -d 2>/dev/null || echo "<see step 2 output>")
echo "  3. Login: admin / ${ARGOCD_PASSWORD}"
echo ""
echo "  4. Check applications:"
echo "     kubectl get applications -n argocd"
echo ""
echo "  5. Deploy rollouts (optional):"
echo "     bash scripts/08-deploy-rollouts.sh"
echo ""
echo "  6. Deploy ApplicationSets (alternative to App of Apps):"
echo "     bash scripts/07-deploy-applicationset.sh ${REPO_URL}"
