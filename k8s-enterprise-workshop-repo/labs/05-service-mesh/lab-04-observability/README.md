# Lab 04: Istio Observability - Metrics, Logs, and Distributed Tracing

## Lab Overview

Master Istio's observability features including metrics collection with Prometheus, visualization with Grafana and Kiali, distributed tracing with Jaeger, and access logging for comprehensive service mesh monitoring.

## Learning Objectives

- Configure Prometheus for metrics collection from Envoy sidecars
- Create service mesh dashboards in Grafana
- Visualize service topology with Kiali
- Implement distributed tracing with Jaeger
- Configure access logs for debugging
- Monitor golden signals (latency, traffic, errors, saturation)
- Set up alerts for service mesh health

## Prerequisites

- Completed Lab 05-01: Istio Installation
- Completed Lab 05-02: Traffic Management
- Istio control plane with observability addons
- Bookinfo application deployed

## Duration

90 minutes

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│                 Observability Stack                         │
└────────────────────────────────────────────────────────────┘

                    Service Mesh
     ┌─────────┐         ┌─────────┐         ┌─────────┐
     │ProductPg│         │ Reviews │         │ Ratings │
     │ +Envoy  │────────►│ +Envoy  │────────►│ +Envoy  │
     └────┬────┘         └────┬────┘         └────┬────┘
          │                   │                   │
          │ Metrics           │ Metrics           │ Metrics
          │ Traces            │ Traces            │ Traces
          │ Logs              │ Logs              │ Logs
          │                   │                   │
          └───────────────────┼───────────────────┘
                              │
                              ▼
              ┌───────────────────────────────┐
              │  Collection & Aggregation     │
              └───────────────────────────────┘
                              │
         ┌────────────────────┼────────────────────┐
         │                    │                    │
         ▼                    ▼                    ▼
┌────────────────┐   ┌────────────────┐   ┌────────────────┐
│  Prometheus    │   │     Jaeger     │   │      Logs      │
│                │   │                │   │   (stdout)     │
│ - Request rate │   │ - Trace spans  │   │                │
│ - Error rate   │   │ - Latency      │   │ - Access logs  │
│ - Duration     │   │ - Dependencies │   │ - Error logs   │
│ - Saturation   │   │                │   │                │
└────────┬───────┘   └────────┬───────┘   └────────────────┘
         │                    │
         │                    │
         ▼                    ▼
┌────────────────┐   ┌────────────────┐
│    Grafana     │   │     Kiali      │
│                │   │                │
│ - Dashboards   │   │ - Service Graph│
│ - Alerts       │   │ - Health Score │
│ - Metrics viz  │   │ - Config Vaidtn│
└────────────────┘   └────────────────┘

Observability Pillars:
┌──────────┬──────────┬──────────┬──────────┐
│ Metrics  │  Traces  │   Logs   │ Topology │
│ (What)   │  (Why)   │ (Detail) │ (Where)  │
└──────────┴──────────┴──────────┴──────────┘
```

## Lab Steps

### Part 1: Deploy Observability Stack (15 minutes)

#### Step 1: Install Observability Addons

> **What:** Install Observability Addons.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Install Prometheus
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/prometheus.yaml

# Install Grafana
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/grafana.yaml

# Install Kiali
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/kiali.yaml

# Install Jaeger
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/jaeger.yaml

# Wait for deployments
kubectl wait --for=condition=available --timeout=300s \
  deployment/prometheus -n istio-system
kubectl wait --for=condition=available --timeout=300s \
  deployment/grafana -n istio-system
kubectl wait --for=condition=available --timeout=300s \
  deployment/kiali -n istio-system
kubectl wait --for=condition=available --timeout=300s \
  deployment/jaeger -n istio-system

# Verify
kubectl get pods -n istio-system
```

#### Step 2: Access Dashboards

> **What:** Access Dashboards.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Kiali (Service Graph)
istioctl dashboard kiali &

# Grafana (Metrics)
istioctl dashboard grafana &

# Jaeger (Traces)
istioctl dashboard jaeger &

