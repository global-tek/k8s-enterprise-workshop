# Lab 02: Istio Traffic Management

## Lab Overview

Master Istio's traffic management capabilities including intelligent routing, canary deployments, A/B testing, traffic mirroring, and dark launches using VirtualServices and DestinationRules.

## Learning Objectives

- Configure traffic routing with VirtualServices
- Implement weighted traffic splitting for canary deployments
- Set up A/B testing based on headers
- Mirror production traffic for testing
- Configure timeout and retry policies
- Implement circuit breakers with DestinationRules

## Prerequisites

- Completed Lab 05-01: Istio Installation
- Istio control plane running
- Basic understanding of microservices patterns
- kubectl access to cluster

## Duration

90 minutes

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│                   Istio Ingress Gateway                     │
│                  (External Entry Point)                     │
└───────────────────────┬────────────────────────────────────┘
                        │
        ┌───────────────┴───────────────┐
        │                               │
        ▼                               ▼
┌──────────────┐              ┌──────────────┐
│ VirtualService│              │ VirtualService│
│   (Reviews)   │              │  (Ratings)   │
│               │              │               │
│ Route Rules:  │              │ Route Rules:  │
│ - Header match│              │ - Weight split│
│ - URI match   │              │ - Timeout     │
└───────┬───────┘              └───────┬───────┘
        │                               │
        ▼                               ▼
┌──────────────────────────────────────────────────┐
│          DestinationRule (Traffic Policies)       │
│                                                   │
│  Subsets:                   Connection Pool:     │
│  - v1 (stable)               - maxConnections    │
│  - v2 (canary)               - http1MaxPending   │
│  - v3 (experimental)         - http2MaxRequests  │
│                                                   │
│  Load Balancing:            Circuit Breaker:     │
│  - ROUND_ROBIN               - consecutiveErrors │
│  - LEAST_CONN                - interval          │
│  - RANDOM                    - baseEjectionTime  │
└──────────────┬────────────────────────────┬──────┘
               │                            │
       ┌───────┴────────┐          ┌───────┴────────┐
       ▼                ▼          ▼                ▼
   ┌──────┐        ┌──────┐    ┌──────┐        ┌──────┐
   │ v1   │        │ v2   │    │ v1   │        │ v2   │
   │ Pod  │        │ Pod  │    │ Pod  │        │ Pod  │
   │ 90%  │        │ 10%  │    │ 80%  │        │ 20%  │
   └──────┘        └──────┘    └──────┘        └──────┘
    Reviews          Reviews     Ratings         Ratings
```

## Lab Steps

### Part 1: Deploy Multi-Version Application (15 minutes)

#### Step 1: Create Bookinfo Namespace with Sidecar Injection

> **What:** Create Bookinfo Namespace with Sidecar Injection.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Create namespace
kubectl create namespace bookinfo

# Enable automatic sidecar injection
kubectl label namespace bookinfo istio-injection=enabled

# Verify label
kubectl get namespace bookinfo --show-labels
```

#### Step 2: Deploy Bookinfo Application

> **What:** Deploy Bookinfo Application.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Deploy all services
kubectl apply -n bookinfo -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/bookinfo/platform/kube/bookinfo.yaml

# Wait for deployments
kubectl wait --for=condition=available --timeout=300s deployment --all -n bookinfo

# Verify pods have sidecars (2/2 containers)
kubectl get pods -n bookinfo
```

#### Step 3: Verify Application

> **What:** Verify Application.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Check services
kubectl get svc -n bookinfo

# Test connectivity from ratings to reviews
kubectl exec -n bookinfo deployment/ratings-v1 -c ratings -- \
  curl -s http://reviews:9080/reviews/0

# Should return JSON with review data
```

#### Step 4: Create Ingress Gateway

> **What:** Create Ingress Gateway.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: Gateway
metadata:
  name: bookinfo-gateway
spec:
  selector:
    istio: ingressgateway
  servers:
  - port:
      number: 80
      name: http
      protocol: HTTP
    hosts:
    - "*"
---
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: bookinfo
spec:
  hosts:
  - "*"
  gateways:
  - bookinfo-gateway
  http:
  - match:
    - uri:
        exact: /productpage
    - uri:
        prefix: /static
    - uri:
        exact: /login
    - uri:
        exact: /logout
    - uri:
        prefix: /api/v1/products
    route:
    - destination:
        host: productpage
        port:
          number: 9080
