#!/bin/bash
set -euo pipefail

# Setup kind cluster for foundation module
# This script creates a multi-node cluster for testing

CLUSTER_NAME=${1:-"k8s-workshop"}
WORKER_NODES=${2:-3}

echo "Creating kind cluster: ${CLUSTER_NAME} with ${WORKER_NODES} worker nodes..."

cat <<EOF | kind create cluster --name="${CLUSTER_NAME}" --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  apiServerAddress: "0.0.0.0"
  apiServerPort: 6443
  podSubnet: "10.244.0.0/16"
  serviceSubnet: "10.96.0.0/12"
nodes:
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: InitConfiguration
    nodeRegistration:
      kubeletExtraArgs:
        node-labels: "node-role.kubernetes.io/control-plane="
  extraPortMappings:
  - containerPort: 80
    hostPort: 80
    protocol: TCP
  - containerPort: 443
    hostPort: 443
    protocol: TCP
  - containerPort: 30000
    hostPort: 30000
    protocol: TCP
$(for i in $(seq 1 ${WORKER_NODES}); do
  echo "- role: worker"
  echo "  kubeadmConfigPatches:"
  echo "  - |"
  echo "    kind: JoinConfiguration"
  echo "    nodeRegistration:"
  echo "      kubeletExtraArgs:"
  echo "        node-labels: \"node-role.kubernetes.io/worker=\""
done)
featureGates:
  PodSecurity: true
EOF

echo "Waiting for cluster to be ready..."
kubectl wait --for=condition=Ready nodes --all --timeout=300s

echo "Installing Metrics Server..."
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Patch metrics-server for kind
kubectl patch deployment metrics-server -n kube-system --type='json' \
  -p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--kubelet-insecure-tls"}]'

echo "Cluster ${CLUSTER_NAME} created successfully!"
echo "Nodes:"
kubectl get nodes
echo ""
echo "To delete this cluster, run: kind delete cluster --name ${CLUSTER_NAME}"
