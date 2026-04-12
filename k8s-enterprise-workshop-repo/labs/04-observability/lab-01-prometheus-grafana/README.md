# Lab 01: Prometheus & Grafana - Metrics Stack

## Objective
Deploy a complete metrics monitoring stack with Prometheus for metric collection and Grafana for visualization, including pre-built dashboards and custom metrics.

## Duration
90 minutes

## Prerequisites
- Kubernetes cluster (1.21+)
- kubectl installed
- Helm installed
- 8GB+ RAM available in cluster
- Understanding of metrics and time-series data

## Learning Outcomes
- Deploy Prometheus Operator
- Configure ServiceMonitors and PodMonitors
- Create custom metrics exporters
- Build Grafana dashboards
- Set up metric retention policies
- Query metrics with PromQL
- Monitor Kubernetes resources

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                    Kubernetes Cluster                         │
│                                                               │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐         │
│  │   Pod A     │  │   Pod B     │  │   Pod C     │         │
│  │ /metrics    │  │ /metrics    │  │ /metrics    │         │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘         │
│         │                │                │                  │
│         └────────────────┼────────────────┘                  │
│                          │                                   │
│  ┌──────────────────────▼───────────────────────┐           │
│  │          ServiceMonitor CRDs                  │           │
│  │  (Define scrape targets and intervals)        │           │
│  └──────────────────┬────────────────────────────┘           │
│                     │                                         │
│  ┌──────────────────▼────────────────────────────┐           │
│  │         Prometheus Server                      │           │
│  │  - Scrape metrics every 30s                    │           │
│  │  - Store in TSDB                               │           │
│  │  - Evaluate alerting rules                     │           │
│  │  - Retention: 15 days                          │           │
│  └──────────────────┬────────────────────────────┘           │
│                     │                                         │
│                     │ PromQL Queries                         │
│                     │                                         │
│  ┌──────────────────▼────────────────────────────┐           │
│  │              Grafana                           │           │
│  │  - Dashboards for visualization                │           │
│  │  - Alerts and notifications                    │           │
│  │  - User management                             │           │
│  └────────────────────────────────────────────────┘           │
└──────────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Install kube-prometheus-stack

> **What:** Install kube-prometheus-stack.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
# Add Prometheus community Helm repository
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Install kube-prometheus-stack (includes Prometheus, Grafana, AlertManager, exporters)
helm install kube-prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  --set prometheus.prometheusSpec.retention=15d \
  --set prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.resources.requests.storage=50Gi \
  --set grafana.adminPassword=admin123 \
  --set grafana.persistence.enabled=true \
  --set grafana.persistence.size=10Gi

# Wait for all components
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/name=prometheus \
  -n monitoring \
  --timeout=180s
```

### Step 2: Verify Installation

> **What:** Verify Installation.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
# Check all monitoring components
kubectl get pods -n monitoring

# Expected pods:
# - prometheus-operator
# - prometheus-server (StatefulSet)
# - grafana
# - alertmanager
# - kube-state-metrics
# - node-exporter (DaemonSet)

# Check CRDs created
kubectl get crd | grep monitoring.coreos.com
```

Expected CRDs:
- prometheuses.monitoring.coreos.com
- servicemonitors.monitoring.coreos.com
- podmonitors.monitoring.coreos.com
- prometheusrules.monitoring.coreos.com
- alertmanagers.monitoring.coreos.com

### Step 3: Access Prometheus UI

> **What:** Access Prometheus UI.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
# Port-forward to Prometheus
kubectl port-forward -n monitoring svc/kube-prometheus-prometheus 9090:9090 &

# Open browser
echo "Prometheus UI: http://localhost:9090"
```

Explore Prometheus UI:
- **Status > Targets**: View all scrape targets
- **Status > Configuration**: See scrape configs
- **Graph**: Test PromQL queries

### Step 4: Access Grafana

> **What:** Access Grafana.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
# Port-forward to Grafana
kubectl port-forward -n monitoring svc/kube-prometheus-grafana 3000:80 &

# Open browser
echo "Grafana UI: http://localhost:3000"
echo "Username: admin"
echo "Password: admin123"
```

Pre-installed dashboards:
- Kubernetes / Compute Resources / Cluster
- Kubernetes / Compute Resources / Namespace (Pods)
- Kubernetes / API Server
- Node Exporter / Nodes

### Step 5: Explore PromQL Queries

> **What:** Explore PromQL Queries.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


