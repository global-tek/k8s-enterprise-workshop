# Lab 05: ServiceMonitors & Custom Metrics

## Objective
Master advanced Prometheus monitoring by creating ServiceMonitors, PodMonitors, custom exporters, and application-specific metrics to achieve comprehensive observability.

## Duration
90 minutes

## Prerequisites
- Kubernetes cluster with Prometheus Operator (Lab 01)
- kubectl installed
- Helm installed
- Basic understanding of application instrumentation
- Knowledge of PromQL

## Learning Outcomes
- Create ServiceMonitors for automatic discovery
- Build custom metrics exporters
- Instrument applications with client libraries
- Configure scrape intervals and relabeling
- Implement RED metrics pattern
- Create recording rules for efficiency
- Monitor custom business metrics
- Troubleshoot metric collection issues

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                  Applications & Services                      │
│                                                               │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐         │
│  │   App A     │  │   App B     │  │  Custom     │         │
│  │ /metrics    │  │ /metrics    │  │  Exporter   │         │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘         │
│         │                │                │                  │
│         │                │                │                  │
│  ┌──────▼────────────────▼────────────────▼──────────┐     │
│  │           Service Objects                          │     │
│  │  (Expose /metrics endpoints)                       │     │
│  └──────┬─────────────────────────────────────────────┘     │
│         │                                                    │
└─────────┼────────────────────────────────────────────────────┘
          │
          │ Discovered by label selectors
          │
┌─────────▼────────────────────────────────────────────────────┐
│              ServiceMonitor / PodMonitor CRDs                 │
│                                                               │
│  ┌────────────────────────────────────────────────────┐     │
│  │  ServiceMonitor: app-a-monitor                     │     │
│  │   matchLabels: {app: app-a}                        │     │
│  │   port: metrics                                    │     │
│  │   interval: 30s                                    │     │
│  │   relabelings: ...                                 │     │
│  └────────────────┬───────────────────────────────────┘     │
└───────────────────┼───────────────────────────────────────────┘
                    │
                    │ Generates scrape configs
                    │
┌───────────────────▼───────────────────────────────────────────┐
│              Prometheus Operator                              │
│  Watches ServiceMonitors and updates Prometheus config        │
└───────────────────┬───────────────────────────────────────────┘
                    │
                    ▼
┌──────────────────────────────────────────────────────────────┐
│              Prometheus Server                                │
│  - Scrapes endpoints every 30s                                │
│  - Stores metrics in TSDB                                     │
│  - Evaluates recording rules                                  │
└──────────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Create Application with Custom Metrics

> **What:** Create Application with Custom Metrics.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


Deploy Python Flask app with Prometheus client library:

