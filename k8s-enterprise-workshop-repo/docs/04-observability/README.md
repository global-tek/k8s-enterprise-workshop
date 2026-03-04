# Module 04: Observability

## Overview

This module covers comprehensive observability practices for Kubernetes environments, including metrics collection, logging aggregation, distributed tracing, and alerting. You'll learn to deploy and configure the Prometheus stack, Loki for logs, and implement Service Level Objectives (SLOs).

## Learning Objectives

By the end of this module, you will be able to:

- Deploy and configure Prometheus and Grafana
- Collect metrics using ServiceMonitors and PodMonitors
- Aggregate logs with Loki and Promtail
- Create alerting rules and configure AlertManager
- Implement distributed tracing with Jaeger/Tempo
- Define and monitor Service Level Objectives (SLOs)
- Build comprehensive Grafana dashboards
- Troubleshoot using observability tools

## Prerequisites

- Completed Module 01 (Foundation)
- Understanding of metrics and time-series data
- Familiarity with PromQL (Prometheus Query Language)
- Basic knowledge of logging and monitoring concepts

## Module Content

### 1. The Three Pillars of Observability

**Metrics** - Numerical measurements over time
- System metrics (CPU, memory, disk, network)
- Application metrics (requests, errors, latency)
- Business metrics (users, transactions, revenue)

**Logs** - Event records with timestamps
- Application logs
- Audit logs
- System logs
- Access logs

**Traces** - Request flow across services
- Distributed tracing
- Service dependencies
- Latency attribution
- Error tracking

### 2. Prometheus Stack

The kube-prometheus-stack includes:
- Prometheus Operator
- Prometheus Server
- AlertManager
- Grafana
- Node Exporter
- Kube State Metrics
- Pre-configured dashboards and alerts

#### Installation

```bash
# Add Prometheus Helm repo
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Install kube-prometheus-stack
helm install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --set prometheus.prometheusSpec.retention=30d \
  --set prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.resources.requests.storage=50Gi \
  --set grafana.adminPassword=admin \
  --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false \
  --set prometheus.prometheusSpec.podMonitorSelectorNilUsesHelmValues=false
```

#### Architecture

```
┌─────────────┐     ┌──────────────┐
│  Prometheus │────>│ AlertManager │
│   Server    │     └──────────────┘
└──────┬──────┘            │
       │                   │
       │            ┌──────▼───────┐
       │            │  Notifications│
       │            │ (Slack, Email)│
       │            └──────────────┘
       │
┌──────▼──────┐     ┌──────────────┐
│  Grafana    │     │  ServiceMon  │
│  Dashboards │     │  PodMonitor  │
└─────────────┘     └──────────────┘
                           │
                    ┌──────▼───────┐
                    │  Application │
                    │    Metrics   │
                    └──────────────┘
```

### 3. Metrics Collection

#### ServiceMonitor

Discovers and scrapes services exposing metrics.

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: app-metrics
  namespace: monitoring
  labels:
    release: kube-prometheus-stack
spec:
  selector:
    matchLabels:
      app: myapp
  namespaceSelector:
    matchNames:
      - production
  endpoints:
  - port: metrics
    interval: 30s
    path: /metrics
    scheme: http
```

**Corresponding Service:**
```yaml
apiVersion: v1
kind: Service
metadata:
  name: myapp-service
  namespace: production
  labels:
    app: myapp
spec:
  selector:
    app: myapp
  ports:
  - name: metrics  # Must match ServiceMonitor
    port: 9090
    targetPort: 9090
  - name: http
    port: 80
    targetPort: 8080
```

#### PodMonitor

Scrapes pods directly (useful for batch jobs, StatefulSets).

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PodMonitor
metadata:
  name: app-pod-metrics
  namespace: monitoring
spec:
  selector:
    matchLabels:
      app: myapp
  namespaceSelector:
    matchNames:
      - production
  podMetricsEndpoints:
  - port: metrics
    interval: 30s
    path: /metrics
```

### 4. PrometheusRules

Define alerts and recording rules.

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: app-alerts
  namespace: monitoring
  labels:
    prometheus: kube-prometheus-stack
