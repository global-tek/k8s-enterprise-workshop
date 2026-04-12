# Lab 05: K8GB Global Load Balancing

## Objective
Deploy K8GB (Kubernetes Global Balancer) to implement multi-cluster global server load balancing with geographic distribution and failover.

## Duration
120 minutes

## Prerequisites
- Two or more Kubernetes clusters
- kubectl configured for multiple contexts
- External DNS configured (Lab 04)
- Basic DNS knowledge
- MetalLB or cloud LoadBalancer

## Learning Outcomes
- Deploy K8GB in multiple clusters
- Configure global DNS load balancing
- Implement geo-location based routing
- Configure failover strategies
- Monitor global traffic distribution

## Architecture

```
                    ┌─────────────────────┐
                    │   Global DNS        │
                    │   app.example.com   │
                    └──────────┬──────────┘
                               │
              ┌────────────────┼────────────────┐
              │                │                │
      ┌───────▼───────┐ ┌─────▼──────┐ ┌──────▼───────┐
      │  GeoDNS       │ │  GeoDNS    │ │   GeoDNS     │
      │  us-west      │ │  us-east   │ │   eu-west    │
      └───────┬───────┘ └─────┬──────┘ └──────┬───────┘
              │               │                │
      ┌───────▼───────┐ ┌─────▼──────┐ ┌──────▼───────┐
      │  Cluster 1    │ │ Cluster 2  │ │  Cluster 3   │
      │  us-west-2    │ │ us-east-1  │ │  eu-west-1   │
      │               │ │            │ │              │
      │  K8GB + App   │ │ K8GB + App │ │  K8GB + App  │
      └───────────────┘ └────────────┘ └──────────────┘
```

## Step-by-Step Instructions

For this lab, we'll simulate multi-cluster with two KinD clusters.

### Step 1: Create Two Clusters

> **What:** Create Two Clusters.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
# Cluster 1 (us-west)
cat <<EOF > kind-cluster1.yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: k8gb-us-west
nodes:
- role: control-plane
  extraPortMappings:
  - containerPort: 80
    hostPort: 8001
  - containerPort: 443
    hostPort: 8443
- role: worker
EOF

kind create cluster --config kind-cluster1.yaml

# Cluster 2 (us-east)
cat <<EOF > kind-cluster2.yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: k8gb-us-east
nodes:
- role: control-plane
  extraPortMappings:
  - containerPort: 80
    hostPort: 8002
  - containerPort: 443
    hostPort: 8444
- role: worker
EOF

kind create cluster --config kind-cluster2.yaml
```

### Step 2: Label Clusters by Geographic Location

> **What:** Label Clusters by Geographic Location.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
# Switch to cluster 1
kubectl config use-context kind-k8gb-us-west
kubectl label node k8gb-us-west-control-plane topology.kubernetes.io/region=us-west
kubectl label node k8gb-us-west-worker topology.kubernetes.io/region=us-west

# Switch to cluster 2
kubectl config use-context kind-k8gb-us-east
kubectl label node k8gb-us-east-control-plane topology.kubernetes.io/region=us-east
kubectl label node k8gb-us-east-worker topology.kubernetes.io/region=us-east
```

### Step 3: Install K8GB on Cluster 1

> **What:** Install K8GB on Cluster 1.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
kubectl config use-context kind-k8gb-us-west

# Add K8GB Helm repo
helm repo add k8gb https://www.k8gb.io
helm repo update

# Install K8GB
helm install k8gb k8gb/k8gb \
  --namespace k8gb \
  --create-namespace \
  --set k8gb.imageTag=v0.12.1 \
  --set k8gb.dnsZone=example.com \
  --set k8gb.edgeDNSZone=edgedns.example.com \
  --set k8gb.clusterGeoTag=us-west \
  --set k8gb.extGslbClustersGeoTags="us-east" \
  --set k8gb.reconcileRequeueSeconds=30
```

### Step 4: Install K8GB on Cluster 2

> **What:** Install K8GB on Cluster 2.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
kubectl config use-context kind-k8gb-us-east

helm install k8gb k8gb/k8gb \
  --namespace k8gb \
  --create-namespace \
  --set k8gb.imageTag=v0.12.1 \
  --set k8gb.dnsZone=example.com \
  --set k8gb.edgeDNSZone=edgedns.example.com \
  --set k8gb.clusterGeoTag=us-east \
  --set k8gb.extGslbClustersGeoTags="us-west" \
  --set k8gb.reconcileRequeueSeconds=30
```

