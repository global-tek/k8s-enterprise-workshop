# Lab 05: Istio Resilience - Fault Injection and Chaos Engineering

## Lab Overview

Build resilient microservices using Istio's fault injection, circuit breakers, outlier detection, retry policies, and timeout configurations. Learn chaos engineering principles to test system reliability.

## Learning Objectives

- Inject faults (delays and errors) to test resilience
- Configure circuit breakers with connection pooling
- Implement outlier detection for unhealthy instances
- Tune retry and timeout policies
- Practice chaos engineering methodologies
- Build failure-resistant microservices architectures

## Prerequisites

- Completed Lab 05-01: Istio Installation
- Completed Lab 05-02: Traffic Management
- Completed Lab 05-04: Observability (recommended)
- Bookinfo application deployed
- Kiali/Grafana for visualization

## Duration

90 minutes

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│           Resilience Patterns in Istio                     │
└────────────────────────────────────────────────────────────┘

     Client Request
          │
          ▼
     ┌─────────┐
     │ Ingress │
     │ Gateway │
     └────┬────┘
          │ Timeout: 10s
          │ Retries: 3
          ▼
     ┌────────────┐
     │ ProductPage│ ───────────┐
     │   +Envoy   │            │
     └─────┬──────┘            │
           │                   │ Circuit Breaker
           │                   │ - MaxConnections: 1
           │                   │ - MaxPendingReqs: 1
           │                   │ - ConsecutiveErrors: 1
           ▼                   ▼
     ┌──────────────────────────────┐
     │      Reviews Service         │
     │  ┌──────┐ ┌──────┐ ┌──────┐ │
     │  │ v1   │ │ v2   │ │ v3   │ │
     │  │Envoy │ │Envoy │ │Envoy │ │
     │  └──────┘ └──────┘ └──────┘ │
     │     │        │        │      │
     │     │        │        │      │
     └─────┼────────┼────────┼──────┘
           │        │        │
           │ Fault Injection:
           │ - 50% delay 5s
           │ - 10% HTTP 500
           │
           │ Outlier Detection:
           │ - Check every 10s
           │ - Eject if 5 errors
           │ - Eject for 30s
           │
           ▼
     ┌─────────┐
     │ Ratings │
     │ +Envoy  │
     └─────────┘

Resilience Layers:
┌──────────┬──────────┬──────────┬──────────┐
│ Network  │ Instance │ Service  │ Request  │
│ Timeouts │ Outliers │ Breaker  │ Retries  │
└──────────┴──────────┴──────────┴──────────┘
```

## Lab Steps

### Part 1: Fault Injection - Delays (20 minutes)

#### Step 1: Inject Network Latency

> **What:** Inject Network Latency.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Inject 5s delay to 50% of requests to reviews:v2
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - match:
    - headers:
        end-user:
          exact: jason
    fault:
      delay:
        percentage:
          value: 50.0
        fixedDelay: 5s
    route:
    - destination:
        host: reviews
        subset: v2
  - route:
    - destination:
        host: reviews
        subset: v1
EOF
```

#### Step 2: Test Delay Behavior

> **What:** Test Delay Behavior.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Get gateway URL
export GATEWAY_URL=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Test without delay (normal user)
time curl -s http://$GATEWAY_URL/productpage > /dev/null
# Should complete in ~1s

# Test with delay (as jason)
time curl -s -c cookies.txt -b cookies.txt \
  -d "username=jason&passwd=" \
  http://$GATEWAY_URL/login
time curl -s -b cookies.txt http://$GATEWAY_URL/productpage > /dev/null
# Should complete in ~5s (50% chance)

# Run multiple times to hit the 50% probability
for i in {1..10}; do
  echo "Request $i:"
  time curl -s -b cookies.txt http://$GATEWAY_URL/productpage > /dev/null