# Prometheus (Raw Metrics)
istioctl dashboard prometheus &

# Or expose via port-forward manually
kubectl port-forward -n istio-system svc/kiali 20001:20001 &
kubectl port-forward -n istio-system svc/grafana 3000:3000 &
kubectl port-forward -n istio-system svc/jaeger 16686:16686 &

# Access at:
# Kiali:      http://localhost:20001
# Grafana:    http://localhost:3000
# Jaeger:     http://localhost:16686
# Prometheus: http://localhost:9090
```

### Part 2: Explore Kiali Service Graph (15 minutes)

#### Step 3: Generate Traffic

> **What:** Generate Traffic.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Get gateway URL
export INGRESS_HOST=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
export GATEWAY_URL=$INGRESS_HOST

# Generate continuous traffic
while true; do
  curl -s http://$GATEWAY_URL/productpage > /dev/null
  sleep 0.5
done &

TRAFFIC_PID=$!
echo "Traffic generator PID: $TRAFFIC_PID"
```

#### Step 4: Navigate Kiali

> **What:** Navigate Kiali.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


1. Open Kiali: http://localhost:20001
2. Click **Graph** in left menu
3. Select **bookinfo** namespace
4. Choose **Versioned app graph**
5. Enable display options:
   - Traffic Animation
   - Service Nodes
   - Response Time
   - Request Percentage
   - Security (mTLS badge)

*Observe:*
- Service dependencies
- Traffic flow direction
- Request success/error rates
- Response times
- mTLS indicators

#### Step 5: Analyze Service Health

> **What:** Analyze Service Health.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


1. Click **Applications** → **reviews**
2. View **Inbound Metrics**:
   - Request volume
   - Request duration
   - Request size
3. Click **Workloads** tab
4. Explore **Logs** for a pod
5. View **Envoy** stats

### Part 3: Prometheus Metrics (20 minutes)

#### Step 6: Query Istio Metrics

> **What:** Query Istio Metrics.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Open Prometheus UI
istioctl dashboard prometheus

# Or query via API
kubectl port-forward -n istio-system svc/prometheus 9090:9090 &
```

**Sample PromQL Queries:**

```promql
# 1. Total requests to reviews service
istio_requests_total{destination_service=~"reviews.*"}

# 2. Request rate (requests per second)
rate(istio_requests_total{destination_service=~"reviews.*"}[5m])

# 3. Error rate (5xx responses)
rate(istio_requests_total{destination_service=~"reviews.*",response_code=~"5.."}[5m])

# 4. Request duration (99th percentile)
histogram_quantile(0.99,
  rate(istio_request_duration_milliseconds_bucket{destination_service=~"reviews.*"}[5m])
)

# 5. Success rate
sum(rate(istio_requests_total{destination_service=~"reviews.*",response_code!~"5.."}[5m]))
/
sum(rate(istio_requests_total{destination_service=~"reviews.*"}[5m]))

# 6. Incoming request size
istio_request_bytes_bucket{destination_service=~"reviews.*"}

# 7. Connections to service
istio_tcp_connections_opened_total{destination_service=~"reviews.*"}

# 8. Envoy memory usage
envoy_server_memory_allocated_bytes
```

#### Step 7: Inspect Service Mesh Metrics

> **What:** Inspect Service Mesh Metrics.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# View all available Istio metrics
curl -s http://localhost:9090/api/v1/label/__name__/values | jq -r '.data[]' | grep istio

# Key metric families:
# - istio_requests_total (counter)
# - istio_request_duration_milliseconds (histogram)
# - istio_request_bytes (histogram)
# - istio_response_bytes (histogram)
# - istio_tcp_* (TCP metrics)
```

### Part 4: Grafana Dashboards (20 minutes)

#### Step 8: Explore Pre-built Dashboards

