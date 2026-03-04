# Project 02: Multi-Region Active-Active Architecture with Global Load Balancing

## Project Overview

Design and deploy a globally distributed application across two Kubernetes clusters with automatic failover, geographic load balancing using K8GB, and synchronized traffic management.

## Scenario

Your company "GlobalStream" operates a video streaming platform that must:
- Serve users from multiple geographic regions with low latency
- Provide automatic failover if one region becomes unavailable
- Distribute traffic based on user location
- Maintain synchronized configurations across clusters
- Support gradual traffic migration between regions
- Monitor health across all regions

## Duration

4-5 hours

## Prerequisites

- Two Kubernetes clusters (can be KinD clusters on same machine)
- Completed Module 02 labs (especially Lab 05: K8GB)
- Understanding of DNS, geo-location, and multi-cluster networking
- Access to domain with ability to configure external DNS

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                         Global DNS Layer                        │
│                                                                 │
│   K8GB Controller (watches both clusters)                      │
│   ┌──────────────────────────────────────────────────────┐   │
│   │  globalstream.example.com                            │   │
│   │   │                                                   │   │
│   │   ├─► us-east: 10.1.1.100 (weight: 50, healthy)     │   │
│   │   ├─► eu-west: 10.2.1.100 (weight: 50, healthy)     │   │
│   │   └─► ap-south: 10.3.1.100 (weight: 0, standby)     │   │
│   │                                                       │   │
│   │  Strategy: Geo-IP + Failover                         │   │
│   └──────────────────────────────────────────────────────┘   │
└─────────────────────────┬──────────────────┬───────────────────┘
                          │                  │
          ┌───────────────┘                  └──────────────┐
          │                                                  │
┌─────────▼─────────────────────┐    ┌──────────────────────▼──────┐
│     US-EAST Cluster           │    │     EU-WEST Cluster          │
│     (Primary Region)          │    │     (Primary Region)         │
│                               │    │                              │
│  ┌──────────────────────┐    │    │  ┌──────────────────────┐   │
│  │ MetalLB LoadBalancer │    │    │  │ MetalLB LoadBalancer │   │
│  │ IP: 10.1.1.100       │    │    │  │ IP: 10.2.1.100       │   │
│  └──────────┬───────────┘    │    │  └──────────┬───────────┘   │
│             │                 │    │             │                │
│  ┌──────────▼───────────┐    │    │  ┌──────────▼───────────┐   │
│  │ NGINX Ingress        │    │    │  │ NGINX Ingress        │   │
│  └──────────┬───────────┘    │    │  └──────────┬───────────┘   │
│             │                 │    │             │                │
│  ┌──────────▼───────────┐    │    │  ┌──────────▼───────────┐   │
│  │ GlobalStream App     │    │    │  │ GlobalStream App     │   │
│  │ (3 replicas)         │    │    │  │ (3 replicas)         │   │
│  └──────────────────────┘    │    │  └──────────────────────┘   │
│                               │    │                              │
│  ┌──────────────────────┐    │    │  ┌──────────────────────┐   │
│  │ K8GB Agent           │    │    │  │ K8GB Agent           │   │
│  │ (health checks)      │    │    │  │ (health checks)      │   │
│  └──────────────────────┘    │    │  └──────────────────────┘   │
└───────────────────────────────┘    └──────────────────────────────┘
```

## Project Requirements

### Functional Requirements

1. **Multi-Cluster Deployment**
   - Deploy identical application in US and EU regions
   - Each cluster has full application stack
   - Independent operation capability

2. **Global Load Balancing**
   - Geographic routing based on client location
   - Round-robin within same region
   - Automatic failover on health check failure
   - Configurable traffic weights per region

3. **Health Monitoring**
   - Active health checks every 30 seconds
   - Automatic removal of unhealthy endpoints
   - Multi-criteria health validation

4. **Traffic Management Strategies**
   - **Strategy 1**: GeoIP-based routing
   - **Strategy 2**: Failover (primary/backup)
   - **Strategy 3**: Round-robin across all regions
   - **Strategy 4**: Weighted distribution (e.g., 70/30 split)

### Non-Functional Requirements

1. **Latency**: < 100ms response time from nearest region
2. **Availability**: 99.9% uptime (max 43 minutes downtime/month)
3. **Failover Time**: < 60 seconds to detect and reroute
4. **Scalability**: Support up to 10,000 requests/second globally

## Implementation Steps

### Phase 1: Cluster Setup (45 minutes)

#### Step 1: Create Two KinD Clusters

```bash
# Create US-EAST cluster
cat <<EOF | kind create cluster --name us-east --config -
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
- role: worker
- role: worker
networking:
  podSubnet: "10.244.0.0/16"
  serviceSubnet: "10.96.0.0/16"