done
```

#### Step 3: Test Downstream Timeout

> **What:** Test Downstream Timeout.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Product page has default timeout of 10s
# Reviews service calls ratings with 2.5s timeout
# Let's inject longer delay to trigger timeout

kubectl apply -n bookinfo -f - <<EOF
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
        fixedDelay: 3s
    route:
    - destination:
        host: ratings
        subset: v1
EOF

# Test - reviews will timeout when calling ratings
curl -s http://$GATEWAY_URL/productpage -b cookies.txt | grep -i "error\|unavailable\|timeout"
```

#### Step 4: Configure Upstream Timeout

> **What:** Configure Upstream Timeout.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Set explicit timeout for reviews service
kubectl apply -n bookinfo -f - <<EOF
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
    timeout: 1s
EOF

# Productpage → Reviews (1s timeout) → Ratings (3s delay)
# Reviews will timeout after 1s
curl -s http://$GATEWAY_URL/productpage | grep -i "reviews"
# Should show "Sorry, product reviews are currently unavailable"
```

### Part 2: Fault Injection - Errors (20 minutes)

#### Step 5: Inject HTTP Errors

> **What:** Inject HTTP Errors.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Inject 500 error to 10% of requests
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: ratings
spec:
  hosts:
  - ratings
  http:
  - fault:
      abort:
        percentage:
          value: 10.0
        httpStatus: 500
    route:
    - destination:
        host: ratings
        subset: v1
EOF

# Test multiple times
for i in {1..20}; do
  STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://$GATEWAY_URL/productpage)
  echo "Request $i: HTTP $STATUS"
  sleep 0.5
done
```

#### Step 6: Combine Delay and Error

> **What:** Combine Delay and Error.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# 50% delay + 10% error
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - match:
    - headers:
        end-user:
          exact: jason
    fault:
      delay:
        percentage:
          value: 50.0
        fixedDelay: 2s
      abort:
        percentage:
          value: 10.0
        httpStatus: 503
    route:
    - destination:
        host: reviews
        subset: v2
  - route:
    - destination:
        host: reviews
        subset: v1
EOF

# Test - some requests slow, some fail
for i in {1..10}; do
  echo -n "Request $i: "
  time curl -s -b cookies.txt http://$GATEWAY_URL/productpage -o /dev/null
done
```

#### Step 7: Monitor Errors in Kiali

> **What:** Monitor Errors in Kiali.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Open Kiali
istioctl dashboard kiali

# Navigate to Graph → bookinfo namespace
# Enable "Response Time" and "Badge" displays
# Observe:
# - Increased response time (due to delays)
# - Red edges (indicating errors)
# - Degraded status badges
```

### Part 3: Retry Policies (15 minutes)

#### Step 8: Configure Retry Logic

> **What:** Configure Retry Logic.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Remove fault injection first
kubectl delete virtualservice reviews -n bookinfo
kubectl delete virtualservice ratings -n bookinfo

# Create unreliable ratings service (50% failure rate)
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: ratings
spec:
  hosts:
  - ratings
  http:
  - fault:
      abort:
        percentage:
          value: 50.0
        httpStatus: 500
    route:
    - destination:
        host: ratings
        subset: v1
EOF

# Configure retry policy
kubectl apply -n bookinfo -f - <<EOF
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
      retryOn: 5xx,reset,connect-failure,refused-stream
EOF
```

#### Step 9: Test Retry Behavior

> **What:** Test Retry Behavior.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Without retry, ~50% success rate
# With 3 retries, success rate should be ~87.5% (1 - 0.5^3)

for i in {1..20}; do
  curl -s http://$GATEWAY_URL/productpage | grep -q "ratings"
  if [ $? -eq 0 ]; then
    echo "Request $i: SUCCESS (ratings displayed)"
  else
    echo "Request $i: FAILED (no ratings)"
  fi
  sleep 0.5
done
```

#### Step 10: View Retry Attempts

> **What:** View Retry Attempts.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Check Envoy stats for retries
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=reviews,version=v2 -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- curl -s localhost:15000/stats | grep -i retry