**Verify installation on both clusters:**
```bash
kubectl get pods -n k8gb --context kind-k8gb-us-west
kubectl get pods -n k8gb --context kind-k8gb-us-east
```

### Step 5: Deploy Application on Cluster 1

> **What:** Deploy Application on Cluster 1.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
kubectl config use-context kind-k8gb-us-west
kubectl create namespace demo-app

cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: demo-app
  namespace: demo-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: demo
  template:
    metadata:
      labels:
        app: demo
    spec:
      containers:
      - name: app
        image: hashicorp/http-echo
        args:
        - "-text=Hello from US-WEST Cluster!"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: demo-service
  namespace: demo-app
spec:
  selector:
    app: demo
  ports:
  - port: 80
    targetPort: 8080
  type: LoadBalancer
EOF
```

### Step 6: Deploy Application on Cluster 2

> **What:** Deploy Application on Cluster 2.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
kubectl config use-context kind-k8gb-us-east
kubectl create namespace demo-app

cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: demo-app
  namespace: demo-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: demo
  template:
    metadata:
      labels:
        app: demo
    spec:
      containers:
      - name: app
        image: hashicorp/http-echo
        args:
        - "-text=Hello from US-EAST Cluster!"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: demo-service
  namespace: demo-app
spec:
  selector:
    app: demo
  ports:
  - port: 80
    targetPort: 8080
  type: LoadBalancer
EOF
```

### Step 7: Create Gslb Resource on Cluster 1

> **What:** Create Gslb Resource on Cluster 1.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
kubectl config use-context kind-k8gb-us-west

cat <<EOF | kubectl apply -f -
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: demo-gslb
  namespace: demo-app
spec:
  ingress:
    rules:
    - host: demo.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: demo-service
              port:
                number: 80
  strategy:
    type: roundRobin
    primaryGeoTag: us-west
EOF
```

### Step 8: Create Gslb Resource on Cluster 2

> **What:** Create Gslb Resource on Cluster 2.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
kubectl config use-context kind-k8gb-us-east

cat <<EOF | kubectl apply -f -
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: demo-gslb
  namespace: demo-app
spec:
  ingress:
    rules:
    - host: demo.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: demo-service
              port:
                number: 80
  strategy:
    type: roundRobin
    primaryGeoTag: us-east
EOF
```

### Step 9: Verify Gslb Status

> **What:** Verify Gslb Status.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
# Cluster 1
kubectl get gslb -n demo-app --context kind-k8gb-us-west -o yaml

# Cluster 2
kubectl get gslb -n demo-app --context kind-k8gb-us-east -o yaml
```

Check `.status.serviceHealth` should show healthy endpoints.

### Step 10: Test Round Robin Strategy

> **What:** Test Round Robin Strategy.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
# Get the edge DNS server IPs from both clusters
EDGE_DNS_1=$(kubectl get svc -n k8gb k8gb-coredns -o jsonpath='{.status.loadBalancer.ingress[0].ip}' --context kind-k8gb-us-west)
EDGE_DNS_2=$(kubectl get svc -n k8gb k8gb-coredns -o jsonpath='{.status.loadBalancer.ingress[0].ip}' --context kind-k8gb-us-east)

# Query DNS multiple times
for i in {1..10}; do
  dig @$EDGE_DNS_1 demo.example.com +short
done
```

You should see IPs alternating between clusters!

### Step 11: Implement Failover Strategy

> **What:** Implement Failover Strategy.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


Update Gslb to use failover instead of round-robin:

```bash
kubectl config use-context kind-k8gb-us-west

cat <<EOF | kubectl apply -f -
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: demo-gslb
  namespace: demo-app
spec:
  ingress:
    rules:
    - host: demo.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: demo-service
              port:
                number: 80
  strategy:
    type: failover
    primaryGeoTag: us-west
    splitBrainThresholdSeconds: 300
EOF
```

Apply same on cluster 2 (with primaryGeoTag: us-east).

**Test failover:**
```bash
# All traffic should go to primary (us-west)
dig @$EDGE_DNS_1 demo.example.com +short

# Simulate failure - scale down cluster 1 app
kubectl scale deployment demo-app --replicas=0 -n demo-app --context kind-k8gb-us-west

# Wait for health check to detect failure (~30-60 seconds)
sleep 60

# Traffic should now go to cluster 2 (us-east)
dig @$EDGE_DNS_1 demo.example.com +short
```

