# Project 02: Multi-Cluster Service Mesh Federation

## Project Overview

Implement a multi-cluster service mesh spanning multiple Kubernetes clusters for high availability, disaster recovery, and geographic distribution. Configure Istio multi-primary architecture with cross-cluster service discovery, intelligent load balancing, and failover capabilities.

## Project Objectives

- Deploy Istio across multiple Kubernetes clusters
- Configure multi-primary mesh architecture
- Implement cross-cluster service discovery
- Set up locality-aware load balancing
- Configure cross-cluster failover
- Implement global traffic management
- Deploy applications across clusters
- Monitor multi-cluster mesh health
- Test disaster recovery scenarios

## Technologies Used

- **Istio 1.20**: Multi-cluster service mesh
- **Kubernetes 1.28+**: Multiple clusters
- **MetalLB/Cloud LB**: Multi-cluster ingress
- **External DNS**: Cross-cluster DNS
- **Prometheus/Grafana**: Multi-cluster monitoring
- **Submariner** (optional): Cross-cluster networking

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│         Multi-Cluster Service Mesh Architecture              │
└─────────────────────────────────────────────────────────────┘

                     Global Traffic Manager
                              │
                    ┌─────────┴─────────┐
                    │                   │
          ┌─────────▼────────┐ ┌───────▼─────────┐
          │   Cluster 1      │ │   Cluster 2     │
          │  (us-east-1)     │ │  (us-west-2)    │
          │  PRIMARY         │ │  PRIMARY        │
          └──────────────────┘ └─────────────────┘
                    │                   │
         ┌──────────┼──────────┬────────┼──────────┐
         │          │          │        │          │
    ┌────▼────┐┌───▼────┐┌───▼────┐┌──▼────┐┌───▼────┐
    │Istiod 1 ││Istiod 2││Istiod 3││Istiod1││Istiod2 │
    │ (HA)    ││  (HA)  ││  (HA)  ││ (HA)  ││  (HA)  │
    └─────────┘└────────┘└────────┘└───────┘└────────┘
         │          │          │        │        │
         └──────────┴──────────┴────────┴────────┘
                         │
               Shared Control Plane
         (Cross-Cluster Service Discovery)
                         │
         ┌───────────────┼───────────────┐
         │               │               │
    Cluster 1        Cluster 2      Cluster 3
    Services         Services       Services
         │               │               │
    ┌────▼────┐     ┌───▼────┐     ┌───▼────┐
    │Frontend │     │Frontend│     │Frontend│
    │Orders   │     │Orders  │     │Orders  │
    │Payment  │     │Inventory│    │Payment │
    └─────────┘     └────────┘     └────────┘

Cross-Cluster Communication:
┌──────────────────────────────────────────────┐
│  Pod (Cluster 1) ──► Istio Egress Gateway   │
│       │                      │               │
│       │         East-West    │               │
│       │         Gateway      │               │
│       ▼                      ▼               │
│  Istio Ingress Gateway ◄── Pod (Cluster 2)  │
└──────────────────────────────────────────────┘

Traffic Distribution:
┌─────────────────────────────────────────┐
│ Locality-aware Load Balancing:         │
│                                         │
│ Client in us-east-1:                    │
│   - 80% → us-east-1 services           │
│   - 20% → us-west-2 services           │
│                                         │
│ Failover (us-east-1 down):             │
│   - 100% → us-west-2 services          │
└─────────────────────────────────────────┘
```

## Duration

6-8 hours

## Project Structure

```
projects/05-service-mesh/project-02-multi-cluster/
├── README.md
├── clusters/
│   ├── cluster1/
│   │   ├── istio-config.yaml
│   │   ├── east-west-gateway.yaml
│   │   └── apps/
│   ├── cluster2/
│   │   ├── istio-config.yaml
│   │   ├── east-west-gateway.yaml
│   │   └── apps/
│   └── cluster3/
│       ├── istio-config.yaml
│       ├── east-west-gateway.yaml
│       └── apps/
├── federation/
│   ├── trust-bundle.yaml
│   ├── service-discovery.yaml
│   └── cross-cluster-gateways.yaml
├── traffic-management/
│   ├── global-virtualservices.yaml
│   ├── locality-load-balancing.yaml
│   └── failover-policies.yaml
├── monitoring/
│   ├── multi-cluster-prometheus.yaml
│   └── grafana-datasources.yaml
└── docs/
    ├── cluster-setup.md
    ├── failover-testing.md
    └── disaster-recovery.md