spec:
  groups:
  - name: app-alerts
    interval: 30s
    rules:
    # Alert: High error rate
    - alert: HighErrorRate
      expr: |
        (
          sum(rate(http_requests_total{status=~"5.."}[5m])) by (service)
          /
          sum(rate(http_requests_total[5m])) by (service)
        ) > 0.05
      for: 5m
      labels:
        severity: critical
        team: platform
      annotations:
        summary: "High error rate on {{ $labels.service }}"
        description: "Error rate is {{ $value | humanizePercentage }}"
    
    # Alert: High latency
    - alert: HighLatency
      expr: |
        histogram_quantile(0.95,
          sum(rate(http_request_duration_seconds_bucket[5m])) by (le, service)
        ) > 1
      for: 10m
      labels:
        severity: warning
      annotations:
        summary: "High latency on {{ $labels.service }}"
        description: "P95 latency is {{ $value }}s"
    
    # Recording rule: Error rate
    - record: job:http_error_rate:rate5m
      expr: |
        sum(rate(http_requests_total{status=~"5.."}[5m])) by (job)
        /
        sum(rate(http_requests_total[5m])) by (job)
```

### 5. AlertManager

Manages alert routing, grouping, and notifications.

#### AlertManager Configuration

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: alertmanager-config
  namespace: monitoring
stringData:
  alertmanager.yaml: |
    global:
      resolve_timeout: 5m
      slack_api_url: 'https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK'
    
    route:
      group_by: ['alertname', 'cluster', 'service']
      group_wait: 10s
      group_interval: 10s
      repeat_interval: 12h
      receiver: 'default'
      routes:
      - match:
          severity: critical
        receiver: 'critical-alerts'
        continue: true
      - match:
          severity: warning
        receiver: 'warning-alerts'
    
    receivers:
    - name: 'default'
      slack_configs:
      - channel: '#alerts'
        title: 'Alert: {{ .GroupLabels.alertname }}'
        text: '{{ range .Alerts }}{{ .Annotations.description }}{{ end }}'
    
    - name: 'critical-alerts'
      slack_configs:
      - channel: '#critical-alerts'
        title: '🚨 CRITICAL: {{ .GroupLabels.alertname }}'
        text: '{{ range .Alerts }}{{ .Annotations.description }}{{ end }}'
      pagerduty_configs:
      - routing_key: 'YOUR_PD_KEY'
    
    - name: 'warning-alerts'
      slack_configs:
      - channel: '#warnings'
        title: '⚠️  WARNING: {{ .GroupLabels.alertname }}'
    
    inhibit_rules:
    - source_match:
        severity: 'critical'
      target_match:
        severity: 'warning'
      equal: ['alertname', 'cluster', 'service']
```

### 6. Grafana Dashboards

#### Accessing Grafana

```bash
# Port-forward to Grafana
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80

# Get admin password
kubectl get secret -n monitoring kube-prometheus-stack-grafana \
  -o jsonpath="{.data.admin-password}" | base64 --decode

# Open browser: http://localhost:3000
# Username: admin
```

#### Creating Dashboard

**Via UI:**
1. Dashboards → New Dashboard
2. Add Panel
3. Enter PromQL query
4. Configure visualization
5. Save dashboard

**Dashboard JSON:**
```json
{
  "dashboard": {
    "title": "Application Metrics",
    "panels": [
      {
        "title": "Request Rate",
        "targets": [
          {
            "expr": "sum(rate(http_requests_total[5m])) by (service)",
            "legendFormat": "{{ service }}"
          }
        ],
        "type": "graph"
      },
      {
        "title": "Error Rate",
        "targets": [
          {
            "expr": "sum(rate(http_requests_total{status=~\"5..\"}[5m])) by (service) / sum(rate(http_requests_total[5m])) by (service)",
            "legendFormat": "{{ service }}"
          }
        ],
        "type": "graph"
      }
    ]
  }
}
```

#### Useful PromQL Queries

**Resource Usage:**
```promql
# CPU usage by pod
sum(rate(container_cpu_usage_seconds_total[5m])) by (pod)

# Memory usage by namespace
sum(container_memory_usage_bytes) by (namespace)

# Network I/O
rate(container_network_transmit_bytes_total[5m])
```

**Application Metrics:**
```promql
# Request rate
rate(http_requests_total[5m])

# Success rate
sum(rate(http_requests_total{status=~"2.."}[5m])) / sum(rate(http_requests_total[5m]))

# P95 latency
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))

# Average response time
rate(http_request_duration_seconds_sum[5m]) / rate(http_request_duration_seconds_count[5m])
```

### 7. Logging with Loki

Loki is a log aggregation system inspired by Prometheus.

#### Installation

```bash
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

helm install loki-stack grafana/loki-stack \
  --namespace loki-stack \
  --create-namespace \
  --set grafana.enabled=false \
  --set prometheus.enabled=false \
  --set loki.persistence.enabled=true \
  --set loki.persistence.size=10Gi \
  --set promtail.enabled=true
```

#### Architecture

