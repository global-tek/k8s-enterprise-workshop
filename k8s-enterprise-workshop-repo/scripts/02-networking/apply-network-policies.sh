#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Applying Network Policies ===${NC}"

# Verify namespace exists
if ! kubectl get namespace sample-app &> /dev/null; then
    echo -e "${YELLOW}Creating sample-app namespace...${NC}"
    kubectl create namespace sample-app
fi

# Check if CNI supports network policies
echo -e "\n${YELLOW}Checking CNI support for network policies...${NC}"
PODS=$(kubectl get pods -n kube-system -o name | grep -E 'calico|cilium|weave|canal' || true)
if [ -z "$PODS" ]; then
    echo -e "${RED}WARNING: No network policy-capable CNI detected!${NC}"
    echo -e "${YELLOW}Network policies require Calico, Cilium, Weave, or similar CNI${NC}"
    echo -e "For Kind clusters, use: ../../scripts/01-foundation/create-kind-cluster.sh"
fi

# Apply network policies
echo -e "\n${YELLOW}Applying network policies...${NC}"
kubectl apply -f ../../resources/02-networking/network-policies.yaml

# Show created policies
echo -e "\n${GREEN}=== Network Policies Created ===${NC}"
kubectl get networkpolicies -n sample-app

# Test network policy (if pods exist)
if kubectl get pods -n sample-app -l app=sample-app &> /dev/null; then
    echo -e "\n${YELLOW}Testing network policies...${NC}"
    
    # Deploy a test pod
    kubectl run test-pod --image=busybox:1.35 -n default --rm -it --restart=Never -- /bin/sh -c "
        echo 'Testing connectivity to sample-app...'
        nc -zv -w 2 sample-app.sample-app.svc.cluster.local 80 || echo 'Connection blocked (expected with default-deny)'
    " 2>&1 || true
fi

echo -e "\n${GREEN}✓ Network policies applied!${NC}"

echo -e "\n${YELLOW}Policy Summary:${NC}"
echo "• default-deny-ingress: Blocks all incoming traffic"
echo "• allow-from-ingress: Allows traffic from ingress-nginx namespace"
echo "• allow-frontend-to-backend: Permits inter-tier communication"
echo "• allow-dns: Allows DNS queries"
echo "• allow-external-https: Permits outbound HTTPS"

echo -e "\n${YELLOW}To test policies:${NC}"
echo "kubectl run test-pod --rm -it --image=busybox:1.35 -n sample-app -- sh"
echo "  # Try: wget -O- sample-app:80"
