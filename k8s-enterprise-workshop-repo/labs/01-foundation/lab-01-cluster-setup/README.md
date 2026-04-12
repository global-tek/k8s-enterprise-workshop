# Lab 01: High Availability Cluster Setup

## Objective
Deploy a production-like, highly available Kubernetes cluster using KinD with multiple control plane nodes and worker nodes.

## Duration
60-90 minutes

## Prerequisites
- Docker or Podman installed
- kubectl installed
- KinD installed
- 8GB RAM available
- Linux host tuned for KinD multi-node clusters (inotify limits)
- Basic understanding of Kubernetes architecture

## Learning Outcomes
- Understand HA cluster topology
- Configure multi-control-plane clusters
- Verify cluster health and redundancy
- Test failover scenarios

## Architecture

```
┌─────────────────────────────────────────────────────┐
│              Load Balancer (KinD)                   │
│                   :6443                             │
└──────────────┬──────────────┬──────────────────────┘
               │              │              
    ┌──────────▼───┐  ┌───────▼──────┐  ┌──────────────┐
    │ Control      │  │ Control      │  │ Control      │
    │ Plane 1      │  │ Plane 2      │  │ Plane 3      │
    │              │  │              │  │              │
    │ - API Server │  │ - API Server │  │ - API Server │
    │ - Scheduler  │  │ - Scheduler  │  │ - Scheduler  │
    │ - Controller │  │ - Controller │  │ - Controller │
    │ - etcd       │  │ - etcd       │  │ - etcd       │
    └──────────────┘  └──────────────┘  └──────────────┘
    
    ┌─────────────┐  ┌─────────────┐  ┌─────────────┐
    │  Worker 1   │  │  Worker 2   │  │  Worker 3   │
    │             │  │             │  │             │
    │  - kubelet  │  │  - kubelet  │  │  - kubelet  │
    │  - pods     │  │  - pods     │  │  - pods     │
    └─────────────┘  └─────────────┘  └─────────────┘
```

## Step-by-Step Instructions

### Step 1: Create the Cluster Configuration

> **What:** Create the Cluster Configuration.
> **Why:** This establishes a stable HA cluster baseline so the rest of the workshop can assume control planes and workers are healthy.


Create a file named `ha-cluster-config-full.yaml`:

```yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: enterprise-ha
nodes:
# Control plane 1 (handles the HostPath mount for audit logs)
- role: control-plane
  extraMounts:
  - hostPath: /tmp/kind-audit
    containerPath: /var/log/kubernetes

# Control planes 2 & 3 (No node-specific patches needed, they inherit the global ones)
- role: control-plane
- role: control-plane

# Worker nodes
- role: worker
  labels:
    workload-type: general
- role: worker
  labels:
    workload-type: general
- role: worker
  labels:
    workload-type: general

networking:
  podSubnet: "10.244.0.0/16"
  serviceSubnet: "10.96.0.0/12"
  disableDefaultCNI: false

# Global Kubeadm Patches applied to the cluster
kubeadmConfigPatches:
- |
  kind: ClusterConfiguration
  etcd:
    local:
      dataDir: /var/lib/etcd
      extraArgs:
        quota-backend-bytes: "8589934592"  # 8GB
        auto-compaction-retention: "8"
  apiServer:
    extraArgs:
      enable-admission-plugins: NodeRestriction,LimitRanger,ResourceQuota
      audit-log-path: /var/log/kubernetes/audit.log
      audit-log-maxage: "30"
      audit-log-maxbackup: "10"
      audit-log-maxsize: "100"
  controllerManager:
    extraArgs:
      node-monitor-period: "2s"
      node-monitor-grace-period: "16s"
      # pod-eviction-timeout: "30s"
```

**Configuration Explained**:
- **3 Control Plane Nodes**: Provides HA for API server, scheduler, and controller manager
- **Stacked etcd**: etcd runs on control plane nodes (simpler but less isolated)
- **3 Worker Nodes**: Ensures workload distribution
- **etcd Tuning**: Increased quota and auto-compaction for production-like setup
- **etcd Election Settings**: Increased heartbeat-interval (200ms) and election-timeout (2000ms) to prevent leader election failures in resource-constrained environments
- **Admission Plugins**: Security and resource management controls
- **Audit Logging**: Track API requests for security and compliance

### Step 2: Create the Cluster

> **What:** Create the Cluster.
> **Why:** This establishes a stable HA cluster baseline so the rest of the workshop can assume control planes and workers are healthy.


Before creating the cluster, verify host limits (Linux):