```

## Implementation Steps

### Phase 1: Cluster Preparation (1 hour)

#### Step 1: Create Three Kubernetes Clusters

```bash
# Using kind for local testing (or use cloud providers)

# Cluster 1 (Primary - us-east-1)
cat <<EOF | kind create cluster --name cluster1 --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  podSubnet: "10.1.0.0/16"
  serviceSubnet: "10.101.0.0/16"
nodes:
- role: control-plane
- role: worker
- role: worker
EOF

# Cluster 2 (Primary - us-west-2)
cat <<EOF | kind create cluster --name cluster2 --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  podSubnet: "10.2.0.0/16"
  serviceSubnet: "10.102.0.0/16"
nodes:
- role: control-plane
- role: worker
- role: worker
EOF

# Cluster 3 (Primary - eu-west-1)
cat <<EOF | kind create cluster --name cluster3 --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
networking:
  podSubnet: "10.3.0.0/16"
  serviceSubnet: "10.103.0.0/16"
nodes:
- role: control-plane
- role: worker
EOF

# Set up contexts
kubectl config rename-context kind-cluster1 cluster1
kubectl config rename-context kind-cluster2 cluster2
kubectl config rename-context kind-cluster3 cluster3

# Verify clusters
kubectl config get-contexts
```

#### Step 2: Install Istio on Each Cluster

```bash
# Set network topology for each cluster
export CTX_CLUSTER1=cluster1
export CTX_CLUSTER2=cluster2
export CTX_CLUSTER3=cluster3

# Create istio-system namespace on all clusters
for ctx in $CTX_CLUSTER1 $CTX_CLUSTER2 $CTX_CLUSTER3; do
  kubectl create namespace istio-system --context=${ctx}
done

# Generate CA certificates for multi-cluster trust
mkdir -p certs
cd certs

# Create root CA
cat <<EOF > root-ca-config.cnf
[req]
distinguished_name = req_distinguished_name
x509_extensions = v3_ca
prompt = no

[req_distinguished_name]
O = Istio
CN = Root CA

[v3_ca]
basicConstraints = critical,CA:TRUE
keyUsage = critical, digitalSignature, keyEncipherment, keyCertSign
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer:always
EOF

# Generate root key and certificate
openssl genrsa -out root-key.pem 4096
openssl req -new -x509 -key root-key.pem -out root-cert.pem \
  -days 3650 -config root-ca-config.cnf

# Generate intermediate CA for each cluster
for cluster in cluster1 cluster2 cluster3; do
  # Generate intermediate key
  openssl genrsa -out ${cluster}-ca-key.pem 4096
  
  # Generate CSR
  openssl req -new -key ${cluster}-ca-key.pem -out ${cluster}-ca-cert.csr \
    -subj "/O=Istio/CN=Intermediate CA ${cluster}"
  
  # Sign with root CA
  openssl x509 -req -in ${cluster}-ca-cert.csr \
    -CA root-cert.pem -CAkey root-key.pem -CAcreateserial \
    -out ${cluster}-ca-cert.pem -days 3650 \
    -extensions v3_ca -extfile root-ca-config.cnf
  
  # Create cert chain
  cat ${cluster}-ca-cert.pem root-cert.pem > ${cluster}-cert-chain.pem
done

cd ..