```bash
# Create namespace
kubectl create namespace custom-metrics-demo

# Deploy application
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-code
  namespace: custom-metrics-demo
data:
  app.py: |
    from flask import Flask, request
    from prometheus_client import Counter, Histogram, Gauge, generate_latest, REGISTRY
    import time
    import random

    app = Flask(__name__)

    # Define custom metrics
    request_count = Counter(
        'http_requests_total',
        'Total HTTP requests',
        ['method', 'endpoint', 'status']
    )
    
    request_duration = Histogram(
        'http_request_duration_seconds',
        'HTTP request duration',
        ['method', 'endpoint']
    )
    
    active_users = Gauge(
        'active_users_total',
        'Number of active users'
    )
    
    business_transactions = Counter(
        'business_transactions_total',
        'Total business transactions',
        ['transaction_type', 'status']
    )
    
    # Simulate active users
    active_users.set(random.randint(50, 200))

    @app.route('/')
    def index():
        start_time = time.time()
        
        # Increment request counter
        request_count.labels(method='GET', endpoint='/', status=200).inc()
        
        # Simulate processing time
        time.sleep(random.uniform(0.01, 0.1))
        
        # Record duration
        duration = time.time() - start_time
        request_duration.labels(method='GET', endpoint='/').observe(duration)
        
        # Update active users occasionally
        if random.random() > 0.9:
            active_users.set(random.randint(50, 200))
        
        return 'Hello! Request processed.'

    @app.route('/purchase')
    def purchase():
        start_time = time.time()
        
        # Business transaction
        if random.random() > 0.1:  # 90% success rate
            business_transactions.labels(
                transaction_type='purchase',
                status='success'
            ).inc()
            status_code = 200
            response = 'Purchase successful'
        else:
            business_transactions.labels(
                transaction_type='purchase',
                status='failed'
            ).inc()
            status_code = 500
            response = 'Purchase failed'
        
        request_count.labels(
            method='GET',
            endpoint='/purchase',
            status=status_code
        ).inc()
        
        duration = time.time() - start_time
        request_duration.labels(method='GET', endpoint='/purchase').observe(duration)
        
        return response, status_code

    @app.route('/metrics')
    def metrics():
        return generate_latest(REGISTRY)

    if __name__ == '__main__':
        app.run(host='0.0.0.0', port=8080)
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: custom-metrics-app
  namespace: custom-metrics-demo
  labels:
    app: custom-metrics-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: custom-metrics-app
  template:
    metadata:
      labels:
        app: custom-metrics-app
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "8080"
        prometheus.io/path: "/metrics"
    spec:
      containers:
      - name: app
        image: python:3.9-slim
        command: ["/bin/sh"]
        args:
        - -c
        - |
          pip install flask prometheus_client
          python /app/app.py
        ports:
        - containerPort: 8080
          name: metrics
        volumeMounts:
        - name: code
          mountPath: /app
      volumes:
      - name: code
        configMap:
          name: app-code
---
apiVersion: v1
kind: Service
metadata:
  name: custom-metrics-app
  namespace: custom-metrics-demo
  labels:
    app: custom-metrics-app
spec:
  selector:
    app: custom-metrics-app
  ports:
  - port: 8080
    name: metrics
    targetPort: 8080
EOF

# Wait for deployment
kubectl wait --for=condition=ready pod \
  -l app=custom-metrics-app \
  -n custom-metrics-demo \
  --timeout=180s
```

### Step 2: Create ServiceMonitor

> **What:** Create ServiceMonitor.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: custom-metrics-app-monitor
  namespace: custom-metrics-demo
  labels:
    release: kube-prometheus  # Must match Prometheus serviceMonitorSelector
spec:
  selector:
    matchLabels:
      app: custom-metrics-app
  endpoints:
  - port: metrics
    interval: 30s
    path: /metrics
    relabelings:
    # Add cluster label
    - sourceLabels: [__address__]
      targetLabel: cluster
      replacement: production
    # Keep only specific metrics (optional)
    - sourceLabels: [__name__]
      regex: 'http_.*|business_.*|active_users_.*'
      action: keep
EOF

# Verify ServiceMonitor created
kubectl get servicemonitor -n custom-metrics-demo
```

### Step 3: Verify Metrics Are Scraped

> **What:** Verify Metrics Are Scraped.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


```bash
# Wait 1-2 minutes for scraping to start

# Port-forward to Prometheus
kubectl port-forward -n monitoring svc/kube-prometheus-prometheus 9090:9090 &

# Open http://localhost:9090
# Query: http_requests_total
# Should see metrics from custom-metrics-app

# Or query via API
curl -s 'http://localhost:9090/api/v1/query?query=http_requests_total' | jq '.data.result[] | {metric: .metric, value: .value}'
```

### Step 4: Generate Traffic to See Metrics

> **What:** Generate Traffic to See Metrics.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


```bash
# Port-forward to application
kubectl port-forward -n custom-metrics-demo svc/custom-metrics-app 8080:8080 &

# Generate traffic
for i in {1..1000}; do
  curl -s http://localhost:8080/ > /dev/null
  curl -s http://localhost:8080/purchase > /dev/null
  sleep 0.1
done
```

Check Prometheus for updated metrics:
```promql
# Request rate
rate(http_requests_total[5m])

# Request duration p95
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))