> **What:** Explore Pre-built Dashboards.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Open Grafana
istioctl dashboard grafana
```

Navigate to these dashboards:

**1. Istio Mesh Dashboard**
- Global request volume
- Global success rate
- 4xx and 5xx error rates

**2. Istio Service Dashboard**
- Select service: `reviews.bookinfo.svc.cluster.local`
- View:
  - Client Request Volume
  - Client Success Rate
  - Client Request Duration
  - Server Request Volume
  - Server Success Rate

**3. Istio Workload Dashboard**
- Select workload: `reviews-v1`
- View:
  - Incoming Request Volume
  - Incoming Success Rate
  - Incoming Duration
  - Memory usage
  - CPU usage

**4. Istio Performance Dashboard**
- Pilot metrics
- Envoy proxy performance
- Control plane health

#### Step 9: Create Custom Dashboard

> **What:** Create Custom Dashboard.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


1. Click **+** → **Dashboard** → **Add new panel**
2. Select **Prometheus** as data source
3. Add query:
   ```promql
   rate(istio_requests_total{destination_service=~"reviews.*"}[5m])
   ```
4. Set title: "Reviews Service Request Rate"
5. Click **Apply**

Add more panels for:
- Error rate
- P99 latency
- Request size distribution

#### Step 10: Configure Alerts

> **What:** Configure Alerts.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Create PrometheusRule for alerting
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: istio-alerts
  namespace: istio-system
spec:
  groups:
  - name: istio
    interval: 30s
    rules:
    - alert: High5xxErrorRate
      expr: |
        rate(istio_requests_total{response_code=~"5.."}[5m])
        /
        rate(istio_requests_total[5m])
        > 0.05
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High 5xx error rate detected"
        description: "{{ \$labels.destination_service }} has {{ \$value | humanizePercentage }} error rate"
    
    - alert: HighRequestLatency
      expr: |
        histogram_quantile(0.99,
          rate(istio_request_duration_milliseconds_bucket[5m])
        ) > 1000
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High request latency detected"
        description: "P99 latency is {{ \$value }}ms"
    
    - alert: ServiceDown
      expr: |
        absent(up{job="envoy-stats"} == 1)
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "Service is down"
        description: "Envoy sidecar not reporting metrics"
EOF
```

### Part 5: Distributed Tracing with Jaeger (20 minutes)

#### Step 11: Configure Tracing

> **What:** Configure Tracing.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Verify tracing configuration in Istio
kubectl get configmap istio -n istio-system -o yaml | grep -A 10 tracing

# Enable tracing for all services (should be enabled by default)
# Sampling rate is configured in Istio installation
```

#### Step 12: Generate Traced Requests

> **What:** Generate Traced Requests.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Make requests with custom headers for tracing
for i in {1..20}; do
  curl -s http://$GATEWAY_URL/productpage \
    -H "x-request-id: $(uuidgen)" \
    -H "user-agent: TracingClient/1.0" > /dev/null
  sleep 1
done
```

#### Step 13: Explore Traces in Jaeger

> **What:** Explore Traces in Jaeger.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Open Jaeger UI
istioctl dashboard jaeger
# Or: http://localhost:16686
```

**Navigate Jaeger:**

1. **Service dropdown**: Select `istio-ingressgateway`
2. **Operation**: Select `productpage.bookinfo`
3. Click **Find Traces**

**Analyze a trace:**
- Total duration
- Number of spans
- Services involved
- Latency breakdown by service
- Errors (if any)

Click on a trace to see:
- Span timeline (Gantt chart)
- Service call hierarchy
- Tags and logs per span
- Bottlenecks

#### Step 14: Trace a Slow Request

> **What:** Trace a Slow Request.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Inject 2s delay in ratings service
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
        fixedDelay: 2s
    route:
    - destination:
        host: ratings
        subset: v1
EOF

# Make request
curl -s http://$GATEWAY_URL/productpage -H "x-request-id: slow-trace-$(uuidgen)" > /dev/null

# Find trace in Jaeger
# Search for traces with duration > 2s
# Observe the delay in ratings service span
```

#### Step 15: Trace Error Propagation

> **What:** Trace Error Propagation.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Inject HTTP 500 error in ratings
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
        httpStatus: 500
    route:
    - destination:
        host: ratings
        subset: v1