### Step 12: Geo-Location Based Routing

> **What:** Geo-Location Based Routing.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


```bash
cat <<EOF | kubectl apply -f - --context kind-k8gb-us-west
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: demo-gslb
  namespace: demo-app
spec:
  ingress:
    rules:
    - host: demo.example.com
      http:
        paths:
        - path: /
          pathType: Prefix
          backend:
            service:
              name: demo-service
              port:
                number: 80
  strategy:
    type: geoip
    primaryGeoTag: us-west
EOF
```

With geoip strategy, users are directed to nearest cluster based on location.

### Step 13: Monitor Global Traffic

> **What:** Monitor Global Traffic.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


**Check Gslb events:**
```bash
kubectl get events -n demo-app --context kind-k8gb-us-west | grep Gslb
```

**View configured DNSEndpoints:**
```bash
kubectl get dnsendpoint -n demo-app --context kind-k8gb-us-west -o yaml
```

**Check health status:**
```bash
kubectl get gslb demo-gslb -n demo-app -o jsonpath='{.status.serviceHealth}' --context kind-k8gb-us-west | jq
```

### Step 14: Split-Brain Protection

> **What:** Split-Brain Protection.
> **Why:** This prepares multi-cluster global load balancing so traffic can fail over by geography.


K8GB detects split-brain scenarios (both clusters think they're primary).

Configure split-brain threshold:
```yaml
spec:
  strategy:
    type: failover
    primaryGeoTag: us-west
    splitBrainThresholdSeconds: 300  # If no heartbeat for 5 minutes
```

## Verification Checklist

- [ ] Both clusters have K8GB installed
- [ ] Applications deployed in both clusters
- [ ] Gslb resources created
- [ ] Round-robin distributes traffic
- [ ] Failover redirects when primary fails
- [ ] Health checks detect outages
- [ ] DNS records updated automatically
- [ ] Split-brain protection working

## Troubleshooting

**Gslb status shows unhealthy:**
- Check service exists: `kubectl get svc demo-service -n demo-app`
- Verify LoadBalancer IP assigned
- Check ingress controller running
- Review K8GB logs: `kubectl logs -n k8gb -l app=k8gb`

**DNS not resolving:**
- Verify edge DNS service: `kubectl get svc -n k8gb`
- Check DNSEndpoint created: `kubectl get dnsendpoint -n demo-app`
- Query correct DNS server
- Ensure domain zone configured

**Clusters not seeing each other:**
- Check clusterGeoTag and extGslbClustersGeoTags match
- Verify network connectivity between clusters
- Check CoreDNS endpoints
- Review K8GB controller logs

**Failover not triggering:**
- Verify splitBrainThresholdSeconds configured
- Check service health in status
- Ensure health check endpoints reachable
- Wait for reconciliation interval

## Cleanup

```bash
kubectl delete gslb demo-gslb -n demo-app --context kind-k8gb-us-west
kubectl delete gslb demo-gslb -n demo-app --context kind-k8gb-us-east
kubectl delete namespace demo-app --context kind-k8gb-us-west
kubectl delete namespace demo-app --context kind-k8gb-us-east

# Delete clusters
kind delete cluster --name k8gb-us-west
kind delete cluster --name k8gb-us-east
```

## Key Takeaways

1. **K8GB provides global DNS** load balancing
2. **Strategy options**: roundRobin, failover, geoip
3. **Gslb CRD** defines global load balancing rules
4. **Health checks** enable automatic failover
5. **GeoTags** identify cluster locations
6. **Split-brain protection** prevents conflicts
7. **Works with any ingress** controller
8. **External DNS integration** for record management

## Next Steps

- Proceed to **[Module 03: Security](../../03-security/)** 
- Integrate Prometheus monitoring
- Configure alerting for cluster health
- Implement weighted traffic splitting

## Additional Resources

- [K8GB Documentation](https://www.k8gb.io/)
- [K8GB GitHub](https://github.com/k8gb-io/k8gb)
- [Strategy Configuration](https://www.k8gb.io/docs/strategy.html)
- [Multi-Cluster Guide](https://www.k8gb.io/docs/deploy.html)