# Success rate
sum(rate(business_transactions_total{status="success"}[5m])) /
sum(rate(business_transactions_total[5m]))
```

### Step 5: Create Custom Exporter for External System

> **What:** Create Custom Exporter for External System.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


Example: Monitor a database that doesn't have native Prometheus metrics:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: db-exporter-code
  namespace: custom-metrics-demo
data:
  exporter.py: |
    from prometheus_client import start_http_server, Gauge
    import time
    import random

    # Define metrics
    db_connections = Gauge('database_connections_total', 'Total database connections')
    db_query_duration = Gauge('database_query_duration_seconds', 'Database query duration', ['query_type'])
    db_table_size = Gauge('database_table_size_bytes', 'Size of database tables', ['table'])

    def collect_metrics():
        """Simulate collecting metrics from external database"""
        # In reality, you'd query actual database
        db_connections.set(random.randint(10, 100))
        
        db_query_duration.labels(query_type='select').set(random.uniform(0.01, 0.5))
        db_query_duration.labels(query_type='insert').set(random.uniform(0.02, 0.3))
        
        db_table_size.labels(table='users').set(random.randint(1000000, 5000000))
        db_table_size.labels(table='orders').set(random.randint(500000, 2000000))

    if __name__ == '__main__':
        # Start metrics server on port 9100
        start_http_server(9100)
        print("Database exporter started on port 9100")
        
        # Collect metrics every 15 seconds
        while True:
            collect_metrics()
            time.sleep(15)
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: db-exporter
  namespace: custom-metrics-demo
  labels:
    app: db-exporter
spec:
  replicas: 1
  selector:
    matchLabels:
      app: db-exporter
  template:
    metadata:
      labels:
        app: db-exporter
    spec:
      containers:
      - name: exporter
        image: python:3.9-slim
        command: ["/bin/sh"]
        args:
        - -c
        - |
          pip install prometheus_client
          python /exporter/exporter.py
        ports:
        - containerPort: 9100
          name: metrics
        volumeMounts:
        - name: code
          mountPath: /exporter
      volumes:
      - name: code
        configMap:
          name: db-exporter-code
---
apiVersion: v1
kind: Service
metadata:
  name: db-exporter
  namespace: custom-metrics-demo
  labels:
    app: db-exporter
spec:
  selector:
    app: db-exporter
  ports:
  - port: 9100
    name: metrics
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: db-exporter-monitor
  namespace: custom-metrics-demo
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app: db-exporter
  endpoints:
  - port: metrics
    interval: 30s
EOF

kubectl wait --for=condition=ready pod -l app=db-exporter -n custom-metrics-demo --timeout=180s
```

### Step 6: Create PodMonitor for Direct Pod Scraping

> **What:** Create PodMonitor for Direct Pod Scraping.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


PodMonitor scrapes pods directly, useful when no Service exists:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PodMonitor
metadata:
  name: custom-app-pods
  namespace: custom-metrics-demo
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app: custom-metrics-app
  podMetricsEndpoints:
  - port: metrics
    interval: 30s
    path: /metrics
    metricRelabelings:
    # Drop high-cardinality metrics
    - sourceLabels: [__name__]
      regex: 'go_.*'
      action: drop
EOF
```

### Step 7: Implement RED Metrics Pattern

> **What:** Implement RED Metrics Pattern.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


Create recording rules for Rate, Errors, Duration:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: red-metrics
  namespace: custom-metrics-demo
  labels:
    release: kube-prometheus
spec:
  groups:
  - name: red_metrics
    interval: 30s
    rules:
    # Rate: Requests per second
    - record: job:http_requests:rate5m
      expr: |
        sum by (job, endpoint) (
          rate(http_requests_total[5m])
        )
    
    # Errors: Error rate
    - record: job:http_requests_errors:rate5m
      expr: |
        sum by (job, endpoint) (
          rate(http_requests_total{status=~"5.."}[5m])
        )
    
    # Duration: p50, p95, p99 latencies
    - record: job:http_request_duration:p50
      expr: |
        histogram_quantile(0.50,
          sum by (job, endpoint, le) (
            rate(http_request_duration_seconds_bucket[5m])
          )
        )
    
    - record: job:http_request_duration:p95
      expr: |
        histogram_quantile(0.95,
          sum by (job, endpoint, le) (
            rate(http_request_duration_seconds_bucket[5m])
          )
        )
    
    - record: job:http_request_duration:p99
      expr: |
        histogram_quantile(0.99,
          sum by (job, endpoint, le) (
            rate(http_request_duration_seconds_bucket[5m])
          )
        )
    
    # Error ratio
    - record: job:http_requests_error_ratio:rate5m
      expr: |
        sum by (job) (rate(http_requests_total{status=~"5.."}[5m]))
        /
        sum by (job) (rate(http_requests_total[5m]))
EOF
```

Query recording rules in Prometheus:
```promql
job:http_requests:rate5m
job:http_request_duration:p95
job:http_requests_error_ratio:rate5m
```