# Create secrets in each cluster
for ctx in $CTX_CLUSTER1 $CTX_CLUSTER2 $CTX_CLUSTER3; do
  cluster=$(echo $ctx | sed 's/CTX_//')
  kubectl create secret generic cacerts -n istio-system \
    --from-file=certs/${cluster}-ca-cert.pem \
    --from-file=certs/${cluster}-ca-key.pem \
    --from-file=certs/${cluster}-cert-chain.pem \
    --from-file=certs/root-cert.pem \
    --context=${ctx}
done
```

#### Step 3: Install Istio Multi-Primary Configuration

```bash
# Install on Cluster 1
cat <<EOF > cluster1-istio.yaml
apiVersion: install.istio.io/v1alpha1
kind: IstioOperator
metadata:
  name: cluster1-install
spec:
  profile: default
  
  values:
    global:
      meshID: mesh1
      multiCluster:
        clusterName: cluster1
      network: network1
  
  components:
    pilot:
      k8s:
        env:
        - name: PILOT_ENABLE_CROSS_CLUSTER_WORKLOAD_ENTRY
          value: "true"
        - name: EXTERNAL_ISTIOD
          value: "false"
    
    ingressGateways:
    - name: istio-ingressgateway
      enabled: true
      k8s:
        service:
          ports:
          - port: 15021
            targetPort: 15021
            name: status-port
          - port: 80
            targetPort: 8080
            name: http2
          - port: 443
            targetPort: 8443
            name: https
    
    # East-West gateway for cross-cluster traffic
    - name: istio-eastwestgateway
      label:
        istio: eastwestgateway
        app: istio-eastwestgateway
        topology.istio.io/network: network1
      enabled: true
      k8s:
        env:
        - name: ISTIO_META_ROUTER_MODE
          value: "sni-dnat"
        - name: ISTIO_META_REQUESTED_NETWORK_VIEW
          value: network1
        service:
          ports:
          - name: status-port
            port: 15021
            targetPort: 15021
          - name: tls
            port: 15443
            targetPort: 15443
          - name: tls-istiod
            port: 15012
            targetPort: 15012
          - name: tls-webhook
            port: 15017
            targetPort: 15017
EOF

istioctl install --context=${CTX_CLUSTER1} -f cluster1-istio.yaml -y

# Install on Cluster 2 (similar config with different names)
cat <<EOF > cluster2-istio.yaml
apiVersion: install.istio.io/v1alpha1
kind: IstioOperator
metadata:
  name: cluster2-install
spec:
  profile: default
  
  values:
    global:
      meshID: mesh1
      multiCluster:
        clusterName: cluster2
      network: network2
  
  components:
    pilot:
      k8s:
        env:
        - name: PILOT_ENABLE_CROSS_CLUSTER_WORKLOAD_ENTRY
          value: "true"
    
    ingressGateways:
    - name: istio-ingressgateway
      enabled: true
    
    - name: istio-eastwestgateway
      label:
        istio: eastwestgateway
        topology.istio.io/network: network2
      enabled: true
      k8s:
        env:
        - name: ISTIO_META_ROUTER_MODE
          value: "sni-dnat"
        - name: ISTIO_META_REQUESTED_NETWORK_VIEW
          value: network2
        service:
          ports:
          - name: status-port
            port: 15021
          - name: tls
            port: 15443
          - name: tls-istiod
            port: 15012
          - name: tls-webhook
            port: 15017
EOF

istioctl install --context=${CTX_CLUSTER2} -f cluster2-istio.yaml -y

# Install on Cluster 3
cat <<EOF > cluster3-istio.yaml
apiVersion: install.istio.io/v1alpha1
kind: IstioOperator
metadata:
  name: cluster3-install
