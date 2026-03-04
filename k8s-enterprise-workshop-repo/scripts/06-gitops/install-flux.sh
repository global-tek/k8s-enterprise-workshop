#!/bin/bash
set -euo pipefail

# Install Flux v2
echo "Installing Flux v2..."

# Install Flux CLI
if ! command -v flux &> /dev/null; then
  echo "Installing Flux CLI..."
  curl -s https://fluxcd.io/install.sh | bash
  export PATH=$PATH:$HOME/.flux/bin
fi

# Check prerequisites
flux check --pre

# Bootstrap Flux (requires GitHub token)
GITHUB_USER=${GITHUB_USER:-""}
GITHUB_REPO=${GITHUB_REPO:-""}
GITHUB_TOKEN=${GITHUB_TOKEN:-""}

if [ -z "$GITHUB_USER" ] || [ -z "$GITHUB_REPO" ]; then
  echo "Please set GITHUB_USER and GITHUB_REPO environment variables"
  echo "Example:"
  echo "  export GITHUB_USER=myuser"
  echo "  export GITHUB_REPO=fleet-infra"
  echo "  export GITHUB_TOKEN=ghp_xxxx"
  echo ""
  echo "Installing Flux without bootstrap..."
  flux install
else
  echo "Bootstrapping Flux with GitHub..."
  flux bootstrap github \
    --owner="${GITHUB_USER}" \
    --repository="${GITHUB_REPO}" \
    --branch=main \
    --path=clusters/my-cluster \
    --personal
fi

echo ""
echo "Flux installed successfully!"
echo ""
echo "Verify installation:"
echo "  flux check"
echo ""
echo "Create a GitRepository:"
echo "  flux create source git my-app \\"
echo "    --url=https://github.com/example/my-app \\"
echo "    --branch=main \\"
echo "    --interval=1m"
echo ""
echo "Create a Kustomization:"
echo "  flux create kustomization my-app \\"
echo "    --source=my-app \\"
echo "    --path=./k8s \\"
echo "    --prune=true \\"
echo "    --interval=5m"