```bash
# Recommended minimums for 6-node KinD clusters
cat /proc/sys/fs/inotify/max_user_instances
cat /proc/sys/fs/inotify/max_user_watches

# If max_user_instances is below 1024, apply once:
sudo tee /etc/sysctl.d/99-kind-inotify.conf >/dev/null <<'EOF'
fs.inotify.max_user_instances=1024
fs.inotify.max_user_watches=524288
EOF
sudo sysctl --system
```

Expected minimum values:
- `fs.inotify.max_user_instances >= 1024`
- `fs.inotify.max_user_watches >= 524288`

```bash
# Create the HA cluster
kind create cluster --config ha-cluster-config-full.yaml

# Verify cluster creation
kubectl cluster-info --context kind-enterprise-ha

# Check nodes
kubectl get nodes -o wide
```

Expected output:
```
NAME                        STATUS   ROLES           AGE   VERSION
enterprise-ha-control-plane    Ready    control-plane   2m    v1.28.0
enterprise-ha-control-plane2   Ready    control-plane   2m    v1.28.0
enterprise-ha-control-plane3   Ready    control-plane   2m    v1.28.0
enterprise-ha-worker           Ready    <none>          2m    v1.28.0
enterprise-ha-worker2          Ready    <none>          2m    v1.28.0
enterprise-ha-worker3          Ready    <none>          2m    v1.28.0
```

### Step 3: Verify Control Plane Components

> **What:** Verify Control Plane Components.
> **Why:** This establishes a stable HA cluster baseline so the rest of the workshop can assume control planes and workers are healthy.


```bash
# Check control plane pods
kubectl get pods -n kube-system -o wide | grep -E '(etcd|kube-apiserver|kube-scheduler|kube-controller)'

# Verify etcd cluster health
kubectl exec -n kube-system etcd-enterprise-ha-control-plane -- \
  etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  endpoint health

# Check etcd members
kubectl exec -n kube-system etcd-enterprise-ha-control-plane -- \
  etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  member list
```

### Step 4: Test High Availability

> **What:** Test High Availability.
> **Why:** This establishes a stable HA cluster baseline so the rest of the workshop can assume control planes and workers are healthy.


#### Test 1: API Server Failover

```bash
# Deploy a test workload
kubectl create deployment nginx --image=nginx:alpine --replicas=3

# Get API server endpoints
kubectl get endpoints kubernetes -n default

# Simulate control plane failure by stopping one control plane node
docker stop enterprise-ha-control-plane

# Verify cluster still functions
kubectl get pods
kubectl scale deployment nginx --replicas=5

# Verify scaling worked despite one control plane being down
kubectl get deployment nginx

# Restart the control plane node
docker start enterprise-ha-control-plane

# Wait for it to rejoin
kubectl get nodes -w
```

#### Test 2: Workload Distribution

> **What:** Use pod anti-affinity to tell the scheduler not to place matching `distributed-app` pods on the same node.
> **Why:** Spreading replicas across nodes improves availability and reduces the blast radius of a single node failure.

```bash
# Check pod distribution across workers
kubectl get pods -o wide

# Create deployment with anti-affinity
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: distributed-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: distributed-app
  template:
    metadata:
      labels:
        app: distributed-app
    spec:
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - distributed-app
            topologyKey: kubernetes.io/hostname
      containers:
      - name: nginx
        image: nginx:alpine
        resources:
          requests:
            cpu: 100m
            memory: 64Mi
          limits:
            cpu: 200m
            memory: 128Mi
EOF

# Verify pods are on different nodes
# With `topologyKey: kubernetes.io/hostname`, each replica should land on a different worker when possible.
kubectl get pods -l app=distributed-app -o wide
```

### Step 5: Configure kubectl Context

> **What:** Configure kubectl Context.
> **Why:** This establishes a stable HA cluster baseline so the rest of the workshop can assume control planes and workers are healthy.


```bash
# View current context
kubectl config current-context

# View all contexts
kubectl config get-contexts

# Rename context for easier reference
kubectl config rename-context kind-enterprise-ha enterprise-ha

# Set namespace preference
kubectl config set-context enterprise-ha --namespace=default
```

### Step 6: Install Essential Add-ons

> **What:** Install Essential Add-ons.
> **Why:** This establishes a stable HA cluster baseline so the rest of the workshop can assume control planes and workers are healthy.


```bash
# Install metrics-server for resource monitoring
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Patch metrics-server for KinD (insecure TLS)
kubectl patch deployment metrics-server -n kube-system --type='json' \
  -p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--kubelet-insecure-tls"}]'

# Wait for metrics-server
kubectl wait --for=condition=available --timeout=300s deployment/metrics-server -n kube-system

# Test metrics
kubectl top nodes
kubectl top pods -A
```