spec:
  profile: default
  
  values:
    global:
      meshID: mesh1
      multiCluster:
        clusterName: cluster3
      network: network3
  
  components:
    pilot:
      k8s:
        env:
        - name: PILOT_ENABLE_CROSS_CLUSTER_WORKLOAD_ENTRY
          value: "true"
    
    ingressGateways:
    - name: istio-ingressgateway
      enabled: true
    
    - name: istio-eastwestgateway
      label:
        istio: eastwestgateway
        topology.istio.io/network: network3
      enabled: true
      k8s:
        env:
        - name: ISTIO_META_ROUTER_MODE
          value: "sni-dnat"
        - name: ISTIO_META_REQUESTED_NETWORK_VIEW
          value: network3
        service:
          ports:
          - name: status-port
            port: 15021
          - name: tls
            port: 15443
          - name: tls-istiod
            port: 15012
          - name: tls-webhook
            port: 15017
EOF

istioctl install --context=${CTX_CLUSTER3} -f cluster3-istio.yaml -y
```

### Phase 2: Configure Federation (2 hours)

#### Step 4: Expose Services for East-West Traffic

```bash
# Apply to all clusters
for ctx in $CTX_CLUSTER1 $CTX_CLUSTER2 $CTX_CLUSTER3; do
  kubectl apply --context=${ctx} -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: Gateway
metadata:
  name: cross-network-gateway
  namespace: istio-system
spec:
  selector:
    istio: eastwestgateway
  servers:
  - port:
      number: 15443
      name: tls
      protocol: TLS
    tls:
      mode: AUTO_PASSTHROUGH
    hosts:
    - "*.local"
EOF
done
```

#### Step 5: Enable Cross-Cluster Service Discovery

```bash
# Install remote secrets to enable service discovery

# Create remote secret for cluster2 in cluster1
istioctl create-remote-secret \
  --context=${CTX_CLUSTER2} \
  --name=cluster2 | \
  kubectl apply -f - --context=${CTX_CLUSTER1}

# Create remote secret for cluster3 in cluster1
istioctl create-remote-secret \
  --context=${CTX_CLUSTER3} \
  --name=cluster3 | \
  kubectl apply -f - --context=${CTX_CLUSTER1}

# Create remote secret for cluster1 in cluster2
istioctl create-remote-secret \
  --context=${CTX_CLUSTER1} \
  --name=cluster1 | \
  kubectl apply -f - --context=${CTX_CLUSTER2}

# Create remote secret for cluster3 in cluster2
istioctl create-remote-secret \
  --context=${CTX_CLUSTER3} \
  --name=cluster3 | \
  kubectl apply -f - --context=${CTX_CLUSTER2}

# Create remote secret for cluster1 in cluster3
istioctl create-remote-secret \
  --context=${CTX_CLUSTER1} \
  --name=cluster1 | \
  kubectl apply -f - --context=${CTX_CLUSTER3}

# Create remote secret for cluster2 in cluster3
istioctl create-remote-secret \
  --context=${CTX_CLUSTER2} \
  --name=cluster2 | \
  kubectl apply -f - --context=${CTX_CLUSTER3}

# Verify remote secrets
kubectl get secrets --context=${CTX_CLUSTER1} -n istio-system | grep istio-remote-secret
kubectl get secrets --context=${CTX_CLUSTER2} -n istio-system | grep istio-remote-secret
kubectl get secrets --context=${CTX_CLUSTER3} -n istio-system | grep istio-remote-secret
```

#### Step 6: Deploy Sample Application Across Clusters

```bash
# Create sample namespace in all clusters
for ctx in $CTX_CLUSTER1 $CTX_CLUSTER2 $CTX_CLUSTER3; do
  kubectl create namespace sample --context=${ctx}
  kubectl label namespace sample istio-injection=enabled --context=${ctx}
done

# Deploy HelloWorld v1 to Cluster 1
kubectl apply --context=${CTX_CLUSTER1} -n sample -f - <<EOF
apiVersion: v1
kind: Service
metadata:
  name: helloworld
  labels:
    app: helloworld
    service: helloworld
spec:
  ports:
  - port: 5000
    name: http
  selector:
    app: helloworld
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: helloworld-v1
  labels:
    app: helloworld
    version: v1
