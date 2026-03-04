#!/bin/bash
set -euo pipefail

# Install Vertical Pod Autoscaler
echo "Installing Vertical Pod Autoscaler..."

# Clone VPA repository
git clone https://github.com/kubernetes/autoscaler.git /tmp/autoscaler
cd /tmp/autoscaler/vertical-pod-autoscaler

# Install VPA
./hack/vpa-up.sh

# Wait for VPA components
kubectl wait --for=condition=Available deployment/vpa-admission-controller -n kube-system --timeout=300s
kubectl wait --for=condition=Available deployment/vpa-recommender -n kube-system --timeout=300s
kubectl wait --for=condition=Available deployment/vpa-updater -n kube-system --timeout=300s

# Cleanup
cd -
rm -rf /tmp/autoscaler

echo ""
echo "VPA installed successfully!"
echo ""
echo "Create a VPA:"
echo "  kubectl apply -f ../../resources/08-advanced-topics/custom-resource-examples.yaml"
echo ""
echo "View recommendations:"
echo "  kubectl describe vpa sample-app-vpa -n sample-app"