In Prometheus UI (http://localhost:9090), try these queries:

```promql
# CPU usage by node
sum by (node) (rate(container_cpu_usage_seconds_total[5m]))

# Memory usage by namespace
sum by (namespace) (container_memory_usage_bytes)

# Pod restart count
sum by (namespace, pod) (kube_pod_container_status_restarts_total)

# API server request rate
rate(apiserver_request_total[5m])

# Node CPU utilization percentage
100 - (avg by (instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# Available memory percentage
100 * (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)

# Disk I/O rate
rate(node_disk_io_time_seconds_total[5m])
```

### Step 6: Deploy Sample Application with Metrics

> **What:** Deploy Sample Application with Metrics.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
# Create demo namespace
kubectl create namespace demo-metrics

# Deploy application that exposes metrics
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sample-app
  namespace: demo-metrics
  labels:
    app: sample-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: sample-app
  template:
    metadata:
      labels:
        app: sample-app
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "8080"
        prometheus.io/path: "/metrics"
    spec:
      containers:
      - name: app
        image: quay.io/brancz/prometheus-example-app:v0.3.0
        ports:
        - containerPort: 8080
          name: metrics
---
apiVersion: v1
kind: Service
metadata:
  name: sample-app
  namespace: demo-metrics
  labels:
    app: sample-app
spec:
  ports:
  - port: 8080
    name: metrics
    targetPort: 8080
  selector:
    app: sample-app
EOF

kubectl wait --for=condition=ready pod -l app=sample-app -n demo-metrics --timeout=120s
```

### Step 7: Create ServiceMonitor

> **What:** Create ServiceMonitor.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: sample-app-monitor
  namespace: demo-metrics
  labels:
    release: kube-prometheus  # Important: must match Prometheus selector
spec:
  selector:
    matchLabels:
      app: sample-app
  endpoints:
  - port: metrics
    interval: 30s
    path: /metrics
EOF

# Verify ServiceMonitor created
kubectl get servicemonitor -n demo-metrics
```

### Step 8: Verify Metrics are Scraped

> **What:** Verify Metrics are Scraped.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


Wait 1-2 minutes, then check in Prometheus:

```bash
# Check targets in Prometheus
# Go to http://localhost:9090/targets
# Look for "demo-metrics/sample-app-monitor"

# Query the application metrics
# In Prometheus UI, run:
# http_requests_total
# rate(http_requests_total[5m])
```

### Step 9: Create Custom Grafana Dashboard

> **What:** Create Custom Grafana Dashboard.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: sample-app-dashboard
  namespace: monitoring
  labels:
    grafana_dashboard: "1"
data:
  sample-app-dashboard.json: |
    {
      "dashboard": {
        "title": "Sample Application Metrics",
        "tags": ["sample", "custom"],
        "timezone": "browser",
        "panels": [
          {
            "title": "HTTP Request Rate",
            "type": "graph",
            "gridPos": {"h": 8, "w": 12, "x": 0, "y": 0},
            "targets": [
              {
                "expr": "rate(http_requests_total{namespace=\"demo-metrics\"}[5m])",
                "legendFormat": "{{pod}}"
              }
            ]
          },
          {
            "title": "Total Requests",
            "type": "stat",
            "gridPos": {"h": 8, "w": 12, "x": 12, "y": 0},
            "targets": [
              {
                "expr": "sum(http_requests_total{namespace=\"demo-metrics\"})"
              }
            ]
          }
        ]
      }
    }
EOF
```

Import in Grafana:
1. Go to http://localhost:3000
2. Left menu: Dashboards > Import
3. Upload JSON or paste content
4. Select Prometheus datasource

### Step 10: Create PodMonitor

> **What:** Create PodMonitor.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


PodMonitors scrape pods directly (not through Service):

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PodMonitor
metadata:
  name: sample-app-pods
  namespace: demo-metrics
  labels:
    release: kube-prometheus
spec:
  selector:
    matchLabels:
      app: sample-app
  podMetricsEndpoints:
  - port: metrics
    interval: 30s
    path: /metrics
EOF

kubectl get podmonitor -n demo-metrics
```

### Step 11: Configure Prometheus Rules

> **What:** Configure Prometheus Rules.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


Create recording and alerting rules:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: sample-app-rules
  namespace: demo-metrics
  labels:
    release: kube-prometheus
spec:
  groups:
  - name: sample-app
    interval: 30s
    rules:
    # Recording rule: pre-compute expensive queries
    - record: job:http_requests:rate5m
      expr: sum by (job) (rate(http_requests_total[5m]))
    
    # Alerting rule: high error rate
    - alert: HighErrorRate
      expr: |
        sum by (namespace, pod) (rate(http_requests_total{status=~"5.."}[5m]))
        / sum by (namespace, pod) (rate(http_requests_total[5m]))
        > 0.05
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High HTTP error rate on {{ \$labels.pod }}"
        description: "Pod {{ \$labels.pod }} has error rate above 5% (current: {{ \$value | humanizePercentage }})"
EOF

# Verify rules loaded
kubectl get prometheusrule -n demo-metrics
```

### Step 12: Generate Traffic to See Metrics

> **What:** Generate Traffic to See Metrics.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
# Port-forward to sample app
kubectl port-forward -n demo-metrics svc/sample-app 8080:8080 &

# Generate requests
for i in {1..1000}; do
  curl http://localhost:8080/
  sleep 0.1
done

# View updated metrics in Prometheus/Grafana
```

### Step 13: Configure Metric Retention

> **What:** Configure Metric Retention.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


```bash
# View current retention settings
kubectl get prometheus -n monitoring kube-prometheus-prometheus -o jsonpath='{.spec.retention}'

# Update retention to 30 days
kubectl patch prometheus -n monitoring kube-prometheus-prometheus \
  --type merge \
  --patch '{"spec":{"retention":"30d"}}'

# Check storage usage
kubectl exec -n monitoring prometheus-kube-prometheus-prometheus-0 -- \
  df -h /prometheus
```

### Step 14: Enable Remote Write (Optional)

> **What:** Enable Remote Write (Optional).
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


For long-term storage or centralized monitoring:

```bash
# Example: Configure remote write to Thanos or Cortex
kubectl patch prometheus -n monitoring kube-prometheus-prometheus \
  --type merge \
  --patch '
{
  "spec": {
    "remoteWrite": [
      {
        "url": "http://thanos-receive:19291/api/v1/receive",
        "writeRelabelConfigs": [
          {
            "sourceLabels": ["__name__"],
            "regex": "container_.*",
            "action": "keep"
          }
        ]
      }
    ]
  }
}'
```

### Step 15: Explore Pre-built Dashboards

> **What:** Explore Pre-built Dashboards.
> **Why:** This sets up metrics collection and dashboards before you query cluster and workload health.


In Grafana (http://localhost:3000):

1. **Kubernetes / Compute Resources / Cluster**
   - Overall cluster CPU, memory, network usage
   - Pod counts and resource requests

2. **Kubernetes / Compute Resources / Namespace (Pods)**
   - Per-namespace resource usage
   - Top pods by CPU/memory

3. **Node Exporter / Nodes**
   - Node-level metrics (CPU, memory, disk, network)
   - System load and uptime

4. **Kubernetes / API Server**
   - API request rates
   - Request latency
   - Error rates

## Verification Checklist

- [ ] Prometheus server running and scraping targets
- [ ] Grafana accessible with pre-built dashboards
- [ ] ServiceMonitor detecting sample application
- [ ] Metrics visible in Prometheus UI
- [ ] Custom dashboard displaying application metrics
- [ ] PodMonitor scraping pods directly
- [ ] PrometheusRules loaded
- [ ] Recording rules pre-computing metrics
- [ ] Node exporter providing node metrics
- [ ] kube-state-metrics providing Kubernetes metrics

## Troubleshooting

**ServiceMonitor not discovering targets:**
- Check label selector matches Service labels
- Verify `release: kube-prometheus` label on ServiceMonitor
- Check Prometheus logs: `kubectl logs -n monitoring prometheus-kube-prometheus-prometheus-0 -c prometheus`
- View ServiceMonitor selection: `kubectl get prometheus -n monitoring -o yaml | grep serviceMonitorSelector`

**No metrics appearing:**
- Verify /metrics endpoint works: `kubectl port-forward -n demo-metrics svc/sample-app 8080:8080` then `curl http://localhost:8080/metrics`
- Check scrape interval (default 30s, wait 1-2 minutes)
- View Prometheus targets: http://localhost:9090/targets
- Check for errors on target

**Grafana can't connect to Prometheus:**
- Verify datasource configuration in Grafana: Settings > Data Sources
- Check Prometheus service: `kubectl get svc -n monitoring | grep prometheus`
- Test connectivity: `kubectl run -it --rm debug --image=curlimages/curl --restart=Never -- curl http://kube-prometheus-prometheus.monitoring:9090/-/healthy`

**High memory usage:**
- Reduce retention period
- Decrease scrape interval
- Filter metrics with relabeling
- Add resource limits to Prometheus pod

## Cleanup

```bash
# Delete sample application
kubectl delete namespace demo-metrics

# Stop port-forwards
pkill -f "kubectl port-forward"

# Uninstall monitoring stack (optional)
helm uninstall kube-prometheus -n monitoring
kubectl delete namespace monitoring
```

## Key Takeaways

1. **kube-prometheus-stack** provides complete monitoring solution
2. **ServiceMonitors** define scrape targets declaratively
3. **PodMonitors** scrape pods directly without Services
4. **PromQL** powerful query language for metrics analysis
5. **Grafana dashboards** visualize metrics effectively
6. **PrometheusRules** enable recording and alerting rules
7. **Retention policies** balance storage and history
8. **Node exporter** provides host-level metrics
9. **kube-state-metrics** exposes Kubernetes object metrics
10. **Operator pattern** simplifies Prometheus management

## Next Steps

- **[Lab 02: Logging Stack](../lab-02-logging/)** - EFK/Loki for logs
- Configure AlertManager for notifications
- Set up long-term storage with Thanos
- Create custom exporters for applications
- Implement metric-based autoscaling (HPA)

## Additional Resources

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Prometheus Operator](https://github.com/prometheus-operator/prometheus-operator)
- [PromQL Cheat Sheet](https://promlabs.com/promql-cheat-sheet/)
- [Grafana Dashboards](https://grafana.com/grafana/dashboards/)
- [kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack)