spec:
  replicas: 2
  selector:
    matchLabels:
      app: helloworld
      version: v1
  template:
    metadata:
      labels:
        app: helloworld
        version: v1
    spec:
      containers:
      - name: helloworld
        image: docker.io/istio/examples-helloworld-v1
        resources:
          requests:
            cpu: "100m"
        imagePullPolicy: IfNotPresent
        ports:
        - containerPort: 5000
EOF

# Deploy HelloWorld v2 to Cluster 2
kubectl apply --context=${CTX_CLUSTER2} -n sample -f - <<EOF
apiVersion: v1
kind: Service
metadata:
  name: helloworld
  labels:
    app: helloworld
    service: helloworld
spec:
  ports:
  - port: 5000
    name: http
  selector:
    app: helloworld
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: helloworld-v2
  labels:
    app: helloworld
    version: v2
spec:
  replicas: 2
  selector:
    matchLabels:
      app: helloworld
      version: v2
  template:
    metadata:
      labels:
        app: helloworld
        version: v2
    spec:
      containers:
      - name: helloworld
        image: docker.io/istio/examples-helloworld-v2
        resources:
          requests:
            cpu: "100m"
        imagePullPolicy: IfNotPresent
        ports:
        - containerPort: 5000
EOF

# Deploy HelloWorld v3 to Cluster 3
kubectl apply --context=${CTX_CLUSTER3} -n sample -f - <<EOF
apiVersion: v1
kind: Service
metadata:
  name: helloworld
  labels:
    app: helloworld
    service: helloworld
spec:
  ports:
  - port: 5000
    name: http
  selector:
    app: helloworld
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: helloworld-v3
  labels:
    app: helloworld
    version: v3
spec:
  replicas: 2
  selector:
    matchLabels:
      app: helloworld
      version: v3
  template:
    metadata:
      labels:
        app: helloworld
        version: v3
    spec:
      containers:
      - name: helloworld
        image: docker.io/istio/examples-helloworld-v1
        env:
        - name: SERVICE_VERSION
          value: v3
        resources:
          requests:
            cpu: "100m"
        imagePullPolicy: IfNotPresent
        ports:
        - containerPort: 5000
EOF

# Deploy Sleep client to all clusters for testing
for ctx in $CTX_CLUSTER1 $CTX_CLUSTER2 $CTX_CLUSTER3; do
  kubectl apply --context=${ctx} -n sample -f - <<EOF
apiVersion: v1
kind: ServiceAccount
metadata:
  name: sleep
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sleep
spec:
  replicas: 1
  selector:
    matchLabels:
      app: sleep
  template:
    metadata:
      labels:
        app: sleep
    spec:
      serviceAccountName: sleep
      containers:
      - name: sleep
        image: curlimages/curl
        command: ["/bin/sleep", "infinity"]
        imagePullPolicy: IfNotPresent