### Step 7: Verify Cluster Health

> **What:** Verify Cluster Health.
> **Why:** This establishes a stable HA cluster baseline so the rest of the workshop can assume control planes and workers are healthy.


Create a health check script `check-cluster-health.sh`:

```bash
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
```

```bash
chmod +x check-cluster-health.sh
./check-cluster-health.sh
```

## Validation

Verify your cluster meets these criteria:

- [ ] All 6 nodes (3 control plane, 3 workers) are in Ready state
- [ ] etcd cluster has 3 members and is healthy
- [ ] API server endpoints show all 3 control planes
- [ ] Test deployment scales successfully
- [ ] Pods distribute across worker nodes with anti-affinity
- [ ] Cluster survives control plane node failure
- [ ] metrics-server provides node and pod metrics

## Cleanup

```bash
# Delete test deployments
kubectl delete deployment nginx distributed-app

# Delete the cluster (when done with all labs)
# kind delete cluster --name enterprise-ha
```

## Troubleshooting

### Issue: Only control-plane nodes appear (workers missing)
Symptom:
- `kind create cluster` reports successful worker join
- `kubectl get nodes` shows only 3 control-plane nodes

Likely cause:
- Worker kubelets fail to start due to low inotify/file descriptor watcher limits.

Diagnosis:
```bash
# Confirm worker containers exist
kind get nodes --name enterprise-ha

# Check kubelet errors on a worker
docker exec enterprise-ha-worker journalctl -u kubelet -n 120 | grep -Ei 'too many open files|inotify|cAdvisor'

# Check host limits
cat /proc/sys/fs/inotify/max_user_instances
cat /proc/sys/fs/inotify/max_user_watches
```

Fix:
```bash
sudo tee /etc/sysctl.d/99-kind-inotify.conf >/dev/null <<'EOF'
fs.inotify.max_user_instances=1024
fs.inotify.max_user_watches=524288
EOF
sudo sysctl --system

# Recreate cluster after applying limits
kind delete cluster --name enterprise-ha
kind create cluster --config ha-cluster-config-full.yaml
kubectl get nodes -o wide
```

### Issue: Nodes not reaching Ready state
```bash
# Check node conditions
kubectl describe node <node-name>

# Check kubelet logs
docker exec <node-name> journalctl -u kubelet -n 100
```

### Issue: etcd health check fails
```bash
# Check etcd pod logs
kubectl logs -n kube-system etcd-<control-plane-name>

# Verify certificates
kubectl exec -n kube-system etcd-<control-plane-name> -- ls -la /etc/kubernetes/pki/etcd/
```

### Issue: etcd leader election fails during cluster creation
```bash
# This typically happens due to timing issues in multi-control-plane setups
# Solution 1: Increase election and heartbeat timeouts (already configured above)

# Solution 2: Delete and recreate cluster with proper timeouts
kind delete cluster --name enterprise-ha
kind create cluster --config ha-cluster-config.yaml

# Solution 3: Check Docker resources
docker stats  # Ensure sufficient CPU/memory

# Solution 4: Verify etcd logs during creation
docker logs enterprise-ha-control-plane 2>&1 | grep -i etcd

# Check etcd election timeout settings
kubectl exec -n kube-system etcd-enterprise-ha-control-plane -- \
  etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  endpoint status -w table
```

### Issue: Pods not distributing
```bash
# Check scheduler logs
kubectl logs -n kube-system kube-scheduler-<control-plane-name>

# Describe pod to see scheduling events
kubectl describe pod <pod-name>
```

## Key Takeaways

1. **HA requires odd number of control planes** (3, 5) for quorum
2. **Stacked etcd is simpler** but external etcd provides better isolation
3. **Load balancer distributes API requests** across control planes
4. **Test failover scenarios** regularly in production
5. **Anti-affinity ensures** workload distribution
6. **Monitor etcd health** - it's the single source of truth

## Additional Challenges

Try these advanced exercises:

1. **Simulate etcd disaster**: Stop 2 of 3 control planes and observe behavior
2. **Add a 4th worker node**: Modify config and recreate cluster
3. **Enable audit logging analysis**: Parse audit logs for API patterns
4. **Benchmark API server**: Use `kubectl` with `--v=9` to see request latency
5. **Create custom health checks**: Write scripts to monitor cluster vitals

## Next Lab

Proceed to **[Lab 02: Deploy Sample Application](../lab-02-deploy-app)** to learn about ConfigMaps, Secrets, Services, and Horizontal Pod Autoscaling.

---

**Questions?** Review the [module documentation](../../docs/01-foundation/README.md) or consult the [troubleshooting guide](../../docs/TROUBLESHOOTING.md).