EOF

# Create EU-WEST cluster
cat <<EOF | kind create cluster --name eu-west --config -
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
- role: worker
- role: worker
networking:
  podSubnet: "10.245.0.0/16"
  serviceSubnet: "10.97.0.0/16"
EOF

# Verify clusters
kubectl config get-contexts
```

#### Step 2: Install MetalLB on Both Clusters

```bash
# Function to install MetalLB
install_metallb() {
  CLUSTER=$1
  IP_RANGE=$2
  
  kubectl --context kind-$CLUSTER apply -f https://raw.githubusercontent.com/metallb/metallb/v0.13.12/config/manifests/metallb-native.yaml
  
  kubectl --context kind-$CLUSTER wait --for=condition=ready pod \
    -l app=metallb -n metallb-system --timeout=300s
  
  cat <<EOF | kubectl --context kind-$CLUSTER apply -f -
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: default
  namespace: metallb-system
spec:
  addresses:
  - $IP_RANGE
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: default
  namespace: metallb-system
EOF
}

# Install on both clusters
install_metallb us-east "172.18.255.200-172.18.255.220"
install_metallb eu-west "172.19.255.200-172.19.255.220"
```

#### Step 3: Install NGINX Ingress on Both Clusters

```bash
# Function to install NGINX Ingress
install_nginx_ingress() {
  CLUSTER=$1
  
  helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
  helm repo update
  
  helm install ingress-nginx ingress-nginx/ingress-nginx \
    --kube-context kind-$CLUSTER \
    --namespace ingress-nginx \
    --create-namespace \
    --set controller.service.type=LoadBalancer
  
  kubectl --context kind-$CLUSTER wait --for=condition=ready pod \
    -l app.kubernetes.io/name=ingress-nginx \
    -n ingress-nginx \
    --timeout=300s
}

# Install on both clusters
install_nginx_ingress us-east
install_nginx_ingress eu-west
```

### Phase 2: Install K8GB (60 minutes)

#### Step 4: Deploy CoreDNS for Local Testing

```bash
# Deploy CoreDNS in us-east (acts as authoritative DNS)
helm install k8gb-coredns --kube-context kind-us-east \
  k8gb/coredns \
  --namespace k8gb \
  --create-namespace \
  --set serviceType=LoadBalancer
```

#### Step 5: Install K8GB Operator on Both Clusters

```bash
# Add K8GB Helm repository
helm repo add k8gb https://www.k8gb.io
helm repo update

# Install on US-EAST cluster
helm install k8gb k8gb/k8gb \
  --kube-context kind-us-east \
  --namespace k8gb \
  --create-namespace \
  --set k8gb.dnsZone=example.com \
  --set k8gb.edgeDNSServer=172.18.255.201:53 \
  --set k8gb.clusterGeoTag=us-east \
  --set k8gb.extGslbClustersGeoTags="us-east\,eu-west"

# Install on EU-WEST cluster
helm install k8gb k8gb/k8gb \
  --kube-context kind-eu-west \
  --namespace k8gb \
  --create-namespace \
  --set k8gb.dnsZone=example.com \
  --set k8gb.edgeDNSServer=172.18.255.201:53 \
  --set k8gb.clusterGeoTag=eu-west \
  --set k8gb.extGslbClustersGeoTags="us-east\,eu-west"