EOF
```

#### Step 5: Access Application

> **What:** Access Application.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Get ingress gateway external IP
export INGRESS_HOST=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
export INGRESS_PORT=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.spec.ports[?(@.name=="http2")].port}')
export GATEWAY_URL=$INGRESS_HOST:$INGRESS_PORT

# Access productpage
echo "http://$GATEWAY_URL/productpage"

# Test with curl
curl -s http://$GATEWAY_URL/productpage | grep -o "<title>.*</title>"
```

### Part 2: Traffic Routing Basics (20 minutes)

#### Step 6: Create Default Routing (All to v1)

> **What:** Create Default Routing (All to v1).
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - route:
    - destination:
        host: reviews
        subset: v1
---
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: reviews
spec:
  host: reviews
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

#### Step 7: Verify All Traffic Goes to v1

> **What:** Verify All Traffic Goes to v1.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Refresh productpage multiple times - should see no stars (v1)
for i in {1..10}; do
  curl -s http://$GATEWAY_URL/productpage | grep -c "glyphicon-star" || echo "No stars (v1)"
done
```

#### Step 8: Route Based on User Identity (A/B Testing)

> **What:** Route Based on User Identity (A/B Testing).
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  # Rule 1: jason user sees v2 (black stars)
  - match:
    - headers:
        end-user:
          exact: jason
    route:
    - destination:
        host: reviews
        subset: v2
  # Rule 2: everyone else sees v1 (no stars)
  - route:
    - destination:
        host: reviews
        subset: v1
EOF
```

#### Step 9: Test User-Based Routing

> **What:** Test User-Based Routing.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Login as jason - should see black stars (v2)
curl -s -c cookies.txt http://$GATEWAY_URL/login -d "username=jason&passwd=jason"
curl -s -b cookies.txt http://$GATEWAY_URL/productpage | grep "glyphicon-star"

# Logout and access - should see no stars (v1)
curl -s http://$GATEWAY_URL/productpage | grep -c "glyphicon-star" || echo "No stars"
```

### Part 3: Canary Deployments with Weight-Based Routing (20 minutes)

#### Step 10: 90/10 Canary Split

> **What:** 90/10 Canary Split.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - route:
    - destination:
        host: reviews
        subset: v1
      weight: 90
    - destination:
        host: reviews
        subset: v3
      weight: 10
EOF
```

#### Step 11: Verify Traffic Distribution

> **What:** Verify Traffic Distribution.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Send 100 requests and count versions
for i in {1..100}; do
  curl -s http://$GATEWAY_URL/productpage | \
    grep -o 'color="red"' && echo "v3" || echo "v1"
done | sort | uniq -c

# Expected: ~90 v1, ~10 v3
```

#### Step 12: Gradual Rollout (50/50, then 100% v3)

> **What:** Gradual Rollout (50/50, then 100% v3).
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# 50/50 split
kubectl patch -n bookinfo virtualservice reviews --type merge -p '{
  "spec": {
    "http": [{
      "route": [
        {"destination": {"host": "reviews", "subset": "v1"}, "weight": 50},
        {"destination": {"host": "reviews", "subset": "v3"}, "weight": 50}
      ]
    }]
  }
}'

# Wait 5 minutes, monitor metrics, then 100% v3
kubectl patch -n bookinfo virtualservice reviews --type merge -p '{
  "spec": {
    "http": [{
      "route": [
        {"destination": {"host": "reviews", "subset": "v3"}, "weight": 100}
      ]
    }]
  }
}'
```

### Part 4: Advanced Traffic Management (20 minutes)

#### Step 13: URI-Based Routing

> **What:** URI-Based Routing.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  # Beta users get v3
  - match:
    - uri:
        prefix: /reviews
      headers:
        user-agent:
          regex: ".*Mobile.*"
    route:
    - destination:
        host: reviews
        subset: v3
  # Default to v1
  - route:
    - destination:
        host: reviews
        subset: v1
EOF
```

#### Step 14: Traffic Mirroring (Shadow Testing)

> **What:** Traffic Mirroring (Shadow Testing).
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - route:
    - destination:
        host: reviews
        subset: v1
      weight: 100
    mirror:
      host: reviews
      subset: v3
    mirrorPercentage:
      value: 100.0
EOF
```