EOF

# Make request
curl -s http://$GATEWAY_URL/productpage -H "x-request-id: error-trace-$(uuidgen)"

# In Jaeger:
# - Filter by tag: error=true
# - See error propagation through services
# - Observe error tags on spans
```

### Part 6: Access Logs (15 minutes)

#### Step 16: Enable Access Logging

> **What:** Enable Access Logging.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# Enable access logs for all proxies
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: istio
  namespace: istio-system
data:
  mesh: |-
    accessLogFile: /dev/stdout
    accessLogEncoding: JSON
    accessLogFormat: |
      {
        "start_time": "%START_TIME%",
        "method": "%REQ(:METHOD)%",
        "path": "%REQ(X-ENVOY-ORIGINAL-PATH?:PATH)%",
        "protocol": "%PROTOCOL%",
        "response_code": "%RESPONSE_CODE%",
        "response_flags": "%RESPONSE_FLAGS%",
        "bytes_received": "%BYTES_RECEIVED%",
        "bytes_sent": "%BYTES_SENT%",
        "duration": "%DURATION%",
        "upstream_service_time": "%RESP(X-ENVOY-UPSTREAM-SERVICE-TIME)%",
        "x_forwarded_for": "%REQ(X-FORWARDED-FOR)%",
        "user_agent": "%REQ(USER-AGENT)%",
        "request_id": "%REQ(X-REQUEST-ID)%",
        "authority": "%REQ(:AUTHORITY)%",
        "upstream_host": "%UPSTREAM_HOST%",
        "upstream_cluster": "%UPSTREAM_CLUSTER%"
      }
EOF

# Restart Istio to apply changes
kubectl rollout restart deployment/istiod -n istio-system
kubectl rollout status deployment/istiod -n istio-system
```

#### Step 17: View Access Logs

> **What:** View Access Logs.
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# View logs from productpage pod
kubectl logs -n bookinfo -l app=productpage -c istio-proxy --tail=20

# Filter for specific request
kubectl logs -n bookinfo -l app=productpage -c istio-proxy | grep "x-request-id"

# Parse JSON logs
kubectl logs -n bookinfo -l app=productpage -c istio-proxy --tail=10 | jq '.response_code'
```

#### Step 18: Stream Logs to Loki (Optional)

> **What:** Stream Logs to Loki (Optional).
> **Why:** This adds mesh telemetry before you analyze topology, metrics, and traces.


```bash
# If Loki deployed from Lab 04-02
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: promtail-istio
  namespace: istio-system
data:
  promtail.yaml: |
    server:
      http_listen_port: 9080
    
    clients:
      - url: http://loki.monitoring:3100/loki/api/v1/push
    
    positions:
      filename: /tmp/positions.yaml
    
    scrape_configs:
      - job_name: istio-access-logs
        kubernetes_sd_configs:
        - role: pod
          namespaces:
            names:
            - bookinfo
        relabel_configs:
        - source_labels: [__meta_kubernetes_pod_container_name]
          regex: istio-proxy
          action: keep
        - source_labels: [__meta_kubernetes_pod_label_app]
          target_label: app
        pipeline_stages:
        - json:
            expressions:
              response_code: response_code
              duration: duration
              path: path
---
# Deploy Promtail DaemonSet
# (Simplified - use Helm chart in production)
EOF
```

## Golden Signals Monitoring

### Latency

```promql
# P50, P90, P99 latencies
histogram_quantile(0.50, rate(istio_request_duration_milliseconds_bucket[5m]))
histogram_quantile(0.90, rate(istio_request_duration_milliseconds_bucket[5m]))
histogram_quantile(0.99, rate(istio_request_duration_milliseconds_bucket[5m]))
```

### Traffic

```promql
# Requests per second
rate(istio_requests_total[5m])

# By destination service
sum(rate(istio_requests_total[5m])) by (destination_service_name)
```

### Errors

```promql
# Error rate (%)
sum(rate(istio_requests_total{response_code=~"5.."}[5m]))
/
sum(rate(istio_requests_total[5m]))
* 100

