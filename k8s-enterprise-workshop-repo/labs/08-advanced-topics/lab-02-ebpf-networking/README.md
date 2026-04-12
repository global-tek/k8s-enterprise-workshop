# Lab 02: Advanced Networking with eBPF and Cilium

## Lab Overview

Explore eBPF-based networking with Cilium for high-performance networking, advanced network policies, transparent encryption, and deep observability. Learn to leverage eBPF for service mesh capabilities without sidecars.

## Lab Objectives

- Install and configure Cilium
- Implement eBPF-based network policies
- Enable transparent encryption with WireGuard
- Use Hubble for network observability
- Implement Layer 7 policies
- Configure service mesh features
- Monitor network performance

## Prerequisites

- Kubernetes cluster (v1.27+) with kernel 5.10+
- kubectl configured
- Helm 3.x
- Admin access to cluster nodes

## Duration

90-120 minutes

## Lab Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│                     eBPF-Powered Kubernetes Cluster                   │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Application Layer                                              │  │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐       │  │
│  │  │  Frontend│  │  Backend │  │ Database │  │   API    │       │  │
│  │  │   Pods   │  │   Pods   │  │   Pods   │  │   Pods   │       │  │
│  │  └─────┬────┘  └─────┬────┘  └─────┬────┘  └─────┬────┘       │  │
│  └────────┼─────────────┼─────────────┼─────────────┼────────────┘  │
│           │             │             │             │                │
│  ┌────────┼─────────────┼─────────────┼─────────────┼────────────┐  │
│  │ Cilium│eBPF Layer   │             │             │             │  │
│  │  ┌────▼─────────────▼─────────────▼─────────────▼─────────┐  │  │
│  │  │  eBPF Programs in Kernel                                │  │  │
│  │  │  ┌──────────┬──────────┬──────────┬─────────────────┐  │  │  │
│  │  │  │L3/L4     │L7 Proxy  │Encryption│ Observability   │  │  │  │
│  │  │  │Policies  │(Envoy)   │(WireGuard│ (Hubble)        │  │  │  │
│  │  │  └──────────┴──────────┴──────────┴─────────────────┘  │  │  │
│  │  └─────────────────────────────────────────────────────────┘  │  │
│  │                                                                │  │
│  │  ┌──────────────────────────────────────────────────────────┐ │  │
│  │  │  Cilium Agent (DaemonSet on each node)                   │ │  │
│  │  │  - Load eBPF programs                                    │ │  │
│  │  │  - Identity management                                   │ │  │
│  │  │  - Policy enforcement                                    │ │  │
│  │  │  - Hubble observability                                  │ │  │
│  │  └──────────────────────────────────────────────────────────┘ │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Hubble Relay & UI                                             │  │
│  │  - Network flow visibility                                     │  │
│  │  - Service dependency mapping                                  │  │
│  │  - DNS monitoring                                              │  │
│  │  - HTTP/gRPC metrics                                           │  │
│  └────────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────┘

Benefits of eBPF:
- No iptables overhead
- In-kernel packet processing
- Zero-trust security
- Service mesh without sidecars
- Deep network observability
```

## Setup

### Step 1: Install Cilium

> **What:** Install Cilium.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Add Cilium Helm repository
helm repo add cilium https://helm.cilium.io/
helm repo update

# Install Cilium with eBPF features
helm install cilium cilium/cilium \
  --version 1.14.5 \
  --namespace kube-system \
  --set kubeProxyReplacement=strict \
  --set k8sServiceHost=YOUR_API_SERVER_IP \
  --set k8sServicePort=6443 \
  --set encryption.enabled=true \
  --set encryption.type=wireguard \
  --set hubble.relay.enabled=true \
  --set hubble.ui.enabled=true \
  --set prometheus.enabled=true \
  --set operator.prometheus.enabled=true

# Wait for Cilium to be ready
cilium status --wait

# Verify installation
kubectl get pods -n kube-system -l k8s-app=cilium
```

### Step 2: Install Cilium CLI

> **What:** Install Cilium CLI.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Install Cilium CLI
CILIUM_CLI_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/cilium-cli/master/stable.txt)
CLI_ARCH=amd64
if [ "$(uname -m)" = "arm64" ]; then CLI_ARCH=arm64; fi
curl -L --fail --remote-name-all https://github.com/cilium/cilium-cli/releases/download/${CILIUM_CLI_VERSION}/cilium-darwin-${CLI_ARCH}.tar.gz{,.sha256sum}
shasum -a 256 -c cilium-darwin-${CLI_ARCH}.tar.gz.sha256sum
sudo tar xzvfC cilium-darwin-${CLI_ARCH}.tar.gz /usr/local/bin
rm cilium-darwin-${CLI_ARCH}.tar.gz{,.sha256sum}

