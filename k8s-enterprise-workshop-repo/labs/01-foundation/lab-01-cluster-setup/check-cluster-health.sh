#!/bin/bash

echo "=== Cluster Health Check ==="
echo ""

echo "1. Node Status:"
kubectl get nodes
echo ""

echo "2. System Pods:"
kubectl get pods -n kube-system
echo ""

echo "3. Component Status:"
kubectl get --raw='/readyz?verbose'
echo ""

echo "4. etcd Health:"
for i in {1..3}; do
  NODE="etcd-enterprise-ha-control-plane$([[ $i == 1 ]] && echo "" || echo "$i")"
  echo "Checking $NODE:"
  kubectl exec -n kube-system "$NODE" -- \
    etcdctl --endpoints=https://127.0.0.1:2379 \
    --cacert=/etc/kubernetes/pki/etcd/ca.crt \
    --cert=/etc/kubernetes/pki/etcd/server.crt \
    --key=/etc/kubernetes/pki/etcd/server.key \
    endpoint health 2>/dev/null || echo "Failed to check $NODE"
done
echo ""

echo "5. API Server Load Balancer:"
kubectl get endpoints kubernetes -n default
echo ""

echo "=== Health Check Complete ==="