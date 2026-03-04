#!/bin/bash
set -euo pipefail

# Install KEDA for event-driven autoscaling
echo "Installing KEDA..."

helm repo add kedacore https://kedacore.github.io/charts
helm repo update

helm install keda kedacore/keda \
  --namespace keda \
  --create-namespace \
  --set operator.replicaCount=2

echo "Waiting for KEDA to be ready..."
kubectl wait --for=condition=Available deployment/keda-operator -n keda --timeout=300s

echo ""
echo "KEDA installed successfully!"
echo ""
echo "Create a ScaledObject:"
echo "  kubectl apply -f ../../resources/08-advanced-topics/custom-resource-examples.yaml"
