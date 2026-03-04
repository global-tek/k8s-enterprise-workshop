#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Installing Nginx Ingress Controller ===${NC}"

# Add helm repo
echo -e "\n${YELLOW}Adding Nginx Ingress Helm repository...${NC}"
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

# Install ingress controller
echo -e "\n${YELLOW}Installing Nginx Ingress Controller...${NC}"
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --set controller.replicaCount=2 \
  --set controller.nodeSelector."kubernetes\.io/os"=linux \
  --set controller.admissionWebhooks.enabled=true \
  --set controller.metrics.enabled=true \
  --set controller.metrics.serviceMonitor.enabled=false \
  --set controller.service.type=LoadBalancer \
  --wait

# Wait for the controller to be ready
echo -e "\n${YELLOW}Waiting for Ingress Controller to be ready...${NC}"
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=120s

# Get LoadBalancer IP/hostname
echo -e "\n${GREEN}=== Ingress Controller Status ===${NC}"
kubectl get svc -n ingress-nginx

EXTERNAL_IP=""
while [ -z $EXTERNAL_IP ]; do
  echo -e "${YELLOW}Waiting for external IP...${NC}"
  EXTERNAL_IP=$(kubectl get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
  [ -z "$EXTERNAL_IP" ] && sleep 10
done

echo -e "\n${GREEN}✓ Nginx Ingress Controller installed!${NC}"
echo -e "External IP: ${YELLOW}$EXTERNAL_IP${NC}"

echo -e "\n${YELLOW}To use the ingress controller:${NC}"
echo "1. Update your /etc/hosts or DNS:"
echo "   $EXTERNAL_IP app.example.com"
echo "2. Apply an ingress resource:"
echo "   kubectl apply -f ../../resources/02-networking/ingress-examples.yaml"
