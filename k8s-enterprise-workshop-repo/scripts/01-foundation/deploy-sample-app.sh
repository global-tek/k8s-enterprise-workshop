#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Deploying Sample Application ===${NC}"

# Create namespace
echo -e "\n${YELLOW}Creating namespace...${NC}"
kubectl apply -f - <<EOF
apiVersion: v1
kind: Namespace
metadata:
  name: sample-app
  labels:
    environment: demo
    team: platform
EOF

# Deploy the application
echo -e "\n${YELLOW}Deploying application resources...${NC}"
kubectl apply -f ../../resources/01-foundation/sample-app-manifest.yaml

# Wait for deployment
echo -e "\n${YELLOW}Waiting for deployment to be ready...${NC}"
kubectl wait --for=condition=available --timeout=300s deployment/sample-app -n sample-app

# Show status
echo -e "\n${GREEN}=== Deployment Status ===${NC}"
kubectl get all -n sample-app

# Get pod details
echo -e "\n${GREEN}=== Pod Details ===${NC}"
kubectl get pods -n sample-app -o wide

echo -e "\n${GREEN}✓ Sample application deployed successfully!${NC}"
echo -e "\nTo access the application:"
echo -e "  ${YELLOW}kubectl port-forward -n sample-app svc/sample-app 8080:80${NC}"
echo -e "\nThen visit: http://localhost:8080"
