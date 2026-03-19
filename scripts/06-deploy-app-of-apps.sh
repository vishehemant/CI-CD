#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "${SCRIPT_DIR}")"

echo "============================================"
echo "  Step 6: Deploying App of Apps"
echo "============================================"

REPO_URL="${1:-}"
if [ -z "${REPO_URL}" ]; then
    REPO_URL=$(git -C "${ROOT_DIR}" config --get remote.origin.url 2>/dev/null || echo "")
    if [ -z "${REPO_URL}" ]; then
        echo "ERROR: Could not detect repo URL."
        echo "Usage: $0 <git-repo-url>"
        echo "Example: $0 https://github.com/user/repo.git"
        exit 1
    fi
fi

echo "Using repo URL: ${REPO_URL}"

TMPDIR=$(mktemp -d)
trap 'rm -rf "${TMPDIR}"' EXIT

cp "${ROOT_DIR}/argocd/app-of-apps/root-app.yaml" "${TMPDIR}/root-app.yaml"
sed -i "s|REPLACE_WITH_YOUR_REPO_URL|${REPO_URL}|g" "${TMPDIR}/root-app.yaml"

for file in "${ROOT_DIR}"/argocd/app-of-apps/children/*.yaml; do
    fname=$(basename "${file}")
    cp "${file}" "${TMPDIR}/${fname}"
    sed -i "s|REPLACE_WITH_YOUR_REPO_URL|${REPO_URL}|g" "${TMPDIR}/${fname}"
done

echo ""
echo "Applying root application..."
kubectl apply -f "${TMPDIR}/root-app.yaml"

echo ""
echo "Root application created. Argo CD will now sync child applications."
echo ""
echo "Monitor with:"
echo "  kubectl get applications -n argocd"
echo "  argocd app list"
echo ""
echo "Step 6 complete."