# Wait for K8GB pods
kubectl --context kind-us-east wait --for=condition=ready pod \
  -l app.kubernetes.io/name=k8gb -n k8gb --timeout=300s
kubectl --context kind-eu-west wait --for=condition=ready pod \
  -l app.kubernetes.io/name=k8gb -n k8gb --timeout=300s
```

### Phase 3: Deploy Application (60 minutes)

#### Step 6: Deploy GlobalStream Application to Both Clusters

```bash
# Function to deploy app
deploy_globalstream() {
  CLUSTER=$1
  REGION=$2
  
  cat <<EOF | kubectl --context kind-$CLUSTER apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: globalstream
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
  namespace: globalstream
data:
  REGION: $REGION
  APP_VERSION: v1.0
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: globalstream-app
  namespace: globalstream
  labels:
    app: globalstream
spec:
  replicas: 3
  selector:
    matchLabels:
      app: globalstream
  template:
    metadata:
      labels:
        app: globalstream
    spec:
      containers:
      - name: app
        image: hashicorp/http-echo
        args:
        - -text=GlobalStream serving from $REGION
        - -listen=:8080
        ports:
        - containerPort: 8080
          name: http
        env:
        - name: REGION
          valueFrom:
            configMapKeyRef:
              name: app-config
              key: REGION
        livenessProbe:
          httpGet:
            path: /
            port: 8080
          initialDelaySeconds: 10
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /
            port: 8080
          initialDelaySeconds: 5
          periodSeconds: 5
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
---
apiVersion: v1
kind: Service
metadata:
  name: globalstream-app
  namespace: globalstream
  labels:
    app: globalstream
spec:
  selector:
    app: globalstream
  ports:
  - port: 8080
    targetPort: 8080
    name: http
  type: ClusterIP
EOF

  kubectl --context kind-$CLUSTER wait --for=condition=ready pod \
    -l app=globalstream -n globalstream --timeout=300s
}

# Deploy to both clusters
deploy_globalstream us-east "US-EAST"
deploy_globalstream eu-west "EU-WEST"
```

#### Step 7: Create Ingress Resources

```bash
# Function to create Ingress
create_ingress() {
  CLUSTER=$1
  
  cat <<EOF | kubectl --context kind-$CLUSTER apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: globalstream-ingress
  namespace: globalstream
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: globalstream.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: globalstream-app
            port:
              number: 8080
EOF
}

# Create on both clusters
create_ingress us-east
create_ingress eu-west
```

### Phase 4: Configure K8GB Strategies (60 minutes)

#### Step 8: Strategy 1 - GeoIP Routing

```bash
cat <<EOF | kubectl --context kind-us-east apply -f -
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: globalstream-geoip
  namespace: globalstream
spec:
  ingress:
    ingressClassName: nginx
    rules:
    - host: globalstream.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: globalstream-app
              port:
                number: 8080
  strategy:
    type: geoip
    splitBrainThresholdSeconds: 300
    dnsTtlSeconds: 30
EOF

# Apply same to EU cluster
kubectl --context kind-eu-west apply -f - <<EOF
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: globalstream-geoip
  namespace: globalstream
spec:
  ingress:
    ingressClassName: nginx
    rules:
    - host: globalstream.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: globalstream-app
              port:
                number: 8080
  strategy:
    type: geoip
    splitBrainThresholdSeconds: 300
    dnsTtlSeconds: 30
EOF
```

#### Step 9: Strategy 2 - Failover (Primary/Backup)

```bash
# US-EAST as primary
cat <<EOF | kubectl --context kind-us-east apply -f -
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: globalstream-failover
  namespace: globalstream
spec:
  ingress:
    ingressClassName: nginx
    rules:
    - host: failover.globalstream.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: globalstream-app
              port:
                number: 8080
  strategy:
    type: failover
    primaryGeoTag: us-east
    splitBrainThresholdSeconds: 300
    dnsTtlSeconds: 30
EOF

# EU-WEST as backup
cat <<EOF | kubectl --context kind-eu-west apply -f -
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: globalstream-failover
  namespace: globalstream