# Verify 
cilium version

# Run connectivity test
cilium connectivity test
```

## Network Policies

### Step 3: Layer 3/4 Network Policies

> **What:** Layer 3/4 Network Policies.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Deploy test applications
kubectl create namespace demo
kubectl label namespace demo env=demo

# Frontend application
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: demo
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
        image: nginx:latest
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  namespace: demo
spec:
  selector:
    app: frontend
  ports:
  - port: 80
EOF

# Backend application
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: demo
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
      - name: app
        image: hashicorp/http-echo:latest
        args:
        - -text=backend
        ports:
        - containerPort: 5678
---
apiVersion: v1
kind: Service
metadata:
  name: backend
  namespace: demo
spec:
  selector:
    app: backend
  ports:
  - port: 80
    targetPort: 5678
EOF

# Database
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: database
  namespace: demo
spec:
  serviceName: database
  replicas: 1
  selector:
    matchLabels:
      app: database
  template:
    metadata:
      labels:
        app: database
        tier: database
    spec:
      containers:
      - name: postgres
        image: postgres:15
        ports:
        - containerPort: 5432
        env:
        - name: POSTGRES_PASSWORD
          value: secretpassword
---
apiVersion: v1
kind: Service
metadata:
  name: database
  namespace: demo
spec:
  selector:
    app: database
  ports:
  - port: 5432
  clusterIP: None
EOF

# Create Cilium Network Policy
kubectl apply -f - <<EOF
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: backend-policy
  namespace: demo
spec:
  endpointSelector:
    matchLabels:
      app: backend
  ingress:
  - fromEndpoints:
    - matchLabels:
        app: frontend
    toPorts:
    - ports:
      - port: "5678"
        protocol: TCP
  egress:
  - toEndpoints:
    - matchLabels:
        app: database
    toPorts:
    - ports:
      - port: "5432"
        protocol: TCP
  - toFQDNs:
    - matchPattern: "*.amazonaws.com"
  - toEntities:
    - kube-dns
EOF

# Test connectivity
kubectl run -it --rm test --image=busybox -n demo -- sh
# From test pod:
wget -O- http://frontend  # Should work
wget -O- http://backend   # Should be denied (policy blocks)
```

### Step 4: Layer 7 Network Policies

> **What:** Layer 7 Network Policies.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Enable Layer 7 policy enforcement
kubectl apply -f - <<EOF
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: api-l7-policy
  namespace: demo
spec:
  endpointSelector:
    matchLabels:
      app: backend
  ingress:
  - fromEndpoints:
    - matchLabels:
        app: frontend
    toPorts:
    - ports:
      - port: "5678"
        protocol: TCP
      rules:
        http:
        - method: "GET"
          path: "/api/.*"
  - fromEndpoints:
    - matchLabels:
        app: admin
    toPorts:
    - ports:
      - port: "5678"
        protocol: TCP
      rules:
        http:
        - method: "POST|PUT|DELETE"
          path: "/api/.*"
EOF

# Test L7 policy
kubectl run -it --rm frontend-test \
  --image=curlimages/curl \
  --labels="app=frontend" \
  -n demo -- sh

