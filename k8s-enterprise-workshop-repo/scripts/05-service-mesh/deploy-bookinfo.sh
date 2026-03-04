#!/bin/bash
set -euo pipefail

# Deploy sample BookInfo application
NAMESPACE=${1:-"default"}

echo "Deploying BookInfo application to namespace: ${NAMESPACE}"

# Ensure namespace has sidecar injection enabled
kubectl label namespace "${NAMESPACE}" istio-injection=enabled --overwrite

# Deploy BookInfo
kubectl apply -n "${NAMESPACE}" -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/bookinfo/platform/kube/bookinfo.yaml

# Deploy Gateway and VirtualService
kubectl apply -n "${NAMESPACE}" -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/bookinfo/networking/bookinfo-gateway.yaml

# Deploy DestinationRules
kubectl apply -n "${NAMESPACE}" -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/bookinfo/networking/destination-rule-all.yaml

echo "Waiting for BookInfo to be ready..."
kubectl wait --for=condition=Available deployment/productpage-v1 -n "${NAMESPACE}" --timeout=300s
kubectl wait --for=condition=Available deployment/details-v1 -n "${NAMESPACE}" --timeout=300s
kubectl wait --for=condition=Available deployment/ratings-v1 -n "${NAMESPACE}" --timeout=300s
kubectl wait --for=condition=Available deployment/reviews-v1 -n "${NAMESPACE}" --timeout=300s

# Get ingress gateway URL
export INGRESS_HOST=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
export INGRESS_PORT=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.spec.ports[?(@.name=="http2")].port}')
export GATEWAY_URL=$INGRESS_HOST:$INGRESS_PORT

echo ""
echo "BookInfo application deployed successfully!"
echo ""
echo "Access the application at:"
echo "  http://${GATEWAY_URL}/productpage"
echo ""
echo "Or use port-forward:"
echo "  kubectl port-forward -n istio-system svc/istio-ingressgateway 8080:80"
echo "  http://localhost:8080/productpage"