spec:
  ingress:
    ingressClassName: nginx
    rules:
    - host: failover.globalstream.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: globalstream-app
              port:
                number: 8080
  strategy:
    type: failover
    primaryGeoTag: us-east
    splitBrainThresholdSeconds: 300
    dnsTtlSeconds: 30
EOF
```

#### Step 10: Strategy 3 - Round Robin

```bash
cat <<EOF | kubectl --context kind-us-east apply -f -
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: globalstream-roundrobin
  namespace: globalstream
spec:
  ingress:
    ingressClassName: nginx
    rules:
    - host: roundrobin.globalstream.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: globalstream-app
              port:
                number: 8080
  strategy:
    type: roundRobin
    splitBrainThresholdSeconds: 300
    dnsTtlSeconds: 30
EOF

# Apply to EU cluster
kubectl apply --context kind-eu-west -f <(kubectl get gslb globalstream-roundrobin -n globalstream --context kind-us-east -o yaml | sed 's/kind-us-east/kind-eu-west/')
```

### Phase 5: Testing and Validation (60 minutes)

#### Step 11: Test DNS Resolution

```bash
# Get CoreDNS LoadBalancer IP
COREDNS_IP=$(kubectl --context kind-us-east get svc k8gb-coredns -n k8gb -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Test GeoIP strategy
dig @$COREDNS_IP globalstream.example.com

# Test failover strategy
dig @$COREDNS_IP failover.globalstream.example.com

# Test round-robin strategy
dig @$COREDNS_IP roundrobin.globalstream.example.com +short
dig @$COREDNS_IP roundrobin.globalstream.example.com +short
dig @$COREDNS_IP roundrobin.globalstream.example.com +short
# Should see alternating IPs
```

#### Step 12: Test Application Access

```bash
# Get Ingress IPs
US_INGRESS_IP=$(kubectl --context kind-us-east get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
EU_INGRESS_IP=$(kubectl --context kind-eu-west get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Test US cluster directly
curl -H "Host: globalstream.example.com" http://$US_INGRESS_IP
# Expected: GlobalStream serving from US-EAST

# Test EU cluster directly
curl -H "Host: globalstream.example.com" http://$EU_INGRESS_IP
# Expected: GlobalStream serving from EU-WEST
```

#### Step 13: Test Failover

```bash
# Scale down US-EAST deployment to simulate failure
kubectl --context kind-us-east scale deployment globalstream-app -n globalstream --replicas=0

# Wait for health checks to detect failure (60 seconds)
sleep 60

# Query failover DNS - should now return only EU-WEST
dig @$COREDNS_IP failover.globalstream.example.com +short

# Restore US-EAST
kubectl --context kind-us-east scale deployment globalstream-app -n globalstream --replicas=3

# Wait for recovery
sleep 60

# Should return US-EAST again (primary)
dig @$COREDNS_IP failover.globalstream.example.com +short
```

#### Step 14: Test Traffic Distribution

```bash
# Monitor which cluster handles requests
for i in {1..20}; do
  RESPONSE=$(dig @$COREDNS_IP roundrobin.globalstream.example.com +short | head -1)
  curl -s -H "Host: roundrobin.globalstream.example.com" http://$RESPONSE
  sleep 1
done

# Should see requests distributed between US-EAST and EU-WEST
```

#### Step 15: Monitor K8GB Status

```bash
# Check Gslb status on US cluster
kubectl --context kind-us-east get gslb -n globalstream

# Get detailed status
kubectl --context kind-us-east describe gslb globalstream-geoip -n globalstream

# View K8GB controller logs
kubectl --context kind-us-east logs -n k8gb -l app.kubernetes.io/name=k8gb --tail=50

# Check health status
kubectl --context kind-us-east get gslb globalstream-geoip -n globalstream -o jsonpath='{.status.healthyRecords}'
```

## Project Deliverables

### Required Documentation

1. **Multi-Cluster Architecture Diagram**
2. **DNS Configuration Guide**
3. **Failover Testing Report**
4. **Performance Benchmark Results** (latency from different regions)
5. **Runbook** for handling regional failures

### Code Deliverables

1. Deployment manifests for both clusters
2. K8GB Gslb configurations for all strategies
3. Automation scripts for deployment
4. Monitoring and alerting configurations

### Validation Criteria

- [ ] Both clusters running identical applications
- [ ] K8GB installed and operational on both clusters
- [ ] GeoIP routing directing to nearest cluster
- [ ] Failover completing within 60 seconds
- [ ] Round-robin distributing traffic evenly
- [ ] Health checks detecting failures
- [ ] DNS TTL working correctly
- [ ] MetalLB providing LoadBalancer IPs
- [ ] NGINX Ingress routing traffic

## Advanced Challenges

### Challenge 1: Add Third Region (Asia-Pacific)

- Deploy third cluster in AP region
- Configure 3-way round-robin
- Implement geographic weights (US: 40%, EU: 40%, AP: 20%)

### Challenge 2: Implement Canary Deployments Across Regions

- Deploy v2 of application to US-EAST only
- Use K8GB weights to send 10% of global traffic to v2
- Monitor error rates and rollback if needed

### Challenge 3: Add Database Replication

- Deploy PostgreSQL on each cluster
- Configure bidirectional replication
- Handle write conflicts

### Challenge 4: Implement Circuit Breaking

- Add Envoy or Linkerd for advanced traffic management
- Configure circuit breakers for cross-region calls
- Test behavior under partial failures

## Troubleshooting Guide

### Issue: DNS not resolving

**Diagnosis**:
```bash
# Check CoreDNS status
kubectl --context kind-us-east get pods -n k8gb

# Test CoreDNS directly
dig @$COREDNS_IP test.example.com

# Check K8GB controller logs
kubectl --context kind-us-east logs -n k8gb -l app.kubernetes.io/name=k8gb
```

**Solution**: Verify K8GB edgeDNSServer configuration, ensure CoreDNS has LoadBalancer IP

### Issue: Failover not working

**Diagnosis**:
```bash
# Check Gslb status
kubectl --context kind-us-east get gslb -n globalstream -o yaml

# Check health check configuration
kubectl --context kind-us-east describe gslb -n globalstream
```

**Solution**: Verify splitBrainThresholdSeconds, check health endpoints responding

### Issue: Traffic not distributing evenly

**Diagnosis**:
```bash
# Check DNS responses
for i in {1..10}; do dig @$COREDNS_IP roundrobin.globalstream.example.com +short; done | sort | uniq -c
```

**Solution**: Verify strategy type is roundRobin, check both clusters healthy, clear DNS cache

## Cleanup

```bash
# Delete from both clusters
kubectl --context kind-us-east delete namespace globalstream
kubectl --context kind-eu-west delete namespace globalstream

# Uninstall K8GB
helm --kube-context kind-us-east uninstall k8gb -n k8gb
helm --kube-context kind-eu-west uninstall k8gb -n k8gb

# Delete clusters
kind delete cluster --name us-east
kind delete cluster --name eu-west
```

## Key Learnings

1. **Multi-cluster complexity**: Coordinating across clusters requires robust automation
2. **DNS is critical**: Understanding TTL, caching, propagation essential
3. **Health checks**: Proper health endpoints prevent routing to failed instances
4. **Failover timing**: Balance between fast detection and avoiding flapping
5. **Testing**: Comprehensive testing required for reliability
6. **Observability**: Multi-cluster monitoring more complex but essential
7. **Consistency**: Configuration drift between clusters causes issues

## Next Steps

- Integrate with Module 03 (Security): Add mTLS between clusters
- Add Module 04 (Observability): Multi-cluster Prometheus federation
- Implement GitOps for synchronized deployments (Module 06)
- Add disaster recovery procedures (Module 07)

## References

- [K8GB Documentation](https://www.k8gb.io/docs/)
- [Module 02 Lab 05: K8GB](../../labs/02-networking/lab-05-k8gb/)
- [Global Load Balancing Patterns](https://learn.microsoft.com/en-us/azure/architecture/patterns/geodes)