EOF
done
```

### Phase 3: Locality-Aware Load Balancing (1 hour)

#### Step 7: Configure Locality Settings

```bash
# Configure locality-aware load balancing
kubectl apply --context=${CTX_CLUSTER1} -n sample -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: helloworld
spec:
  host: helloworld.sample.svc.cluster.local
  trafficPolicy:
    loadBalancer:
      localityLbSetting:
        enabled: true
        distribute:
        - from: us-east-1/*
          to:
            "us-east-1/*": 80
            "us-west-2/*": 20
        - from: us-west-2/*
          to:
            "us-west-2/*": 80
            "us-east-1/*": 20
        - from: eu-west-1/*
          to:
            "eu-west-1/*": 100
    outlierDetection:
      consecutiveErrors: 3
      interval: 30s
      baseEjectionTime: 30s
EOF

# Apply to other clusters
kubectl apply --context=${CTX_CLUSTER2} -n sample -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: helloworld
spec:
  host: helloworld.sample.svc.cluster.local
  trafficPolicy:
    loadBalancer:
      localityLbSetting:
        enabled: true
        distribute:
        - from: us-west-2/*
          to:
            "us-west-2/*": 80
            "us-east-1/*": 20
    outlierDetection:
      consecutiveErrors: 3
      interval: 30s
      baseEjectionTime: 30s
EOF
```

### Phase 4: Testing and Validation (2 hours)

#### Step 8: Test Cross-Cluster Communication

```bash
# Test from Cluster 1
echo "Testing from Cluster 1:"
for i in {1..10}; do
  kubectl exec --context=${CTX_CLUSTER1} -n sample \
    deploy/sleep -- curl -sS helloworld.sample:5000/hello
done

# Test from Cluster 2
echo "Testing from Cluster 2:"
for i in {1..10}; do
  kubectl exec --context=${CTX_CLUSTER2} -n sample \
    deploy/sleep -- curl -sS helloworld.sample:5000/hello
done

# Test from Cluster 3
echo "Testing from Cluster 3:"
for i in {1..10}; do
  kubectl exec --context=${CTX_CLUSTER3} -n sample \
    deploy/sleep -- curl -sS helloworld.sample:5000/hello
done

# You should see responses from all versions (v1, v2, v3)
# with locality preference based on where the client is
```

#### Step 9: Test Failover

```bash
# Scale down helloworld in Cluster 1
kubectl scale --context=${CTX_CLUSTER1} -n sample \
  deployment/helloworld-v1 --replicas=0

# Test from Cluster 1 (should failover to Cluster 2)
echo "Testing failover from Cluster 1:"
for i in {1..10}; do
  kubectl exec --context=${CTX_CLUSTER1} -n sample \
    deploy/sleep -- curl -sS helloworld.sample:5000/hello
done

# Should see responses from v2 and v3 (failover working)

# Scale back up
kubectl scale --context=${CTX_CLUSTER1} -n sample \
  deployment/helloworld-v1 --replicas=2
```

#### Step 10: Monitor Multi-Cluster Mesh

```bash
# Deploy multi-cluster Prometheus
kubectl apply --context=${CTX_CLUSTER1} -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: prometheus-multicluster
  namespace: istio-system
data:
  prometheus.yml: |
    global:
      scrape_interval: 15s
      external_labels:
        cluster: cluster1
    
    scrape_configs:
    - job_name: 'federate'
      scrape_interval: 15s
      honor_labels: true
      metrics_path: '/federate'
      params:
        'match[]':
          - '{job="kubernetes-pods"}'
          - '{job="kubernetes-apiservers"}'
      
      static_configs:
      - targets:
        - 'prometheus.cluster2.example.com:9090'
        - 'prometheus.cluster3.example.com:9090'
EOF

# View service endpoints across clusters
istioctl proxy-config endpoints \
  $(kubectl get pod -n sample -l app=sleep -o jsonpath='{.items[0].metadata.name}') \
  --context=${CTX_CLUSTER1} \
  -n sample | grep helloworld
```

### Phase 5: Advanced Configuration (2 hours)

#### Step 11: Implement Global Traffic Policies

```bash
# Global virtual service for weighted distribution
kubectl apply --context=${CTX_CLUSTER1} -n sample -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: helloworld-global
spec:
  hosts:
  - helloworld.sample.svc.cluster.local
  http:
  - match:
    - headers:
        canary:
          exact: "true"
    route:
    - destination:
        host: helloworld.sample.svc.cluster.local
        subset: v2
      weight: 100
  - route:
    - destination:
        host: helloworld.sample.svc.cluster.local
        subset: v1
      weight: 70
    - destination:
        host: helloworld.sample.svc.cluster.local
        subset: v2
      weight: 20
    - destination:
        host: helloworld.sample.svc.cluster.local
        subset: v3
      weight: 10
---
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: helloworld-global
spec:
  host: helloworld.sample.svc.cluster.local
  subsets:
  - name: v1
    labels:
      version: v1
  - name: v2
    labels:
      version: v2
  - name: v3
    labels:
      version: v3
EOF
```

#### Step 12: Configure Multi-Cluster Observability

```bash
# Deploy Kiali for multi-cluster visualization
kubectl apply --context=${CTX_CLUSTER1} -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: kiali
  namespace: istio-system
data:
  config.yaml: |
    auth:
      strategy: anonymous
    deployment:
      accessible_namespaces: ['**']
    external_services:
      custom_dashboards:
        enabled: true
      istio:
        config_map_name: istio
        istiod_deployment_name: istiod
        istio_sidecar_injector_config_map_name: istio-sidecar-injector
      prometheus:
        url: "http://prometheus:9090"
      tracing:
        enabled: true
        in_cluster_url: "http://jaeger-query:16686"
        use_grpc: false
    server:
      web_root: /kiali
EOF

# Access Kiali and view multi-cluster topology
# kubectl port-forward -n istio-system svc/kiali 20001:20001
```

## Validation

### Multi-Cluster Checklist

- [ ] Istio installed on all clusters
- [ ] East-west gateways deployed
- [ ] Remote secrets created for service discovery
- [ ] Cross-cluster communication working
- [ ] Locality-aware load balancing configured
- [ ] Failover tested and working
- [ ] mTLS enabled across clusters
- [ ] Multi-cluster observability configured
- [ ] Global traffic policies applied

### Test Scenarios

```bash
# 1. Verify Service Discovery
istioctl proxy-config endpoints deploy/sleep.sample \
  --context=${CTX_CLUSTER1} | grep helloworld

# 2. Test Locality Preference
# Should see mostly local responses
for i in {1..100}; do
  kubectl exec --context=${CTX_CLUSTER1} -n sample \
    deploy/sleep -- curl -sS helloworld.sample:5000/hello
done | sort | uniq -c

# 3. Test Cluster Failover
# Simulate cluster1 failure
kubectl scale --context=${CTX_CLUSTER1} -n sample deployment/helloworld-v1 --replicas=0

# Verify automatic failover to cluster2/cluster3
for i in {1..20}; do
  kubectl exec --context=${CTX_CLUSTER1} -n sample \
    deploy/sleep -- curl -sS helloworld.sample:5000/hello
done

# 4. Verify mTLS Between Clusters
kubectl exec --context=${CTX_CLUSTER1} -n sample deploy/sleep -c istio-proxy -- \
  openssl s_client -showcerts -connect helloworld.sample.svc.cluster.local:5000
```

## Disaster Recovery

### Cluster Failure Scenarios

**Scenario 1: Single Cluster Failure**
```bash
# Cluster 1 becomes unavailable
# Expected: Traffic automatically routes to Cluster 2 and 3
# Action: Monitor traffic distribution, ensure no errors
```

**Scenario 2: Network Partition**
```bash
# East-west gateway becomes unreachable
# Expected: Local services continue to work, remote failover
# Action: Check connectivity, verify local service availability
```

**Scenario 3: Control Plane Failure**
```bash
# Istiod fails in one cluster
# Expected: Data plane continues, service discovery from other clusters
# Action: Restart istiod, verify mesh convergence
```

## Key Learnings

1. **Multi-primary is complex** - Requires careful planning
2. **East-west gateways** - Essential for cross-cluster traffic
3. **Locality awareness** - Reduces cross-region latency
4. **Shared trust domain** - Critical for mTLS across clusters
5. **Service discovery** - Remote secrets enable federation
6. **Monitoring** - Federated Prometheus for unified view
7. **Testing is crucial** - Validate all failure scenarios

## References

- [Istio Multi-Cluster Installation](https://istio.io/latest/docs/setup/install/multicluster/)
- [Multi-Primary Installation](https://istio.io/latest/docs/setup/install/multicluster/multi-primary/)
- [Locality Load Balancing](https://istio.io/latest/docs/tasks/traffic-management/locality-load-balancing/)
- [Multicluster Failover](https://istio.io/latest/docs/tasks/traffic-management/locality-load-balancing/failover/)