```
┌───────────┐
│  Promtail │  (DaemonSet on each node)
│  (Agent)  │  Collects logs from pods
└─────┬─────┘
      │
      │ Push logs
      ▼
┌───────────┐
│   Loki    │  Stores and indexes logs
│  (Server) │
└─────┬─────┘
      │
      │ Query logs
      ▼
┌───────────┐
│  Grafana  │  Visualize logs
└───────────┘
```

#### Promtail Configuration

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: promtail-config
  namespace: loki-stack
data:
  promtail.yaml: |
    server:
      http_listen_port: 3101
    
    clients:
      - url: http://loki:3100/loki/api/v1/push
    
    positions:
      filename: /tmp/positions.yaml
    
    scrape_configs:
      - job_name: kubernetes-pods
        kubernetes_sd_configs:
          - role: pod
        relabel_configs:
          - source_labels: [__meta_kubernetes_pod_node_name]
            target_label: __host__
          - action: replace
            source_labels: [__meta_kubernetes_namespace]
            target_label: namespace
          - action: replace
            source_labels: [__meta_kubernetes_pod_name]
            target_label: pod
          - action: replace
            source_labels: [__meta_kubernetes_container_name]
            target_label: container
```

#### Querying Logs in Grafana

**LogQL Examples:**
```logql
# All logs from namespace
{namespace="production"}

# Logs containing "error"
{namespace="production"} |= "error"

# JSON parsing
{namespace="production"} | json | level="error"

# Rate of error logs
rate({namespace="production"} |= "error" [5m])

# Pattern matching
{container="nginx"} | pattern `<ip> - - <_> "<method> <path> <_>" <status> <size>`

# Filter and aggregate
sum(rate({namespace="production"} |= "error" [5m])) by (pod)
```

#### Add Loki Datasource to Grafana

```bash
# Create datasource configuration
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: grafana-datasources
  namespace: monitoring
data:
  loki.yaml: |
    apiVersion: 1
    datasources:
      - name: Loki
        type: loki
        access: proxy
        url: http://loki.loki-stack:3100
        isDefault: false
EOF

# Restart Grafana to pick up the new datasource
kubectl rollout restart deployment kube-prometheus-stack-grafana -n monitoring
```

### 8. Distributed Tracing

Track request flows across microservices.

#### Jaeger Installation

```bash
# Install Jaeger operator
kubectl create namespace observability
kubectl create -f https://github.com/jaegertracing/jaeger-operator/releases/download/v1.51.0/jaeger-operator.yaml -n observability

# Create Jaeger instance
kubectl apply -f - <<EOF
apiVersion: jaegertracing.io/v1
kind: Jaeger
metadata:
  name: jaeger
  namespace: observability
spec:
  strategy: allInOne
  allInOne:
    image: jaegertracing/all-in-one:latest
    options:
      log-level: debug
  storage:
    type: memory
    options:
      memory:
        max-traces: 10000
  ingress:
    enabled: false
  ui:
    options:
      dependencies:
        menuEnabled: true
EOF
```

#### Instrumenting Applications

**OpenTelemetry (Go example):**
```go
import (
    "go.opentelemetry.io/otel"
    "go.opentelemetry.io/otel/exporters/jaeger"
    "go.opentelemetry.io/otel/sdk/trace"
)

func initTracer() {
    exporter, _ := jaeger.New(jaeger.WithCollectorEndpoint(
        jaeger.WithEndpoint("http://jaeger-collector:14268/api/traces"),
    ))
    
    tp := trace.NewTracerProvider(
        trace.WithBatcher(exporter),
        trace.WithResource(resource.NewWithAttributes(
            semconv.SchemaURL,
            semconv.ServiceNameKey.String("my-service"),
        )),
    )
    
    otel.SetTracerProvider(tp)
}
```

### 9. Service Level Objectives (SLOs)

#### SLO Components

**SLI (Service Level Indicator)** - Measurable metric
- Availability: % of successful requests
- Latency: % of requests under threshold
- Freshness: Data age

**SLO (Service Level Objective)** - Target for SLI
- 99.9% availability
- 95% of requests < 500ms
- 99% of data < 1 hour old

**Error Budget** - Allowed downtime/errors
- 99.9% SLO = 0.1% error budget
- ~43 minutes/month

#### Example SLO Implementation

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: slo-rules
  namespace: monitoring
spec:
  groups:
  - name: slo
    interval: 30s
    rules:
    # Availability SLI
    - record: slo:availability:ratio_rate5m
      expr: |
        sum(rate(http_requests_total{status!~"5.."}[5m])) by (service)
        /
        sum(rate(http_requests_total[5m])) by (service)
    
    # Latency SLI (P95 < 500ms)
    - record: slo:latency:p95_5m
      expr: |
        histogram_quantile(0.95,
          sum(rate(http_request_duration_seconds_bucket[5m])) by (le, service)
        ) < 0.5
    
    # Error budget remaining (30 day window)
    - record: slo:error_budget_remaining:30d
      expr: |
        1 - (
          (1 - slo:availability:ratio_rate5m)
          /
          (1 - 0.999)  # 99.9% SLO
        )
    
    # Fast burn alert (consuming > 2% error budget in 1h)
    - alert: ErrorBudgetBurnRateFast
      expr: |
        (
          sum(rate(http_requests_total{status=~"5.."}[1h])) by (service)
          /
          sum(rate(http_requests_total[1h])) by (service)
        )
        /
        (1 - 0.999) > 14.4  # 2% in 1 hour
      labels:
        severity: critical
      annotations:
        summary: "Fast error budget burn on {{ $labels.service }}"
```