#### Step 15: Verify Mirroring

> **What:** Verify Mirroring.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Send request - goes to v1, mirrored to v3
curl -s http://$GATEWAY_URL/productpage > /dev/null

# Check logs of both versions
kubectl logs -n bookinfo -l app=reviews,version=v1 -c reviews --tail=5
kubectl logs -n bookinfo -l app=reviews,version=v3 -c reviews --tail=5

# Both should show the request
```

### Part 5: Timeouts and Retries (15 minutes)

#### Step 16: Configure Request Timeout

> **What:** Configure Request Timeout.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: ratings
spec:
  hosts:
  - ratings
  http:
  - route:
    - destination:
        host: ratings
        subset: v1
    timeout: 10s
---
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - route:
    - destination:
        host: reviews
        subset: v2
    timeout: 0.5s  # 500ms timeout
---
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: ratings
spec:
  host: ratings
  subsets:
  - name: v1
    labels:
      version: v1
EOF
```

#### Step 17: Inject Delay to Trigger Timeout

> **What:** Inject Delay to Trigger Timeout.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Add 2s delay to ratings service
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: ratings
spec:
  hosts:
  - ratings
  http:
  - fault:
      delay:
        percentage:
          value: 100.0
        fixedDelay: 2s
    route:
    - destination:
        host: ratings
        subset: v1
EOF

# Access productpage - reviews will timeout waiting for ratings
curl -s http://$GATEWAY_URL/productpage | grep "Sorry, product reviews are currently unavailable"
```

#### Step 18: Configure Retries

> **What:** Configure Retries.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - route:
    - destination:
        host: reviews
        subset: v2
    retries:
      attempts: 3
      perTryTimeout: 2s
      retryOn: 5xx,connect-failure,refused-stream
EOF
```

### Part 6: Circuit Breakers and Connection Pools (20 minutes)

#### Step 19: Configure Circuit Breaker

> **What:** Configure Circuit Breaker.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
cat <<EOF | kubectl apply -n bookinfo -f -
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: reviews
spec:
  host: reviews
  trafficPolicy:
    connectionPool:
      tcp:
        maxConnections: 1
      http:
        http1MaxPendingRequests: 1
        http2MaxRequests: 1
        maxRequestsPerConnection: 1
    outlierDetection:
      consecutiveErrors: 1
      interval: 1s
      baseEjectionTime: 3m
      maxEjectionPercent: 100
      minHealthPercent: 0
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

#### Step 20: Test Circuit Breaker with Load

> **What:** Test Circuit Breaker with Load.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Deploy load testing client
kubectl apply -n bookinfo -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: fortio
spec:
  containers:
  - name: fortio
    image: fortio/fortio:latest
    command: ["/usr/bin/fortio", "server"]
    ports:
    - containerPort: 8080
      name: http-fortio
    - containerPort: 8079
      name: grpc-ping
EOF

kubectl wait --for=condition=ready pod fortio -n bookinfo --timeout=300s

# Generate load - 2 concurrent connections
kubectl exec -n bookinfo fortio -- fortio load -c 2 -qps 0 -n 20 -loglevel Warning http://reviews:9080/reviews/0

# Check circuit breaker stats
kubectl exec -n bookinfo fortio -- fortio load -c 3 -qps 0 -n 30 -loglevel Warning http://reviews:9080/reviews/0 | grep "Code 503"

# View stats
kubectl exec -it $(kubectl get pod -n istio-system -l app=istiod -o jsonpath='{.items[0].metadata.name}') -n istio-system -- \
  pilot-agent request GET stats | grep reviews | grep pending
```

#### Step 21: Remove Fault Injection

> **What:** Remove Fault Injection.
> **Why:** This creates routing rules and subsets before you split, mirror, or gate service traffic.


```bash
# Clean up delays
kubectl delete -n bookinfo virtualservice ratings
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: ratings
spec:
  hosts:
  - ratings
  http:
  - route:
    - destination:
        host: ratings
        subset: v1
