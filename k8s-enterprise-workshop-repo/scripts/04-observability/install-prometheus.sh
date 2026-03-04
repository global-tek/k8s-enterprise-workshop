#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Installing Kube-Prometheus Stack ===${NC}"

# Add Helm repo
echo -e "\n${YELLOW}Adding Prometheus Community Helm repository...${NC}"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Create monitoring namespace
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

# Install kube-prometheus-stack
echo -e "\n${YELLOW}Installing kube-prometheus-stack...${NC}"
echo "This may take several minutes..."

helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --set prometheus.prometheusSpec.retention=30d \
  --set prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.resources.requests.storage=50Gi \
  --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false \
  --set prometheus.prometheusSpec.podMonitorSelectorNilUsesHelmValues=false \
  --set grafana.adminPassword=admin \
  --set grafana.persistence.enabled=true \
  --set grafana.persistence.size=10Gi \
  --set alertmanager.alertmanagerSpec.retention=120h \
  --wait \
  --timeout=10m

# Wait for all components
echo -e "\n${YELLOW}Waiting for all monitoring components to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=prometheus -n monitoring --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=grafana -n monitoring --timeout=300s
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=alertmanager -n monitoring --timeout=300s

# Apply custom Prometheus rules
echo -e "\n${YELLOW}Applying custom Prometheus rules...${NC}"
kubectl apply -f ../../resources/04-observability/prometheus-rules.yaml

# Show status
echo -e "\n${GREEN}=== Monitoring Stack Status ===${NC}"
kubectl get pods -n monitoring

echo -e "\n${GREEN}=== Services ===${NC}"
kubectl get svc -n monitoring

echo -e "\n${GREEN}✓ Kube-Prometheus Stack installed!${NC}"

# Get service URLs
GRAFANA_PORT=3000
PROMETHEUS_PORT=9090
ALERTMANAGER_PORT=9093

echo -e "\n${YELLOW}Access URLs (via port-forward):${NC}"
echo ""
echo "Grafana:"
echo "  kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana ${GRAFANA_PORT}:80"
echo "  URL: http://localhost:${GRAFANA_PORT}"
echo "  Username: admin"
echo "  Password: admin"
echo ""
echo "Prometheus:"
echo "  kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus ${PROMETHEUS_PORT}:9090"
echo "  URL: http://localhost:${PROMETHEUS_PORT}"
echo ""
echo "AlertManager:"
echo "  kubectl port-forward -n monitoring svc/kube-prometheus-stack-alertmanager ${ALERTMANAGER_PORT}:9093"
echo "  URL: http://localhost:${ALERTMANAGER_PORT}"

echo -e "\n${YELLOW}Grafana Dashboards:${NC}"
echo "Pre-installed dashboards available at Dashboards → Browse"
echo "- Kubernetes / Compute Resources / Cluster"
echo "- Kubernetes / Compute Resources / Namespace (Pods)"
echo "- Node Exporter / Nodes"
