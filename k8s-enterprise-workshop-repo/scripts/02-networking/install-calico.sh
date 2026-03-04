#!/bin/bash
set -euo pipefail

# Install Calico for network policies
echo "Installing Calico CNI for network policy support..."

# Install Calico operator
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.26.1/manifests/tigera-operator.yaml

# Install Calico custom resources
cat <<EOF | kubectl apply -f -
apiVersion: operator.tigera.io/v1
kind: Installation
metadata:
  name: default
spec:
  calicoNetwork:
    ipPools:
    - blockSize: 26
      cidr: 10.244.0.0/16
      encapsulation: VXLANCrossSubnet
      natOutgoing: Enabled
      nodeSelector: all()
  registry: quay.io/
  imagePullSecrets:
  - name: tigera-pull-secret
EOF

echo "Waiting for Calico to be ready..."
kubectl wait --for=condition=Available deployment/calico-kube-controllers -n calico-system --timeout=300s

echo "Calico installed successfully!"
echo ""
echo "Verify installation:"
echo "  kubectl get pods -n calico-system"
