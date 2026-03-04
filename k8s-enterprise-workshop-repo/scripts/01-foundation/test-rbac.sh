#!/bin/bash
set -euo pipefail

# Test RBAC permissions
NAMESPACE=${1:-"sample-app"}

echo "Testing RBAC permissions in namespace: ${NAMESPACE}"

# Apply RBAC resources
kubectl apply -f ../../resources/01-foundation/rbac-examples.yaml

# Test service account token
echo ""
echo "Getting CI/CD service account token..."
SA_SECRET=$(kubectl get sa cicd-deployer -n "${NAMESPACE}" -o jsonpath='{.secrets[0].name}')
if [ -z "$SA_SECRET" ]; then
  # For K8s 1.24+, create token manually
  TOKEN=$(kubectl create token cicd-deployer -n "${NAMESPACE}" --duration=1h)
else
  TOKEN=$(kubectl get secret "${SA_SECRET}" -n "${NAMESPACE}" -o jsonpath='{.data.token}' | base64 -d)
fi

echo "Token generated successfully"

# Test permissions
echo ""
echo "Testing CI/CD service account permissions:"
echo "  Can create deployments: $(kubectl auth can-i create deployments -n ${NAMESPACE} --as=system:serviceaccount:${NAMESPACE}:cicd-deployer)"
echo "  Can delete pods: $(kubectl auth can-i delete pods -n ${NAMESPACE} --as=system:serviceaccount:${NAMESPACE}:cicd-deployer)"
echo "  Can delete namespaces: $(kubectl auth can-i delete namespaces --as=system:serviceaccount:${NAMESPACE}:cicd-deployer)"

echo ""
echo "RBAC configuration complete!"