# Key metrics:
# - upstream_rq_retry: Total retry attempts
# - upstream_rq_retry_success: Successful retries
# - upstream_rq_retry_overflow: Retries exceeding limit
```

### Part 4: Circuit Breakers (20 minutes)

#### Step 11: Configure Connection Pool

> **What:** Configure Connection Pool.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Remove previous configs
kubectl delete virtualservice reviews -n bookinfo
kubectl delete virtualservice ratings -n bookinfo

# Create DestinationRule with circuit breaker
kubectl apply -n bookinfo -f - <<EOF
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
    trafficPolicy:
      connectionPool:
        tcp:
          maxConnections: 1
        http:
          http1MaxPendingRequests: 1
          maxRequestsPerConnection: 1
      outlierDetection:
        consecutiveErrors: 1
        interval: 1s
        baseEjectionTime: 30s
        maxEjectionPercent: 100
EOF
```

#### Step 12: Trigger Circuit Breaker

> **What:** Trigger Circuit Breaker.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Deploy Fortio load testing tool
kubectl apply -n bookinfo -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: fortio
spec:
  containers:
  - name: fortio
    image: fortio/fortio:latest
    imagePullPolicy: IfNotPresent
    ports:
    - containerPort: 8080
      name: http-fortio
    - containerPort: 8079
      name: grpc-ping
EOF

kubectl wait --for=condition=ready pod/fortio -n bookinfo

# Send load with 2 concurrent connections (exceeds maxConnections: 1)
kubectl exec -n bookinfo fortio -- fortio load -c 2 -qps 0 -n 100 -loglevel Warning \
  http://reviews:9080/reviews/0

# Expected output:
# - Some requests succeed (200 OK)
# - Some requests fail with 503 (circuit open)
```

#### Step 13: Analyze Circuit Breaker Stats

> **What:** Analyze Circuit Breaker Stats.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Check Envoy circuit breaker stats
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- curl -s localhost:15000/stats | grep reviews | grep -E 'pending|overflow'

# Key metrics:
# - upstream_rq_pending_overflow: Requests rejected due to circuit breaker
# - upstream_cx_overflow: Connections rejected
# - upstream_rq_retry_overflow: Retries rejected

# View circuit breaker status
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- curl -s localhost:15000/clusters | grep reviews
```

#### Step 14: Monitor in Grafana

> **What:** Monitor in Grafana.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Open Grafana Istio Workload dashboard
istioctl dashboard grafana

# Select reviews-v2 workload
# Observe:
# - Connection overflow
# - HTTP 503 responses
# - Circuit breaker triggers
```

### Part 5: Outlier Detection (15 minutes)

#### Step 15: Deploy Unhealthy Instances

> **What:** Deploy Unhealthy Instances.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Scale reviews-v2 to 3 replicas
kubectl scale deployment reviews-v2 -n bookinfo --replicas=3
kubectl wait --for=condition=available deployment/reviews-v2 -n bookinfo

# Simulate one unhealthy instance (returns 500 errors)
UNHEALTHY_POD=$(kubectl get pods -n bookinfo -l app=reviews,version=v2 -o jsonpath='{.items[0].metadata.name}')

# Mark pod as unhealthy by injecting errors via VirtualService
# (In reality, app code would fail)
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: reviews
spec:
  host: reviews
  subsets:
  - name: v2
    labels:
      version: v2
    trafficPolicy:
      outlierDetection:
        consecutive5xxErrors: 5
        interval: 30s
        baseEjectionTime: 30s
        maxEjectionPercent: 50
        minHealthPercent: 40
EOF
```

#### Step 16: Trigger Outlier Detection

> **What:** Trigger Outlier Detection.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Send requests to trigger ejection
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  httpRoute:
  - route:
    - destination:
        host: reviews
        subset: v2
EOF

# Inject errors to simulate unhealthy pod
# (This is demo - normally app itself fails)
kubectl exec -n bookinfo $UNHEALTHY_POD -c reviews -- wget -q -O- http://localhost:9080/health
```

#### Step 17: Verify Outlier Ejection

> **What:** Verify Outlier Ejection.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Check Envoy stats
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- curl -s localhost:15000/clusters | grep reviews

# Look for:
# - health_flags: healthy vs degraded
# - outlier_detection: ejection stats

# View ejection events
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- curl -s localhost:15000/stats | grep outlier_detection

# Metrics:
# - outlier_detection.ejections_active: Currently ejected instances
# - outlier_detection.ejections_total: Total ejections
```