# Inside pod:
curl http://backend/api/users        # Allowed (GET)
curl -X POST http://backend/api/users  # Denied (POST from frontend)
```

## Encryption

### Step 5: Enable WireGuard Encryption

> **What:** Enable WireGuard Encryption.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# WireGuard encryption already enabled during installation
# Verify WireGuard is working
cilium status | grep Encryption
# Should show: Encryption: Wireguard

# Check WireGuard interfaces on nodes
kubectl exec -n kube-system ds/cilium -- cilium encrypt status
# Should show WireGuard keys and peer information

# Monitor encrypted traffic
kubectl exec -n kube-system ds/cilium -- \
  cilium monitor --type trace | grep -i encrypt
```

## Observability with Hubble

### Step 6: Access Hubble UI

> **What:** Access Hubble UI.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Port-forward Hubble UI
cilium hubble ui

# Or manually:
kubectl port-forward -n kube-system svc/hubble-ui 12000:80

# Access UI at http://localhost:12000

# Install Hubble CLI
export HUBBLE_VERSION=$(curl -s https://raw.githubusercontent.com/cilium/hubble/master/stable.txt)
HUBBLE_ARCH=amd64
if [ "$(uname -m)" = "arm64" ]; then HUBBLE_ARCH=arm64; fi
curl -L --fail --remote-name-all \
  https://github.com/cilium/hubble/releases/download/$HUBBLE_VERSION/hubble-darwin-${HUBBLE_ARCH}.tar.gz{,.sha256sum}
shasum -a 256 -c hubble-darwin-${HUBBLE_ARCH}.tar.gz.sha256sum
sudo tar xzvfC hubble-darwin-${HUBBLE_ARCH}.tar.gz /usr/local/bin
rm hubble-darwin-${HUBBLE_ARCH}.tar.gz{,.sha256sum}

# Enable Hubble port forward
cilium hubble port-forward &

# View network flows
hubble observe --namespace demo

# View flows for specific pod
hubble observe --pod demo/frontend

# View denied flows
hubble observe --verdict DROPPED

# View Layer 7 HTTP flows
hubble observe --protocol http

# Service dependency graph
hubble observe --namespace demo --output jsonpb | \
  jq -r '.flow | select(.l7.http != null) | "\(.source.namespace)/\(.source.pod_name) -> \(.destination.namespace)/\(.destination.pod_name)"' | \
  sort -u
```

### Step 7: Advanced Hubble Queries

> **What:** Advanced Hubble Queries.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# DNS monitoring
hubble observe --protocol dns

# TCP connections
hubble observe --protocol tcp --type trace

# Network flow metrics
hubble observe --namespace demo --last 100 -o jsonpb | \
  jq -r '[.flow | select(.verdict == "FORWARDED")] | length'

# Top talkers
hubble observe --last 1000 -o jsonpb | \
  jq -r '.flow.source.pod_name' | \
  sort | uniq -c | sort -rn | head -10

# View flows between specific services
hubble observe \
  --from-pod demo/frontend \
  --to-service demo/backend

# Export flows to file
hubble observe --namespace demo --last 1000 -o json > flows.json
```

## Service Mesh Features

### Step 8: Implement Service Mesh without Sidecars

> **What:** Implement Service Mesh without Sidecars.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Configure Envoy-based L7 load balancing
kubectl apply -f - <<EOF
apiVersion: cilium.io/v2
kind: CiliumEnvoyConfig
metadata:
  name: backend-lb
  namespace: demo
spec:
  services:
  - name: backend
    namespace: demo
  resources:
  - "@type": type.googleapis.com/envoy.config.listener.v3.Listener
    name: backend-listener
    filterChains:
    - filters:
      - name: envoy.filters.network.http_connection_manager
        typedConfig:
          "@type": type.googleapis.com/envoy.extensions.filters.network.http_connection_manager.v3.HttpConnectionManager
          statPrefix: backend
          routeConfig:
            name: local_route
            virtualHosts:
            - name: backend
              domains: ["*"]
              routes:
              - match:
                  prefix: "/"
                route:
                  cluster: backend
                  retryPolicy:
                    retryOn: "5xx"
                    numRetries: 3
          httpFilters:
          - name: envoy.filters.http.router
EOF

# Mutual TLS between services (identity-based)
kubectl apply -f - <<EOF
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: require-identity
  namespace: demo
spec:
  endpointSelector:
    matchLabels:
      app: backend
  ingress:
  - fromEndpoints:
    - matchLabels:
        app: frontend
    authentication:
      mode: "required"
EOF
```

## Performance Monitoring

### Step 9: Monitor eBPF Performance

> **What:** Monitor eBPF Performance.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# View Cilium metrics
kubectl port-forward -n kube-system svc/cilium-agent 9962:9962

curl http://localhost:9962/metrics | grep cilium

# Key metrics to monitor:
# - cilium_datapath_conntrack_gc_duration_seconds
# - cilium_bpf_map_ops_total
# - cilium_policy_regeneration_total
# - cilium_endpoint_regeneration_time_stats_seconds

# Create ServiceMonitor for Prometheus
kubectl apply -f - <<EOF
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: cilium
  namespace: kube-system
spec:
  selector:
    matchLabels:
      k8s-app: cilium
  endpoints:
  - port: prometheus
    interval: 10s
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: hubble
  namespace: kube-system
spec:
  selector:
    matchLabels:
      k8s-app: hubble
  endpoints:
  - port: metrics
    interval: 10s
EOF
```

## Advanced Features

### Step 10: BGP Integration

> **What:** BGP Integration.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Enable BGP for load balancer IP advertisement
kubectl apply -f - <<EOF
apiVersion: cilium.io/v2alpha1
kind:CiliumBGPPeeringPolicy
metadata:
  name: bgp-peering
spec:
  nodeSelector:
    matchLabels:
      kubernetes.io/os: linux
  virtualRouters:
  - localASN: 65000
    exportPodCIDR: true
    neighbors:
    - peerAddress: 192.168.1.1/32
      peerASN: 65001
    serviceSelector:
      matchExpressions:
      - key: somekey
        operator: NotIn
        values:
        - never-used-value
EOF
```

### Step 11: Bandwidth Management

> **What:** Bandwidth Management.
> **Why:** This sets up Cilium and the eBPF datapath before you enforce policies and inspect flows.


```bash
# Apply bandwidth limits
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: bandwidth-limited
  namespace: demo
  annotations:
    kubernetes.io/ingress-bandwidth: "10M"
    kubernetes.io/egress-bandwidth: "10M"
spec:
  containers:
  - name: app
    image: nginx:latest
EOF

# Monitor bandwidth usage
hubble observe --pod demo/bandwidth-limited -o json | \
  jq -r '.flow | select(.traffic_direction == "EGRESS") | .Summary'
```

## Troubleshooting

```bash
# Check Cilium agent status
cilium status

# View eBPF maps
kubectl exec -n kube-system ds/cilium -- cilium bpf lb list
kubectl exec -n kube-system ds/cilium -- cilium bpf ct list global
kubectl exec -n kube-system ds/cilium -- cilium bpf tunnel list

# Debug connectivity
cilium connectivity test --debug

# View policy traces
kubectl exec -n kube-system ds/cilium -- cilium monitor -t policy-verdict

# Check encryption status
kubectl exec -n kube-system ds/cilium -- cilium encrypt status

# View endpoint information
kubectl exec -n kube-system ds/cilium -- cilium endpoint list
```

## Cleanup

```bash
# Delete demo namespace
kubectl delete namespace demo

# Uninstall Cilium (optional)
helm uninstall cilium -n kube-system
```

## Key Learnings

1. **eBPF advantages** - In-kernel processing, no iptables
2. **Cilium architecture** - Agent, operator, Hubble
3. **Network policies** - L3/L4 and L7 enforcement
4. **Transparent encryption** - WireGuard integration
5. **Hubble observability** - Flow visibility and metrics
6. **Service mesh** - Without sidecar overhead
7. **Performance** - Metrics and monitoring
8. **Advanced features** - BGP, bandwidth management

## References

- [Cilium Documentation](https://docs.cilium.io/)
- [eBPF](https://ebpf.io/)
- [Hubble](https://github.com/cilium/hubble)
- [Cilium Network Policies](https://docs.cilium.io/en/stable/policy/)
