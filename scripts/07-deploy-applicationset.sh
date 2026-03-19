#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "${SCRIPT_DIR}")"

echo "============================================"
echo "  Step 7: Deploying ApplicationSet"
echo "============================================"

REPO_URL="${1:-}"
if [ -z "${REPO_URL}" ]; then
    REPO_URL=$(git -C "${ROOT_DIR}" config --get remote.origin.url 2>/dev/null || echo "")
    if [ -z "${REPO_URL}" ]; then
        echo "ERROR: Could not detect repo URL."
        echo "Usage: $0 <git-repo-url>"
        exit 1
    fi
fi

echo "Using repo URL: ${REPO_URL}"
echo ""

echo "Choose an ApplicationSet strategy:"
echo "  1) List Generator    — multi-env-appset.yaml (recommended for this lab)"
echo "  2) Git Generator     — git-directory-appset.yaml"
echo "  3) Matrix Generator  — matrix-appset.yaml"
echo ""
read -p "Selection (1/2/3) [1]: " choice
choice="${choice:-1}"

case "${choice}" in
    1) APPSET_FILE="multi-env-appset.yaml" ;;
    2) APPSET_FILE="git-directory-appset.yaml" ;;
    3) APPSET_FILE="matrix-appset.yaml" ;;
    *) echo "Invalid choice"; exit 1 ;;
esac

TMPFILE=$(mktemp)
trap 'rm -f "${TMPFILE}"' EXIT

cp "${ROOT_DIR}/argocd/applicationsets/${APPSET_FILE}" "${TMPFILE}"
sed -i "s|REPLACE_WITH_YOUR_REPO_URL|${REPO_URL}|g" "${TMPFILE}"

echo "Applying ${APPSET_FILE}..."
kubectl apply -f "${TMPFILE}"

echo ""
echo "ApplicationSet created. Check generated applications:"
echo "  kubectl get applicationsets -n argocd"
echo "  kubectl get applications -n argocd"
echo ""
echo "Step 7 complete."