### 10. Custom Metrics

Expose application metrics for Prometheus.

**Example (Go):**
```go
import (
    "github.com/prometheus/client_golang/prometheus"
    "github.com/prometheus/client_golang/prometheus/promauto"
    "github.com/prometheus/client_golang/prometheus/promhttp"
)

var (
    httpRequestsTotal = promauto.NewCounterVec(
        prometheus.CounterOpts{
            Name: "http_requests_total",
            Help: "Total HTTP requests",
        },
        []string{"method", "path", "status"},
    )
    
    httpDuration = promauto.NewHistogramVec(
        prometheus.HistogramOpts{
            Name:    "http_request_duration_seconds",
            Help:    "HTTP request duration",
            Buckets: prometheus.DefBuckets,
        },
        []string{"method", "path"},
    )
)

func recordMetrics(method, path string, status int, duration float64) {
    httpRequestsTotal.WithLabelValues(method, path, strconv.Itoa(status)).Inc()
    httpDuration.WithLabelValues(method, path).Observe(duration)
}

// Expose metrics endpoint
http.Handle("/metrics", promhttp.Handler())
```

## Hands-On Labs

### Lab 1: Prometheus Setup
See `labs/04-observability/lab1-prometheus.md`

**Objectives:**
- Install kube-prometheus-stack
- Create ServiceMonitor
- Query metrics with PromQL
- Build Grafana dashboard

### Lab 2: Logging with Loki
See `labs/04-observability/lab2-loki.md`

**Objectives:**
- Install Loki and Promtail
- Configure log aggregation
- Query logs with LogQL
- Create log-based alerts

### Lab 3: SLOs and Alerting
See `labs/04-observability/lab3-slos.md`

**Objectives:**
- Define SLIs and SLOs
- Create PrometheusRules
- Configure AlertManager
- Test alert notifications

## Quick Reference

### Access Dashboards

```bash
# Grafana
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80

# Prometheus
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090

# AlertManager
kubectl port-forward -n monitoring svc/kube-prometheus-stack-alertmanager 9093:9093
```

### Common PromQL

```promql
# CPU usage
sum(rate(container_cpu_usage_seconds_total[5m])) by (pod)

# Memory usage
sum(container_memory_usage_bytes) by (namespace)

# Request rate
sum(rate(http_requests_total[5m]))

# Error rate
sum(rate(http_requests_total{status=~"5.."}[5m])) / sum(rate(http_requests_total[5m]))

# P95 latency
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))
```

### Common LogQL

```logql
# All logs from namespace
{namespace="production"}

# Error logs
{namespace="production"} |= "error"

# Rate of errors
rate({namespace="production"} |= "error" [5m])

# JSON parsing
{job="app"} | json | level="error"
```

## Best Practices

1. **Metrics**: Use labels wisely (high cardinality = large memory)
2. **Alerts**: Actionable, clear runbooks, avoid alert fatigue
3. **Retention**: Balance cost vs. history (30-90 days typical)
4. **Dashboards**: Organize by service, include SLOs
5. **Labels**: Consistent naming across metrics/logs/traces
6. **Sampling**: Use for traces in high-traffic services

## Additional Resources

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [Loki Documentation](https://grafana.com/docs/loki/)
- [Site Reliability Engineering Book (Google)](https://sre.google/books/)

## Next Steps

- **Module 05: Service Mesh** - Istio observability features
- **Module 06: GitOps** - Deployment monitoring

## Workshop Resources

- Sample manifests: `resources/04-observability/`
- Automation scripts: `scripts/04-observability/`
- Labs: `labs/04-observability/`