### Step 8: Configure Metric Relabeling

> **What:** Configure Metric Relabeling.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


Advanced relabeling to control metric ingestion:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: advanced-relabeling
  namespace: custom-metrics-demo
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app: custom-metrics-app
  endpoints:
  - port: metrics
    interval: 30s
    relabelings:
    # Add custom labels
    - sourceLabels: [__meta_kubernetes_namespace]
      targetLabel: kubernetes_namespace
    
    - sourceLabels: [__meta_kubernetes_pod_name]
      targetLabel: kubernetes_pod
    
    # Add environment label
    - targetLabel: environment
      replacement: production
    
    metricRelabelings:
    # Drop metrics with specific labels
    - sourceLabels: [endpoint]
      regex: '/health'
      action: drop
    
    # Rename labels
    - sourceLabels: [status]
      targetLabel: http_status
      action: replace
    
    # Keep only specific metrics
    - sourceLabels: [__name__]
      regex: '(http_requests_total|http_request_duration_seconds.*)'
      action: keep
EOF
```

### Step 9: Monitor Business Metrics

> **What:** Monitor Business Metrics.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


Create dashboard-friendly business KPIs:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: business-kpis
  namespace: custom-metrics-demo
  labels:
    release: kube-prometheus
spec:
  groups:
  - name: business_kpis
    interval: 60s
    rules:
    # Revenue per minute (assuming $10 per transaction)
    - record: business:revenue:rate1m
      expr: |
        sum(rate(business_transactions_total{transaction_type="purchase", status="success"}[1m])) * 10
    
    # Conversion rate
    - record: business:conversion_rate:ratio
      expr: |
        sum(rate(business_transactions_total{status="success"}[5m]))
        /
        sum(rate(http_requests_total{endpoint="/purchase"}[5m]))
    
    # Average transaction value
    - record: business:avg_transaction_value:gauge
      expr: |
        sum(rate(business_transactions_total{status="success"}[5m])) * 50
EOF
```

### Step 10: Federate Metrics Across Clusters

> **What:** Federate Metrics Across Clusters.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


For multi-cluster setups:

```bash
# On central Prometheus, add federation endpoint
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: federate-clusters
  namespace: monitoring
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app.kubernetes.io/name: prometheus
  endpoints:
  - port: web
    interval: 30s
    path: /federate
    params:
      'match[]':
      - '{__name__=~"job:.*"}'  # Federate only aggregated metrics
      - '{__name__="up"}'
EOF
```

### Step 11: Troubleshoot ServiceMonitor

> **What:** Troubleshoot ServiceMonitor.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


```bash
# Check if ServiceMonitor is selected by Prometheus
kubectl get prometheus -n monitoring kube-prometheus-prometheus -o yaml | \
  grep -A 10 serviceMonitorSelector

# List all ServiceMonitors discovered
kubectl get servicemonitor --all-namespaces

# Check Prometheus targets
# Go to http://localhost:9090/targets
# Search for "custom-metrics-demo"

# View ServiceMonitor in Prometheus config
kubectl exec -n monitoring prometheus-kube-prometheus-prometheus-0 -c prometheus -- \
  cat /etc/prometheus/config_out/prometheus.env.yaml | grep -A 20 custom-metrics-demo

# Check Prometheus operator logs
kubectl logs -n monitoring -l app.kubernetes.io/name=prometheus-operator --tail=50
```

### Step 12: Optimize Scrape Performance

> **What:** Optimize Scrape Performance.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


```bash
# Configure scrape limits
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: optimized-scraping
  namespace: custom-metrics-demo
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app: custom-metrics-app
  endpoints:
  - port: metrics
    interval: 30s
    scrapeTimeout: 10s
    sampleLimit: 10000  # Max samples per scrape
    targetLimit: 100    # Max targets
    labelLimit: 50      # Max labels per metric
    labelNameLengthLimit: 200
    labelValueLengthLimit: 200
EOF
```

### Step 13: Create Metrics-Based HPA

> **What:** Create Metrics-Based HPA.
> **Why:** This makes application-specific metrics discoverable before Prometheus scrapes them.


Use custom metrics for autoscaling:

```bash
# Install Prometheus Adapter (if not already installed)
helm install prometheus-adapter prometheus-community/prometheus-adapter \
  --namespace monitoring \
  --set prometheus.url=http://kube-prometheus-prometheus.monitoring.svc \
  --set prometheus.port=9090

# Create HPA based on custom metric
cat <<EOF | kubectl apply -f -
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: custom-metrics-hpa
  namespace: custom-metrics-demo
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: custom-metrics-app
  minReplicas: 2
  maxReplicas: 10
  metrics:
  - type: Pods
    pods:
      metric:
        name: http_requests_total
      target:
        type: AverageValue
        averageValue: "1000"
EOF
```

## Verification Checklist

- [ ] ServiceMonitor created and discovered by Prometheus
- [ ] Custom application metrics visible in Prometheus
- [ ] PodMonitor scraping pods directly
- [ ] Custom exporter collecting external metrics
- [ ] Recording rules pre-computing expensive queries
- [ ] Relabeling adding/modifying labels
- [ ] Business KPI metrics tracked
- [ ] Metric limits preventing cardinality explosion
- [ ] HPA using custom metrics (if configured)
- [ ] All targets healthy in Prometheus UI

## Troubleshooting

**ServiceMonitor not discovered:**
- Check label selector matches Prometheus: `kubectl get prometheus -n monitoring -o yaml | grep serviceMonitorSelector`
- Ensure `release: kube-prometheus` label on ServiceMonitor
- Verify namespace selector allows the ServiceMonitor's namespace
- Check Prometheus operator logs

**Metrics not appearing:**
- Verify `/metrics` endpoint works: `kubectl port-forward -n custom-metrics-demo svc/custom-metrics-app 8080:8080 && curl localhost:8080/metrics`
- Check scrape errors in Prometheus targets page
- Verify port name matches (`metrics`)
- Review metricRelabelings (might be dropping metrics)

**High cardinality issues:**
- Use `metricRelabelings` to drop high-cardinality labels
- Implement `sampleLimit` and `labelLimit`
- Avoid unbounded label values (e.g., user IDs, trace IDs)
- Use recording rules to aggregate

**Slow queries:**
- Use recording rules for frequently queried metrics
- Optimize PromQL (avoid `rate(metric[1d])`)
- Increase Prometheus resources
- Reduce retention period

## Cleanup

```bash
# Delete demo resources
kubectl delete namespace custom-metrics-demo

# Stop port-forwards
pkill -f "kubectl port-forward"
```

## Key Takeaways

1. **ServiceMonitors** enable automatic discovery of scrape targets
2. **PodMonitors** scrape pods directly without Services
3. **Custom exporters** bridge non-Prometheus systems
4. **Client libraries** (Python, Go, Java) simplify instrumentation
5. **RED metrics** (Rate, Errors, Duration) essential for services
6. **Recording rules** pre-compute expensive queries
7. **Relabeling** controls what metrics are scraped and how
8. **Business metrics** track value, not just technical health
9. **Cardinality management** prevents metric explosion
10. **HPA** can scale based on custom application metrics

## Metrics Best Practices

- **Naming**: Use `<namespace>_<name>_<unit>` (e.g., `http_requests_total`)
- **Labels**: Low cardinality, meaningful (`endpoint`, `status`, `method`)
- **Types**: Counter (always increasing), Gauge (up/down), Histogram (distributions)
- **Units**: Use base units (seconds, bytes) not (ms, MB)
- **Cardinality**: Avoid user IDs, IP addresses, timestamps in labels
- **Documentation**: Add HELP and TYPE comments to metrics

## Next Steps

- **[Module 05: Service Mesh](../../05-service-mesh/)** - Istio observability
- Implement OpenTelemetry for unified observability
- Set up cross-cluster metric federation
- Create Grafana dashboards for custom metrics
- Build metrics-driven CI/CD

## Additional Resources

- [Prometheus Client Libraries](https://prometheus.io/docs/instrumenting/clientlibs/)
- [ServiceMonitor Specification](https://github.com/prometheus-operator/prometheus-operator/blob/main/Documentation/api.md#servicemonitor)
- [Writing Exporters](https://prometheus.io/docs/instrumenting/writing_exporters/)
- [Prometheus Best Practices](https://prometheus.io/docs/practices/)
- [RED Method](https://www.weave.works/blog/the-red-method-key-metrics-for-microservices-architecture/)
