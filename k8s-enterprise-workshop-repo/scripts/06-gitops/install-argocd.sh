#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Installing ArgoCD ===${NC}"

# Create argocd namespace
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -

# Install ArgoCD
echo -e "\n${YELLOW}Installing ArgoCD...${NC}"
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for ArgoCD to be ready
echo -e "\n${YELLOW}Waiting for ArgoCD to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=argocd-server -n argocd --timeout=300s

# Patch ArgoCD server to use LoadBalancer (optional, for easier access)
echo -e "\n${YELLOW}Configuring ArgoCD server service...${NC}"
kubectl patch svc argocd-server -n argocd -p '{"spec": {"type": "LoadBalancer"}}'

# Get initial admin password
echo -e "\n${YELLOW}Getting initial admin password...${NC}"
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d)

# Install ArgoCD CLI
if ! command -v argocd &> /dev/null; then
    echo -e "\n${YELLOW}Installing ArgoCD CLI...${NC}"
    VERSION=$(curl --silent "https://api.github.com/repos/argoproj/argo-cd/releases/latest" | grep '"tag_name"' | sed -E 's/.*"([^"]+)".*/\1/')
    curl -sSL -o /usr/local/bin/argocd https://github.com/argoproj/argo-cd/releases/download/$VERSION/argocd-linux-amd64
    chmod +x /usr/local/bin/argocd
fi

# Show ArgoCD status
echo -e "\n${GREEN}=== ArgoCD Status ===${NC}"
kubectl get pods -n argocd

echo -e "\n${GREEN}=== ArgoCD Services ===${NC}"
kubectl get svc -n argocd

echo -e "\n${GREEN}✓ ArgoCD installed successfully!${NC}"

echo -e "\n${YELLOW}ArgoCD Login Information:${NC}"
echo "  Username: admin"
echo "  Password: ${ARGOCD_PASSWORD}"

echo -e "\n${YELLOW}Access ArgoCD UI (via port-forward):${NC}"
echo "  kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "  URL: https://localhost:8080"
echo "  (Accept self-signed certificate warning)"

echo -e "\n${YELLOW}Or wait for LoadBalancer IP:${NC}"
echo "  kubectl get svc argocd-server -n argocd"

echo -e "\n${YELLOW}Login via CLI:${NC}"
echo "  kubectl port-forward svc/argocd-server -n argocd 8080:443 &"
echo "  argocd login localhost:8080 --username admin --password ${ARGOCD_PASSWORD} --insecure"

echo -e "\n${YELLOW}Change admin password (recommended):${NC}"
echo "  argocd account update-password"

echo -e "\n${YELLOW}Next Steps:${NC}"
echo "1. Create an Application resource"
echo "2. kubectl apply -f ../../resources/06-gitops/application-examples.yaml"
echo "3. View in ArgoCD UI"
