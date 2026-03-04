#!/bin/bash
set -euo pipefail

# Test network policies
NAMESPACE=${1:-"sample-app"}

echo "Testing network policies in namespace: ${NAMESPACE}"

# Deploy test pods
echo "Deploying test pods..."
kubectl run frontend --image=nginx:alpine -n "${NAMESPACE}" --labels="tier=frontend"
kubectl run backend --image=nginx:alpine -n "${NAMESPACE}" --labels="tier=backend"
kubectl run database --image=nginx:alpine -n "${NAMESPACE}" --labels="tier=database"

echo "Waiting for pods to be ready..."
kubectl wait --for=condition=Ready pod/frontend -n "${NAMESPACE}" --timeout=60s
kubectl wait --for=condition=Ready pod/backend -n "${NAMESPACE}" --timeout=60s
kubectl wait --for=condition=Ready pod/database -n "${NAMESPACE}" --timeout=60s

# Apply network policies
echo ""
echo "Applying network policies..."
kubectl apply -f ../../resources/02-networking/network-policies.yaml

# Test connectivity
echo ""
echo "Testing connectivity (allow-frontend-to-backend policy):"
echo -n "  Frontend -> Backend: "
kubectl exec frontend -n "${NAMESPACE}" -- wget -qO- --timeout=2 backend:8080 > /dev/null 2>&1 && echo "✓ Allowed" || echo "✗ Denied"

echo -n "  Database -> Backend: "
kubectl exec database -n "${NAMESPACE}" -- wget -qO- --timeout=2 backend:8080 > /dev/null 2>&1 && echo "✗ Should be denied" || echo "✓ Correctly denied"

echo ""
echo "Checking network policies:"
kubectl get networkpolicies -n "${NAMESPACE}"

# Cleanup
echo ""
echo "To cleanup test pods, run:"
echo "  kubectl delete pod frontend backend database -n ${NAMESPACE}"