### Part 6: Chaos Engineering (20 minutes)

#### Step 18: Planned Chaos Experiment

> **What:** Planned Chaos Experiment.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


**Hypothesis**: System should remain available when reviews:v2 experiences 50% error rate

**Blast Radius**: Limited to jason user only

**Rollback Plan**: Delete VirtualService

```bash
# 1. Establish baseline
for i in {1..20}; do
  curl -s -b cookies.txt http://$GATEWAY_URL/productpage | grep -q "reviews"
  if [ $? -eq 0 ]; then echo "✓"; else echo "✗"; fi
done
# Should be 100% success

# 2. Inject chaos
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - match:
    - headers:
        end-user:
          exact: jason
    fault:
      abort:
        percentage:
          value: 50.0
        httpStatus: 503
    route:
    - destination:
        host: reviews
        subset: v2
  - route:
    - destination:
        host: reviews
        subset: v1
EOF

# 3. Measure impact
echo "Testing as jason (chaos injected):"
for i in {1..20}; do
  curl -s -b cookies.txt http://$GATEWAY_URL/productpage | grep -q "reviews"
  if [ $? -eq 0 ]; then echo "✓"; else echo "✗"; fi
  sleep 0.5
done

echo "Testing as anonymous (no chaos):"
for i in {1..20}; do
  curl -s http://$GATEWAY_URL/productpage | grep -q "reviews"
  if [ $? -eq 0 ]; then echo "✓"; else echo "✗"; fi
  sleep 0.5
done

# 4. Analyze results
# Monitor in Kiali:
istioctl dashboard kiali
# - Check success rate for jason vs others
# - Verify blast radius limited to jason

# 5. Rollback
kubectl delete virtualservice reviews -n bookinfo
```

#### Step 19: Cascading Failure Scenario

> **What:** Cascading Failure Scenario.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Simulate ratings service outage
kubectl apply -n bookinfo -f - <<EOF
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: ratings
spec:
  hosts:
  - ratings
  http:
  - fault:
      abort:
        percentage:
          value: 100.0
        httpStatus: 503
    route:
    - destination:
        host: ratings
        subset: v1
EOF

# Observe cascade:
# 1. Ratings returns 503
# 2. Reviews retries (if configured)
# 3. Reviews eventually fails
# 4. Productpage shows degraded experience

# Test graceful degradation
curl -s http://$GATEWAY_URL/productpage | grep -i "reviews"
# Should show partial content, not complete failure

# Verify with Jaeger trace
istioctl dashboard jaeger
```

#### Step 20: Pod Termination Chaos

> **What:** Pod Termination Chaos.
> **Why:** This adds fault injection and retry controls before you validate failure handling.


```bash
# Randomly kill pods to test resilience
REVIEWS_POD=$(kubectl get pod -n bookinfo -l app=reviews,version=v2 -o jsonpath='{.items[0].metadata.name}')

# Generate background load
kubectl exec -n bookinfo fortio -- fortio load -c 5 -qps 10 -t 60s -loglevel Warning \
  http://reviews:9080/reviews/0 &

# Kill pod during load
sleep 10
kubectl delete pod $REVIEWS_POD -n bookinfo

# Monitor in Kiali:
# - Observe brief spike in errors
# - Watch Kubernetes recreate pod
# - Traffic should automatically shift to healthy pods

# Check error rate
# Should be minimal due to:
# - Multiple replicas
# - Automatic health checks
# - Outlier detection
```

## Validation

### Resilience Checklist

- [ ] Fault injection (delays and errors) working
- [ ] Timeouts configured and enforced
- [ ] Retry policies reducing error rate
- [ ] Circuit breaker preventing cascading failures
- [ ] Outlier detection ejecting unhealthy instances
- [ ] System degrades gracefully under failure
- [ ] Blast radius limited during chaos experiments

### Test Resilience Score

```bash
# Run comprehensive test
cat <<'EOF' > test-resilience.sh
#!/bin/bash

