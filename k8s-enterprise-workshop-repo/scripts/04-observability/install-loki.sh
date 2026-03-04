#!/bin/bash
set -euo pipefail

# Install Loki stack for logging
echo "Installing Loki stack..."

helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

helm install loki grafana/loki-stack \
  --namespace monitoring \
  --create-namespace \
  --set loki.persistence.enabled=true \
  --set loki.persistence.size=10Gi \
  --set promtail.enabled=true \
  --set grafana.enabled=false

echo "Waiting for Loki to be ready..."
kubectl wait --for=condition=Ready pod -l app=loki -n monitoring --timeout=300s

# Add Loki datasource to Grafana
echo "Adding Loki datasource to Grafana..."
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: grafana-loki-datasource
  namespace: monitoring
  labels:
    grafana_datasource: "1"
data:
  loki-datasource.yaml: |
    apiVersion: 1
    datasources:
    - name: Loki
      type: loki
      access: proxy
      url: http://loki:3100
      isDefault: false
      editable: true
EOF

# Restart Grafana to pick up new datasource
kubectl rollout restart deployment/kube-prometheus-stack-grafana -n monitoring

echo ""
echo "Loki stack installed successfully!"
echo ""
echo "Query logs from Grafana or using LogCLI:"
echo "  kubectl port-forward -n monitoring svc/loki 3100:3100"
echo "  curl -G -s 'http://localhost:3100/loki/api/v1/query_range' --data-urlencode 'query={namespace=\"sample-app\"}'"
