#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "${SCRIPT_DIR}")"
CLUSTER_NAME="argocd-lab"
IMAGE_TAG="${1:-latest}"

echo "============================================"
echo "  Step 5: Building and Loading App Image"
echo "============================================"

echo "Building demo-app:${IMAGE_TAG}..."
docker build \
    --build-arg VERSION="${IMAGE_TAG}" \
    --build-arg COMMIT_SHA="$(git -C "${ROOT_DIR}" rev-parse --short HEAD 2>/dev/null || echo 'local')" \
    --build-arg BUILD_DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    -t "demo-app:${IMAGE_TAG}" \
    "${ROOT_DIR}/app"

echo ""
echo "Loading image into Kind cluster..."
kind load docker-image "demo-app:${IMAGE_TAG}" --name "${CLUSTER_NAME}"

echo ""
echo "Image loaded. Verify with:"
echo "  docker exec -it ${CLUSTER_NAME}-control-plane crictl images | grep demo-app"
echo ""
echo "Step 5 complete."