GATEWAY_URL="${GATEWAY_URL:-http://localhost}"
TOTAL=100
SUCCESS=0

echo "Running $TOTAL requests..."
for i in $(seq 1 $TOTAL); do
  STATUS=$(curl -s -o /dev/null -w "%{http_code}" $GATEWAY_URL/productpage)
  if [ "$STATUS" = "200" ]; then
    ((SUCCESS++))
  fi
done

SUCCESS_RATE=$(echo "scale=2; $SUCCESS * 100 / $TOTAL" | bc)
echo "Success Rate: $SUCCESS_RATE%"

if (( $(echo "$SUCCESS_RATE >= 99" | bc -l) )); then
  echo "✓ Excellent resilience"
elif (( $(echo "$SUCCESS_RATE >= 95" | bc -l) )); then
  echo "✓ Good resilience"
elif (( $(echo "$SUCCESS_RATE >= 90" | bc -l) )); then
  echo "⚠ Acceptable resilience"
else
  echo "✗ Poor resilience - investigate failures"
fi
EOF

chmod +x test-resilience.sh
./test-resilience.sh
```

## Cleanup

```bash
# Remove fault injection
kubectl delete virtualservice reviews -n bookinfo
kubectl delete virtualservice ratings -n bookinfo

# Reset destination rules
kubectl apply -n bookinfo -f - <<EOF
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

# Scale down replicas
kubectl scale deployment reviews-v2 -n bookinfo --replicas=1

# Delete fortio
kubectl delete pod fortio -n bookinfo
```

## Advanced Exercises

### Exercise 1: Bulkhead Pattern

Implement resource isolation:
- Limit thread pools per service
- Configure separate connection pools
- Test isolation under load

### Exercise 2: Adaptive Circuit Breaker

Create dynamic circuit breaker:
- Use Envoy filters for custom logic
- Adjust thresholds based on error rate
- Implement half-open state

### Exercise 3: Game Day Exercise

Full chaos engineering scenario:
1. Define SLO (e.g., 99.9% availability)
2. Inject multiple failures simultaneously
3. Measure SLO compliance
4. Document learnings

## Key Learnings

1. **Fault injection** enables testing without crashing services
2. **Timeouts** prevent slow requests from blocking resources
3. **Retries** improve reliability but can amplify load
4. **Circuit breakers** fail fast to prevent cascading failures
5. **Outlier detection** removes unhealthy instances automatically
6. **Chaos engineering** builds confidence through controlled experiments
7. **Graceful degradation** maintains partial functionality during failures

## Resilience Patterns Summary

| Pattern | Purpose | Configuration |
|---------|---------|---------------|
| **Timeout** | Prevent slow requests | VirtualService.timeout |
| **Retry** | Recover from transient failures | VirtualService.retries |
| **Circuit Breaker** | Fail fast, prevent cascade | DestinationRule.connectionPool |
| **Outlier Detection** | Remove unhealthy instances | DestinationRule.outlierDetection |
| **Rate Limiting** | Protect from overload | EnvoyFilter (advanced) |
| **Bulkhead** | Resource isolation | Connection pool limits |

## Related Labs

- Lab 05-02: Traffic Management (canary with circuit breaker)
- Lab 05-04: Observability (monitor resilience metrics)
- Module 07: Disaster Recovery (cluster-level resilience)

## References

- [Istio Resilience](https://istio.io/latest/docs/tasks/traffic-management/circuit-breaking/)
- [Envoy Circuit Breakers](https://www.envoyproxy.io/docs/envoy/latest/intro/arch_overview/upstream/circuit_breaking)
- [Chaos Engineering](https://principlesofchaos.org/)
- [Release It! by Michael Nygard](https://pragprog.com/titles/mnee2/release-it-second-edition/)
