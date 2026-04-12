# Lab 01: CNI and Network Policies with Calico

## Objective
Deploy Calico CNI, understand pod networking, and implement zero-trust network policies for secure pod communication.

## Duration
90-120 minutes

## Prerequisites
- Completed Module 01 Foundation
- Running KinD cluster (or recreate one)
- kubectl configured
- Basic understanding of network concepts

## Learning Outcomes
- Understand CNI plugin architecture
- Deploy and configure Calico
- Implement network policies for isolation
- Test and verify network segmentation
- Use Calico tools for troubleshooting

## Architecture

```
┌──────────────────────────────────────────────────────────┐
│                   Kubernetes Cluster                      │
│                                                           │
│  ┌─────────────┐  Network  ┌─────────────┐              │
│  │  Frontend   │  Policy   │   Backend   │              │
│  │  Namespace  │◄─────────►│  Namespace  │              │
│  │             │   Allow   │             │              │
│  │  ┌───────┐  │           │  ┌───────┐  │              │
│  │  │nginx:8│  │           │  │ api:80│  │              │
│  │  │   0   ├──┼──────────►│  └───────┘  │              │
│  │  └───────┘  │  Port 80  │      │      │              │
│  └─────────────┘           │      │      │              │
│                            │      ▼      │              │
│  ┌─────────────┐           │  ┌───────┐  │              │
│  │  Database   │  Deny All │  │postgres │              │
│  │  Namespace  │◄──────────┤  │ :5432 │  │              │
│  │             │  (Except  │  └───────┘  │              │
│  │             │   from    │      ▲      │              │
│  │             │  Backend) │      │      │              │
│  └─────────────┘           └──────┼──────┘              │
│                                   │                      │
│                            Allow  │                      │
│                            Port   │                      │
│                            5432   │                      │
└──────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Create a Fresh Cluster with Calico

> **What:** Create a Fresh Cluster with Calico.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


Since KinD uses kindnet by default, we'll create a cluster that disables the default CNI:

```bash
cat <<EOF > kind-calico-cluster.yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: calico-workshop
nodes:
- role: control-plane
- role: worker
- role: worker
- role: worker
networking:
  disableDefaultCNI: true  # Don't install kindnet
  podSubnet: "192.168.0.0/16"  # Calico default
EOF

kind create cluster --config kind-calico-cluster.yaml
```

**Verify nodes are NotReady** (no CNI yet):
```bash
kubectl get nodes
```

Expected output:
```
NAME                            STATUS     ROLES           AGE   VERSION
calico-workshop-control-plane   NotReady   control-plane   30s   v1.27.3
calico-workshop-worker          NotReady   <none>          10s   v1.27.3
calico-workshop-worker2         NotReady   <none>          10s   v1.27.3
calico-workshop-worker3         NotReady   <none>          10s   v1.27.3
```

### Step 2: Install Calico

> **What:** Install Calico.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


Install the Tigera Calico operator:

```bash
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/tigera-operator.yaml
```

Create the Calico installation custom resource:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: operator.tigera.io/v1
kind: Installation
metadata:
  name: default
spec:
  calicoNetwork:
    ipPools:
    - blockSize: 26
      cidr: 192.168.0.0/16
      encapsulation: VXLANCrossSubnet
      natOutgoing: Enabled
      nodeSelector: all()
  registry: quay.io/
EOF
```

**Watch Calico pods start:**
```bash
watch kubectl get pods -n calico-system
```

Wait until all pods are Running (2-3 minutes).

**Verify nodes are now Ready:**
```bash
kubectl get nodes
```

### Step 3: Install calicoctl CLI

> **What:** Install calicoctl CLI.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


```bash
# Download calicoctl
curl -L https://github.com/projectcalico/calico/releases/download/v3.27.0/calicoctl-linux-amd64 -o calicoctl
chmod +x calicoctl
sudo mv calicoctl /usr/local/bin/

# Verify
calicoctl version
```

Or use it as a kubectl plugin:
```bash
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/calicoctl.yaml
alias calicoctl="kubectl exec -i -n kube-system calicoctl -- /calicoctl"
```

### Step 4: Verify Pod Networking

> **What:** Verify Pod Networking.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


Deploy test pods:

```bash
kubectl create namespace net-test
kubectl run -n net-test pod-1 --image=nginx:alpine
kubectl run -n net-test pod-2 --image=nginx:alpine
kubectl run -n net-test pod-3 --image=busybox --command -- sleep 3600
```

Get pod IPs:
```bash
kubectl get pods -n net-test -o wide
```

Test pod-to-pod communication:
```bash
POD1_IP=$(kubectl get pod -n net-test pod-1 -o jsonpath='{.status.podIP}')
POD2_IP=$(kubectl get pod -n net-test pod-2 -o jsonpath='{.status.podIP}')

kubectl exec -n net-test pod-3 -- ping -c 3 $POD1_IP
kubectl exec -n net-test pod-3 -- ping -c 3 $POD2_IP
kubectl exec -n net-test pod-3 -- wget -qO- $POD1_IP:80 | head -3
```

✅ **All should succeed** - no policies yet!

### Step 5: Create Multi-Tier Application

> **What:** Create Multi-Tier Application.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


Create namespaces for a 3-tier app:

```bash
kubectl create namespace frontend
kubectl create namespace backend
kubectl create namespace database

# Label namespaces for policy selection
kubectl label namespace frontend tier=frontend
kubectl label namespace backend tier=backend
kubectl label namespace database tier=database
```

Deploy the tiers:

```bash
# Frontend
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: frontend
spec:
  replicas: 2
  selector:
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
        tier: frontend
    spec:
      containers:
      - name: nginx
        image: nginx:alpine
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  namespace: frontend
spec:
  selector:
    app: frontend
  ports:
  - port: 80
    targetPort: 80
EOF

# Backend API
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: backend
spec:
  replicas: 2
  selector:
    matchLabels:
      app: backend
  template:
    metadata:
      labels:
        app: backend
        tier: backend
    spec:
      containers:
      - name: api
        image: hashicorp/http-echo
        args:
        - "-text=Backend API Response"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: backend
  namespace: backend
spec:
  selector:
    app: backend
  ports:
  - port: 80
    targetPort: 8080
EOF

# Database
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: postgres
  namespace: database
spec:
  replicas: 1
  selector:
    matchLabels:
      app: postgres
  template:
    metadata:
      labels:
        app: postgres
        tier: database
    spec:
      containers:
      - name: postgres
        image: postgres:15-alpine
        env:
        - name: POSTGRES_PASSWORD
          value: workshop123
        ports:
        - containerPort: 5432
---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: database
spec:
  selector:
    app: postgres
  ports:
  - port: 5432
    targetPort: 5432
EOF
```

Wait for all pods:
```bash
kubectl wait --for=condition=ready pod --all -n frontend --timeout=120s
kubectl wait --for=condition=ready pod --all -n backend --timeout=120s
kubectl wait --for=condition=ready pod --all -n database --timeout=120s
```

### Step 6: Test Baseline Connectivity (Before Policies)

> **What:** Test Baseline Connectivity (Before Policies).
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


```bash
# Get a frontend pod
FRONTEND_POD=$(kubectl get pod -n frontend -l app=frontend -o jsonpath='{.items[0].metadata.name}')

# Test frontend -> backend (should work)
kubectl exec -n frontend $FRONTEND_POD -- wget -qO- backend.backend.svc.cluster.local

# Test frontend -> database (should work, but SHOULDN'T!)
kubectl exec -n frontend $FRONTEND_POD -- nc -zv postgres.database.svc.cluster.local 5432
```

⚠️ **Problem**: Frontend can reach the database directly!

### Step 7: Implement Default Deny Policy

> **What:** Implement Default Deny Policy.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


Create default deny policies for each namespace:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-all
  namespace: frontend
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-all
  namespace: backend
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-all
  namespace: database
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
EOF
```

**Test again** - everything should be blocked:
```bash
kubectl exec -n frontend $FRONTEND_POD -- timeout 5 wget -qO- backend.backend.svc.cluster.local || echo "BLOCKED ✓"
```

### Step 8: Allow DNS for All Namespaces

> **What:** Allow DNS for All Namespaces.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


Pods need DNS to resolve service names:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns
  namespace: frontend
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns
  namespace: backend
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns
  namespace: database
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
EOF
```

### Step 9: Allow Frontend -> Backend Communication

> **What:** Allow Frontend -> Backend Communication.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


