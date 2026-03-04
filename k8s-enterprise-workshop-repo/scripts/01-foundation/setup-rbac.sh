#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Setting up RBAC Examples ===${NC}"

# Verify namespace exists
if ! kubectl get namespace sample-app &> /dev/null; then
    echo -e "${YELLOW}Creating sample-app namespace...${NC}"
    kubectl create namespace sample-app
fi

# Apply RBAC examples
echo -e "\n${YELLOW}Applying RBAC configurations...${NC}"
kubectl apply -f ../../resources/01-foundation/rbac-examples.yaml

# Create a service account token (for Kubernetes 1.24+)
echo -e "\n${YELLOW}Creating service account token for cicd-deployer...${NC}"
kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: cicd-deployer-token
  namespace: sample-app
  annotations:
    kubernetes.io/service-account.name: cicd-deployer
type: kubernetes.io/service-account-token
EOF

# Wait for token to be generated
sleep 2

# Display service account token
echo -e "\n${GREEN}=== CI/CD Service Account Token ===${NC}"
TOKEN=$(kubectl get secret cicd-deployer-token -n sample-app -o jsonpath='{.data.token}' | base64 -d)
echo "Token: ${TOKEN:0:50}..."

# Show created resources
echo -e "\n${GREEN}=== Created RBAC Resources ===${NC}"
echo -e "\n${YELLOW}Roles:${NC}"
kubectl get roles -n sample-app

echo -e "\n${YELLOW}RoleBindings:${NC}"
kubectl get rolebindings -n sample-app

echo -e "\n${YELLOW}Service Accounts:${NC}"
kubectl get serviceaccounts -n sample-app

echo -e "\n${YELLOW}ClusterRoles (custom):${NC}"
kubectl get clusterroles read-only 2>/dev/null || echo "None created"

echo -e "\n${GREEN}✓ RBAC configuration complete!${NC}"

echo -e "\n${YELLOW}Testing RBAC:${NC}"
echo "To test with service account:"
echo "  kubectl auth can-i create deployments --as=system:serviceaccount:sample-app:cicd-deployer -n sample-app"
echo "  kubectl auth can-i delete nodes --as=system:serviceaccount:sample-app:cicd-deployer"