# 4xx client errors
rate(istio_requests_total{response_code=~"4.."}[5m])
```

### Saturation

```promql
# Active connections
istio_tcp_connections_opened_total - istio_tcp_connections_closed_total

# Pending requests
envoy_http_downstream_rq_active

# Memory usage
container_memory_usage_bytes{container="istio-proxy"}
```

## Validation

### Observability Checklist

- [ ] Prometheus scraping Envoy metrics
- [ ] Grafana dashboards showing service metrics
- [ ] Kiali displaying service graph
- [ ] Jaeger collecting distributed traces
- [ ] Access logs visible in pod logs
- [ ] Custom dashboard created
- [ ] Alerts configured for errors and latency
- [ ] Traces showing request flow across services

### Verify Metrics Collection

```bash
# Check Prometheus targets
kubectl port-forward -n istio-system svc/prometheus 9090:9090 &
# Visit: http://localhost:9090/targets
# All Istio targets should be "UP"

# Check metrics exist
curl -s http://localhost:9090/api/v1/query?query=istio_requests_total | jq '.data.result | length'
# Should return > 0
```

## Troubleshooting

### Issue: No metrics in Prometheus

**Diagnosis**:
```bash
kubectl get servicemonitor -n istio-system
kubectl logs -n istio-system deployment/prometheus
```

**Solution**: Ensure Envoy sidecars annotated with `prometheus.io/scrape: "true"`

### Issue: Traces not showing in Jaeger

**Diagnosis**:
```bash
kubectl logs -n istio-system deployment/jaeger
kubectl get svc -n istio-system jaeger-collector
```

**Solution**: Verify sampling rate in Istio config, ensure Zipkin endpoint configured

### Issue: Kiali shows "No graph data"

**Diagnosis**:
```bash
kubectl logs -n istio-system deployment/kiali
```

**Solution**: Generate traffic, ensure Prometheus accessible from Kiali, check namespace selection

## Cleanup

```bash
# Stop traffic generator
kill $TRAFFIC_PID

# Remove fault injection
kubectl delete virtualservice ratings -n bookinfo

# Keep observability stack for future labs
# Or delete with:
kubectl delete -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/prometheus.yaml
kubectl delete -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/grafana.yaml
kubectl delete -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/kiali.yaml
kubectl delete -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/jaeger.yaml
```

## Advanced Exercises

### Exercise 1: Custom Metrics

Create custom Envoy stats:
- Add custom headers
- Track specific HTTP paths
- Monitor custom business metrics

### Exercise 2: Multi-Cluster Observability

Federate Prometheus across clusters:
- Deploy Thanos
- Centralize metrics from multiple meshes
- Create global service graph

### Exercise 3: SLO Monitoring

Implement SLO dashboards:
- Define SLI (Service Level Indicators)
- Calculate error budgets
- Alert on SLO violations

## Key Learnings

1. **Prometheus** collects metrics from Envoy sidecars automatically
2. **Grafana** visualizes metrics with pre-built dashboards
3. **Kiali** provides service graph and health visualization
4. **Jaeger** enables distributed tracing across services
5. **Access logs** provide request-level details
6. **Golden signals** (latency, traffic, errors, saturation) are essential
7. **Correlation** between metrics, traces, and logs enables root cause analysis

## Related Labs

- Lab 05-02: Traffic Management (observe canary deployments)
- Lab 05-03: Security (visualize mTLS status)
- Lab 05-05: Resilience (monitor circuit breakers)
- Module 04 Labs: Prometheus, Grafana, Jaeger (deep dive)

## References

- [Istio Observability](https://istio.io/latest/docs/tasks/observability/)
- [Envoy Statistics](https://www.envoyproxy.io/docs/envoy/latest/configuration/observability/statistics)
- [Kiali Documentation](https://kiali.io/docs/)
- [Jaeger Tracing](https://www.jaegertracing.io/docs/)
- [Grafana Dashboards](https://grafana.com/grafana/dashboards/)