```bash
cat <<EOF | kubectl apply -f -
# Allow frontend to egress to backend
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-frontend-to-backend
  namespace: frontend
spec:
  podSelector:
    matchLabels:
      app: frontend
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          tier: backend
    - podSelector:
        matchLabels:
          app: backend
    ports:
    - protocol: TCP
      port: 80
---
# Allow backend to receive from frontend
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-from-frontend
  namespace: backend
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          tier: frontend
    - podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 8080
EOF
```

**Test frontend -> backend:**
```bash
kubectl exec -n frontend $FRONTEND_POD -- wget -qO- backend.backend.svc.cluster.local && echo "✓ SUCCESS"
```

### Step 10: Allow Backend -> Database Communication

> **What:** Allow Backend -> Database Communication.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


```bash
cat <<EOF | kubectl apply -f -
# Allow backend to egress to database
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-backend-to-database
  namespace: backend
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          tier: database
    - podSelector:
        matchLabels:
          app: postgres
    ports:
    - protocol: TCP
      port: 5432
---
# Allow database to receive from backend only
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-from-backend
  namespace: database
spec:
  podSelector:
    matchLabels:
      app: postgres
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          tier: backend
    - podSelector:
        matchLabels:
          app: backend
    ports:
    - protocol: TCP
      port: 5432
EOF
```

### Step 11: Verify Segmentation

> **What:** Verify Segmentation.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


```bash
BACKEND_POD=$(kubectl get pod -n backend -l app=backend -o jsonpath='{.items[0].metadata.name}')

# Backend -> Database (should work)
kubectl exec -n backend $BACKEND_POD -- nc -zv postgres.database.svc.cluster.local 5432 && echo "✓ SUCCESS"

# Frontend -> Database (should be BLOCKED)
kubectl exec -n frontend $FRONTEND_POD -- timeout 5 nc -zv postgres.database.svc.cluster.local 5432 || echo "✓ BLOCKED AS EXPECTED"
```

### Step 12: Monitor with Calico

> **What:** Monitor with Calico.
> **Why:** This establishes pod networking and policy enforcement before you isolate traffic between tiers.


View network policies:
```bash
calicoctl get networkpolicy --all-namespaces -o wide
```

View policy endpoints:
```bash
calicoctl get workloadendpoint --all-namespaces
```

View IP pools:
```bash
calicoctl get ippool -o wide
```

View BGP peers (if applicable):
```bash
calicoctl node status
```

## Verification Checklist

- [ ] Calico pods all running
- [ ] Nodes in Ready state  
- [ ] Pod-to-pod communication works
- [ ] Default deny policies block all traffic
- [ ] DNS resolution works after DNS policy
- [ ] Frontend can reach backend
- [ ] Backend can reach database
- [ ] Frontend CANNOT reach database
- [ ] calicoctl commands work

## Troubleshooting

**Nodes stuck in NotReady:**
- Check calico-system pods: `kubectl get pods -n calico-system`
- Check logs: `kubectl logs -n calico-system -l k8s-app=calico-node`

**Policies not working:**
- Verify labels: `kubectl get pod --show-labels -n <namespace>`
- Check policy: `kubectl describe networkpolicy -n <namespace>`
- Use calicoctl: `calicoctl get networkpolicy -n <namespace> -o yaml`

**DNS not resolving:**
- Check kube-system label: `kubectl get ns kube-system --show-labels`
- Verify CoreDNS pods: `kubectl get pods -n kube-system -l k8s-app=kube-dns`

## Cleanup

```bash
kind delete cluster --name calico-workshop
```

## Key Takeaways

1. **CNI plugins** enable pod networking across nodes
2. **Default deny** is the foundation of zero-trust networking
3. **Network policies** are namespace-scoped
4. **DNS must be explicitly allowed** in egress rules
5. **Both ingress AND egress** policies may be needed
6. **Label selectors** determine policy targets
7. **Calico** provides visualization and debugging tools

## Next Steps

- **[Lab 02: Ingress Controllers](../lab-02-ingress/)** - Expose applications with NGINX Ingress
- Study Calico documentation for advanced features (BGP, global policies)
- Explore Cilium for eBPF-based networking

## Additional Resources

- [Calico Documentation](https://docs.tigera.io/calico/latest/about/)
- [Network Policy Recipes](https://github.com/ahmetb/kubernetes-network-policy-recipes)
- [Network Policy Editor](https://editor.networkpolicy.io/)