EOF
```

## Validation

### Test Checklist

- [ ] All pods have 2/2 containers (app + sidecar)
- [ ] Gateway accessible from external IP
- [ ] Default route to v1 works
- [ ] User-based routing (jason sees v2)
- [ ] Weight-based canary deployment (90/10 split)
- [ ] Traffic mirroring shows in logs
- [ ] Timeout triggers after 500ms
- [ ] Circuit breaker opens under load
- [ ] Retry policy attempts 3 times

### Verify Traffic Patterns

```bash
# Check VirtualServices
kubectl get virtualservice -n bookinfo

# Check DestinationRules
kubectl get destinationrule -n bookinfo

# View Istio config
istioctl analyze -n bookinfo

# Check traffic distribution in Kiali (if installed)
istioctl dashboard kiali
```

## Key Traffic Management Patterns

### 1. Canary Deployment

```yaml
http:
- route:
  - destination:
      host: reviews
      subset: v1
    weight: 90
  - destination:
      host: reviews
      subset: v2
    weight: 10
```

### 2. A/B Testing

```yaml
http:
- match:
  - headers:
      user-group:
        exact: beta
  route:
  - destination:
      host: reviews
      subset: v2
- route:
  - destination:
      host: reviews
      subset: v1
```

### 3. Dark Launch (Traffic Mirroring)

```yaml
http:
- route:
  - destination:
      host: reviews
      subset: v1
  mirror:
    host: reviews
    subset: v2
  mirrorPercentage:
    value: 100.0
```

### 4. Blue-Green Deployment

```yaml
# Initially all to blue (v1)
http:
- route:
  - destination:
      host: reviews
      subset: v1
    weight: 100

# Switch to green (v2)
http:
- route:
  - destination:
      host: reviews
      subset: v2
    weight: 100
```

## Troubleshooting

### Issue: Traffic not routing correctly

**Diagnosis**:
```bash
istioctl analyze -n bookinfo
kubectl logs -n bookinfo <pod-name> -c istio-proxy
```

**Solution**: Check VirtualService host matches service name, subsets defined in DestinationRule

### Issue: Circuit breaker not triggering

**Diagnosis**:
```bash
kubectl exec -n istio-system <istiod-pod> -- \
  pilot-agent request GET stats | grep outlier
```

**Solution**: Ensure DestinationRule applied, check connection pool limits

### Issue: Sidecar not injected

**Diagnosis**:
```bash
kubectl get namespace bookinfo --show-labels
kubectl get pods -n bookinfo -o wide
```

**Solution**: Add istio-injection=enabled label, recreate pods

## Cleanup

```bash
# Delete Bookinfo application
kubectl delete namespace bookinfo

# Or remove specific configs
kubectl delete -n bookinfo gateway bookinfo-gateway
kubectl delete -n bookinfo virtualservice --all
kubectl delete -n bookinfo destinationrule --all
```

## Advanced Exercises

### Exercise 1: Multi-Stage Canary

Implement a 4-stage canary rollout:
- Stage 1: 95% v1, 5% v2
- Stage 2: 80% v1, 20% v2
- Stage 3: 50% v1, 50% v2
- Stage 4: 100% v2

### Exercise 2: Geographic Routing

Route traffic based on geographic location:
- US users → v1 (US deployment)
- EU users → v2 (EU deployment)
- Asia users → v3 (Asia deployment)

### Exercise 3: Time-Based Routing

Route to different versions based on time:
- 9am-5pm: Production (v1)
- 5pm-9am: Testing (v2)

## Key Learnings

1. **VirtualServices** define routing rules
2. **DestinationRules** define traffic policies for subsets
3. **Weight-based routing** enables gradual rollouts
4. **Header/URI matching** enables A/B testing
5. **Traffic mirroring** tests new versions with production traffic
6. **Timeouts** prevent cascading failures
7. **Circuit breakers** protect services from overload

## Related Labs

- Lab 05-03: Istio Security (mTLS for traffic between services)
- Lab 05-04: Istio Observability (visualize traffic in Kiali)
- Lab 05-05: Istio Resilience (fault injection, chaos testing)

## References

- [Istio Traffic Management](https://istio.io/latest/docs/concepts/traffic-management/)
- [VirtualService API Reference](https://istio.io/latest/docs/reference/config/networking/virtual-service/)
- [DestinationRule API Reference](https://istio.io/latest/docs/reference/config/networking/destination-rule/)
- [Canary Deployments with Istio](https://istio.io/latest/docs/tasks/traffic-management/traffic-shifting/)
