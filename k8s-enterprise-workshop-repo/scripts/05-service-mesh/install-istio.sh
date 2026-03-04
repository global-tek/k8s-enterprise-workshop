#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Installing Istio Service Mesh ===${NC}"

# Download istioctl if not present
if ! command -v istioctl &> /dev/null; then
    echo -e "${YELLOW}Installing istioctl...${NC}"
    curl -L https://istio.io/downloadIstio | ISTIO_VERSION=1.20.0 sh -
    cd istio-1.20.0
    export PATH=$PWD/bin:$PATH
    cd ..
fi

# Install Istio with demo profile
echo -e "\n${YELLOW}Installing Istio with demo profile...${NC}"
istioctl install --set profile=demo -y

# Wait for Istio components
echo -e "\n${YELLOW}Waiting for Istio components to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=istiod -n istio-system --timeout=300s
kubectl wait --for=condition=ready pod -l app=istio-ingressgateway -n istio-system --timeout=300s

# Enable automatic sidecar injection for sample-app namespace
if kubectl get namespace sample-app &> /dev/null; then
    echo -e "\n${YELLOW}Enabling automatic sidecar injection for sample-app namespace...${NC}"
    kubectl label namespace sample-app istio-injection=enabled --overwrite
else
    echo -e "\n${YELLOW}Creating sample-app namespace with sidecar injection...${NC}"
    kubectl create namespace sample-app
    kubectl label namespace sample-app istio-injection=enabled
fi

# Install Kiali for service mesh visualization
echo -e "\n${YELLOW}Installing Kiali dashboard...${NC}"
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/kiali.yaml

# Install Jaeger for tracing
echo -e "\n${YELLOW}Installing Jaeger for distributed tracing...${NC}"
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/jaeger.yaml

# Wait for addons
sleep 10
kubectl wait --for=condition=ready pod -l app=kiali -n istio-system --timeout=120s 2>/dev/null || true
kubectl wait --for=condition=ready pod -l app=jaeger -n istio-system --timeout=120s 2>/dev/null || true

# Show Istio status
echo -e "\n${GREEN}=== Istio Installation Status ===${NC}"
kubectl get pods -n istio-system

echo -e "\n${GREEN}=== Istio Gateways ===${NC}"
kubectl get svc -n istio-system

echo -e "\n${GREEN}✓ Istio installed successfully!${NC}"

# Get ingress gateway external IP
INGRESS_HOST=$(kubectl -n istio-system get service istio-ingressgateway -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
INGRESS_PORT=$(kubectl -n istio-system get service istio-ingressgateway -o jsonpath='{.spec.ports[?(@.name=="http2")].port}')

echo -e "\n${YELLOW}Istio Ingress Gateway:${NC}"
if [ -z "$INGRESS_HOST" ]; then
    echo "  Waiting for external IP..."
else
    echo "  Host: ${INGRESS_HOST}"
    echo "  Port: ${INGRESS_PORT}"
fi

echo -e "\n${YELLOW}Access Dashboards (via port-forward):${NC}"
echo ""
echo "Kiali (Service Mesh Dashboard):"
echo "  kubectl port-forward -n istio-system svc/kiali 20001:20001"
echo "  URL: http://localhost:20001"
echo ""
echo "Jaeger (Distributed Tracing):"
echo "  kubectl port-forward -n istio-system svc/tracing 16686:16686"
echo "  URL: http://localhost:16686"

echo -e "\n${YELLOW}Next Steps:${NC}"
echo "1. Deploy an application to the sample-app namespace"
echo "2. Pods will automatically get Istio sidecar injected"
echo "3. Apply VirtualService and DestinationRule resources"
echo "4. View traffic in Kiali dashboard"

echo -e "\n${YELLOW}Verify sidecar injection:${NC}"
echo "  kubectl get pods -n sample-app"
echo "  (Should show 2/2 containers - app + istio-proxy)"
