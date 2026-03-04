# Project 01: Complete Observability Stack

## Project Overview

Deploy and integrate a complete enterprise observability stack including Prometheus, Grafana, Loki, Jaeger, and AlertManager. Configure monitoring for a multi-tier sample application with custom dashboards, log aggregation, distributed tracing, and intelligent alerting.

## Project Objectives

- Deploy production-grade observability infrastructure
- Instrument a sample microservices application
- Create unified dashboards for logs, metrics, and traces
- Configure multi-channel alerting with runbooks
- Implement correlation between observability signals
- Build SRE-focused views for on-call engineers

## Technologies Used

- **Prometheus**: Metrics collection and storage
- **Grafana**: Visualization and dashboards
- **Loki**: Log aggregation
- **Promtail**: Log shipping
- **Jaeger**: Distributed tracing
- **AlertManager**: Alert routing and grouping
- **OpenTelemetry**: Unified instrumentation
- **Node Exporter**: Host metrics
- **kube-state-metrics**: Kubernetes cluster metrics

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│              Complete Observability Stack                    │
└─────────────────────────────────────────────────────────────┘

Applications:
┌──────────┐   ┌──────────┐   ┌──────────┐   ┌──────────┐
│ Frontend │──►│  Orders  │──►│ Inventory│──►│ Database │
│  (React) │   │  (Node)  │   │  (Go)    │   │(Postgres)│
└────┬─────┘   └────┬─────┘   └────┬─────┘   └────┬─────┘
     │              │              │              │
     │ Logs         │ Logs         │ Logs         │ Logs
     │ Metrics      │ Metrics      │ Metrics      │ Metrics
     │ Traces       │ Traces       │ Traces       │
     │              │              │              │
     └──────────────┴──────────────┴──────────────┘
                    │
     ┌──────────────┼──────────────┐
     │              │              │
     ▼              ▼              ▼
┌─────────┐   ┌─────────┐   ┌─────────┐
│Promtail │   │  OTEL   │   │  OTEL   │
│         │   │Collector│   │Collector│
└────┬────┘   └────┬────┘   └────┬────┘
     │             │              │
     │ Logs        │ Metrics      │ Traces
     │             │              │
     ▼             ▼              ▼
┌─────────┐   ┌─────────┐   ┌─────────┐
│  Loki   │   │Promeths │   │ Jaeger  │
│         │   │         │   │         │
│ Storage │   │ Storage │   │ Storage │
└────┬────┘   └────┬────┘   └────┬────┘
     │             │              │
     └─────────────┼──────────────┘
                   │
                   ▼
          ┌────────────────┐
          │    Grafana     │
          │                │
          │ - Dashboards   │
          │ - Explore      │
          │ - Alerts       │
          └────────┬───────┘
                   │
                   ▼
          ┌────────────────┐
          │ AlertManager   │
          │                │
          │ - Slack        │
          │ - PagerDuty    │
          │ - Email        │
          └────────────────┘

Observability Flow:
App → Instrument → Collect → Store → Visualize → Alert
```

## Duration

4-6 hours

## Project Structure

```
projects/04-observability/project-01-complete-stack/
├── README.md
├── infra/
│   ├── prometheus/
│   │   ├── values.yaml
│   │   ├── prometheus.yaml
│   │   └── rules/
│   │       ├── node.yaml
│   │       ├── kubernetes.yaml
│   │       └── application.yaml
│   ├── grafana/
│   │   ├── values.yaml
│   │   ├── dashboards/
│   │   │   ├── cluster.json
│   │   │   ├── application.json
│   │   │   └── logs.json
│   │   └── datasources.yaml
│   ├── loki/
│   │   ├── values.yaml
│   │   └── loki.yaml
│   ├── jaeger/
│   │   ├── values.yaml
│   │   └── jaeger.yaml
│   └── alertmanager/
│       ├── values.yaml
│       └── config.yaml
├── app/
│   ├── frontend/
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── src/
│   ├── orders/
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── src/
│   ├── inventory/
│   │   ├── Dockerfile
│   │   ├── go.mod
│   │   └── main.go
│   └── k8s/
│       ├── frontend.yaml
│       ├── orders.yaml
│       └── inventory.yaml
└── docs/
    ├── runbooks/
    └── dashboards.md
```

## Implementation Steps

### Phase 1: Infrastructure Deployment (60 minutes)

#### Step 1: Create Namespace

```bash
kubectl create namespace monitoring

# Label for easy identification
kubectl label namespace monitoring observability=true
```

#### Step 2: Deploy Prometheus with Helm

```bash
# Add Helm repo
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Create values file
cat <<EOF > prometheus-values.yaml
prometheus:
  prometheusSpec:
    retention: 15d
    retentionSize: "50GB"
    storageSpec:
      volumeClaimTemplate:
        spec:
          accessModes: ["ReadWriteOnce"]
          resources:
            requests:
              storage: 50Gi
    
    # Service monitors
    serviceMonitorSelectorNilUsesHelmValues: false
    podMonitorSelectorNilUsesHelmValues: false
    
    # Scrape configs
    additionalScrapeConfigs:
    - job_name: 'kubernetes-pods'
      kubernetes_sd_configs:
      - role: pod
      relabel_configs:
      - source_labels: [__meta_kubernetes_pod_annotation_prometheus_io_scrape]
        action: keep
        regex: true
      - source_labels: [__meta_kubernetes_pod_annotation_prometheus_io_path]
        action: replace
        target_label: __metrics_path__
        regex: (.+)
      - source_labels: [__address__, __meta_kubernetes_pod_annotation_prometheus_io_port]
        action: replace
        regex: ([^:]+)(?::\d+)?;(\d+)
        replacement: \$1:\$2
        target_label: __address__

alertmanager:
  enabled: true
  alertmanagerSpec:
    retention: 120h

grafana:
  enabled: false  # We'll deploy separately

nodeExporter:
  enabled: true

kubeStateMetrics:
  enabled: true

prometheusOperator:
  enabled:true
EOF

# Install
helm install prometheus prometheus-community/kube-prometheus-stack \
  -n monitoring \
  -f prometheus-values.yaml

# Wait for deployment
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=prometheus -n monitoring --timeout=300s
```

#### Step 3: Deploy Loki for Logs

```bash
# Add Grafana Helm repo
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

# Create Loki values
cat <<EOF > loki-values.yaml
loki:
  auth_enabled: false
  commonConfig:
    replication_factor: 1
  storage:
    type: filesystem

singleBinary:
  replicas: 1
  persistence:
    enabled: true
    size: 10Gi

monitoring:
  selfMonitoring:
    enabled: false
    grafanaAgent:
      installOperator: false

test:
  enabled: false
EOF

# Install Loki
helm install loki grafana/loki \
  -n monitoring \
  -f loki-values.yaml

# Install Promtail (log shipper)
cat <<EOF > promtail-values.yaml
config:
  clients:
    - url: http://loki:3100/loki/api/v1/push
  
  snippets:
    pipelineStages:
    - cri: {}
    - json:
        expressions:
          level: level
          msg: msg
    - labels:
        level:
EOF

helm install promtail grafana/promtail \
  -n monitoring \
  -f promtail-values.yaml
```

#### Step 4: Deploy Jaeger for Tracing

```bash
# Using Jaeger Operator
kubectl create namespace observability
kubectl apply -f https://github.com/jaegertracing/jaeger-operator/releases/download/v1.51.0/jaeger-operator.yaml -n observability

# Wait for operator
kubectl wait --for=condition=available deployment/jaeger-operator -n observability --timeout=300s

# Deploy Jaeger instance
cat <<EOF | kubectl apply -f -
apiVersion: jaegertracing.io/v1
kind: Jaeger
metadata:
  name: jaeger
  namespace: monitoring
spec:
  strategy: allInOne
  allInOne:
    image: jaegertracing/all-in-one:latest
    options:
      log-level: info
  storage:
    type: memory
    options:
      memory:
        max-traces: 100000
  ingress:
    enabled: false
  ui:
    options:
      dependencies:
        menuEnabled: true
      tracking:
        gaID: ""
EOF

kubectl wait --for=condition=ready pod -l app=jaeger -n monitoring --timeout=300s
```

#### Step 5: Deploy Grafana

```bash
cat <<EOF > grafana-values.yaml
replicas: 1

persistence:
  enabled: true
  size: 10Gi

adminPassword: admin123  # Change in production!

datasources:
  datasources.yaml:
    apiVersion: 1
    datasources:
    - name: Prometheus
      type: prometheus
      url: http://prometheus-kube-prometheus-prometheus:9090
      access: proxy
      isDefault: true
    
    - name: Loki
      type: loki
      url: http://loki:3100
      access: proxy
    
    - name: Jaeger
      type: jaeger
      url: http://jaeger-query:16686
      access: proxy

dashboardProviders:
  dashboardproviders.yaml:
    apiVersion: 1
    providers:
    - name: 'default'
      orgId: 1
      folder: ''
      type: file
      disableDeletion: false
      editable: true
      options:
        path: /var/lib/grafana/dashboards/default

dashboards:
  default:
    kubernetes-cluster:
      gnetId: 7249
      revision: 1
      datasource: Prometheus
    
    loki-logs:
      gnetId: 13639
      revision: 2
      datasource: Loki

plugins:
  - grafana-piechart-panel
  - grafana-clock-panel

service:
  type: LoadBalancer
EOF

helm install grafana grafana/grafana \
  -n monitoring \
  -f grafana-values.yaml

# Get admin password
kubectl get secret --namespace monitoring grafana -o jsonpath="{.data.admin-password}" | base64 --decode ; echo

# Get Grafana URL
kubectl get svc grafana -n monitoring
```

### Phase 2: Sample Application (90 minutes)

#### Step 6: Create Frontend Service

```bash
mkdir -p app/frontend/src

# Frontend Dockerfile
cat <<EOF > app/frontend/Dockerfile
FROM node:18-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci --only=production
COPY src/ src/
EXPOSE 3000
CMD ["node", "src/server.js"]
EOF

# package.json
cat <<EOF > app/frontend/package.json
{
  "name": "frontend",
  "version": "1.0.0",
  "dependencies": {
    "express": "^4.18.0",
    "prom-client": "^14.2.0",
    "@opentelemetry/api": "^1.4.0",
    "@opentelemetry/sdk-node": "^0.39.0",
    "@opentelemetry/auto-instrumentations-node": "^0.36.0",
    "@opentelemetry/exporter-trace-otlp-http": "^0.39.0",
    "@opentelemetry/exporter-metrics-otlp-http": "^0.39.0",
    "pino": "^8.11.0"
  }
}
EOF

# Server code with instrumentation
cat <<'EOF' > app/frontend/src/server.js
const { NodeSDK } = require('@opentelemetry/sdk-node');
const { getNodeAutoInstrumentations } = require('@opentelemetry/auto-instrumentations-node');
const { OTLPTraceExporter } = require('@opentelemetry/exporter-trace-otlp-http');
const { OTLPMetricExporter } = require('@opentelemetry/exporter-metrics-otlp-http');
const { Resource } = require('@opentelemetry/resources');
const { SemanticResourceAttributes } = require('@opentelemetry/semantic-conventions');

// Initialize OpenTelemetry
const sdk = new NodeSDK({
  resource: new Resource({
    [SemanticResourceAttributes.SERVICE_NAME]: 'frontend',
    [SemanticResourceAttributes.SERVICE_VERSION]: '1.0.0',
  }),
  traceExporter: new OTLPTraceExporter({
    url: 'http://jaeger-collector:4318/v1/traces',
  }),
  metricExporter: new OTLPMetricExporter({
    url: 'http://otel-collector:4318/v1/metrics',
  }),
  instrumentations: [getNodeAutoInstrumentations()],
});

sdk.start();

// Application code
const express = require('express');
const promClient = require('prom-client');
const axios = require('axios');
const pino = require('pino');

const logger = pino({
  level: 'info',
  formatters: {
    level: (label) => {
      return { level: label };
    },
  },
});

const app = express();
const register = new promClient.Registry();

// Metrics
promClient.collectDefaultMetrics({ register });

const httpRequestDuration = new promClient.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status_code'],
  registers: [register],
});

const httpRequestTotal = new promClient.Counter({
  name: 'http_requests_total',
  help: 'Total HTTP requests',
  labelNames: ['method', 'route', 'status_code'],
  registers: [register],
});

// Middleware
app.use((req, res, next) => {
  const start = Date.now();
  
  res.on('finish', () => {
    const duration = (Date.now() - start) / 1000;
    httpRequestDuration.labels(req.method, req.path, res.statusCode).observe(duration);
    httpRequestTotal.labels(req.method, req.path, res.statusCode).inc();
    
    logger.info({
      method: req.method,
      path: req.path,
      status: res.statusCode,
      duration,
    }, 'HTTP request');
  });
  
  next();
});

// Routes
app.get('/', (req, res) => {
  res.json({ service: 'frontend', status: 'healthy' });
});

app.get('/orders', async (req, res) => {
  try {
    const response = await axios.get('http://orders:8080/orders');
    res.json(response.data);
  } catch (error) {
    logger.error({ error: error.message }, 'Failed to fetch orders');
    res.status(500).json({ error: 'Failed to fetch orders' });
  }
});

app.get('/metrics', async (req, res) => {
  res.set('Content-Type', register.contentType);
  res.end(await register.metrics());
});

app.get('/health', (req, res) => {
  res.json({ status: 'UP' });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  logger.info({ port: PORT }, 'Frontend service started');
});

// Graceful shutdown
process.on('SIGTERM', () => {
  logger.info('SIGTERM received, shutting down gracefully');
  sdk.shutdown().then(() => process.exit(0));
});
EOF
```

#### Step 7: Create Orders Service (similar structure)

```bash
mkdir -p app/orders/src

# orders/package.json and Dockerfile similar to frontend
# orders/src/server.js with inventory service calls
# (Code omitted for brevity - follow same pattern)
```

#### Step 8: Create Inventory Service (Go)

```bash
mkdir -p app/inventory

cat <<EOF > app/inventory/Dockerfile
FROM golang:1.21-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -o inventory .

FROM alpine:latest
RUN apk --no-cache add ca-certificates
WORKDIR /root/
COPY --from=builder /app/inventory .
EXPOSE 8080
CMD ["./inventory"]
EOF

cat <<'EOF' > app/inventory/main.go
package main

import (
    "context"
    "encoding/json"
    "log"
    "net/http"
    "os"
    "os/signal"
    "syscall"
    "time"
    
    "github.com/prometheus/client_golang/prometheus"
    "github.com/prometheus/client_golang/prometheus/promhttp"
    "go.opentelemetry.io/otel"
    "go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracehttp"
    "go.opentelemetry.io/otel/sdk/resource"
    sdktrace "go.opentelemetry.io/otel/sdk/trace"
    semconv "go.opentelemetry.io/otel/semconv/v1.17.0"
)

var (
    httpDuration = prometheus.NewHistogramVec(prometheus.HistogramOpts{
        Name: "http_request_duration_seconds",
        Help: "Duration of HTTP requests",
    }, []string{"method", "path", "status"})
    
    inventoryLevel = prometheus.NewGaugeVec(prometheus.GaugeOpts{
        Name: "inventory_items_total",
        Help: "Current inventory levels",
    }, []string{"product"})
)

func init() {
    prometheus.MustRegister(httpDuration)
    prometheus.MustRegister(inventoryLevel)
    
    // Simulate inventory
    inventoryLevel.WithLabelValues("widget").Set(100)
    inventoryLevel.WithLabelValues("gadget").Set(50)
}

func main() {
    // Initialize OpenTelemetry
    ctx := context.Background()
    
    exporter, err := otlptracehttp.New(ctx,
        otlptracehttp.WithEndpoint("jaeger-collector:4318"),
        otlptracehttp.WithInsecure(),
    )
    if err != nil {
        log.Fatal(err)
    }
    
    tp := sdktrace.NewTracerProvider(
        sdktrace.WithBatcher(exporter),
        sdktrace.WithResource(resource.NewWithAttributes(
            semconv.SchemaURL,
            semconv.ServiceName("inventory"),
            semconv.ServiceVersion("1.0.0"),
        )),
    )
    otel.SetTracerProvider(tp)
    
    // HTTP handlers
    http.HandleFunc("/inventory", inventoryHandler)
    http.Handle("/metrics", promhttp.Handler())
    http.HandleFunc("/health", healthHandler)
    
    server := &http.Server{Addr: ":8080"}
    
    // Graceful shutdown
    go func() {
        log.Println("Inventory service starting on :8080")
        if err := server.ListenAndServe(); err != nil && err != http.ErrServerClosed {
            log.Fatal(err)
        }
    }()
    
    quit := make(chan os.Signal, 1)
    signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
    <-quit
    
    log.Println("Shutting down...")
    ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
    defer cancel()
    
    if err := server.Shutdown(ctx); err != nil {
        log.Fatal(err)
    }
}

func inventoryHandler(w http.ResponseWriter, r *http.Request) {
    start := time.Now()
    
    inventory := map[string]int{
        "widget": 100,
        "gadget": 50,
    }
    
    w.Header().Set("Content-Type", "application/json")
    json.NewEncoder(w).Encode(inventory)
    
    duration := time.Since(start).Seconds()
    httpDuration.WithLabelValues(r.Method, r.URL.Path, "200").Observe(duration)
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
    w.WriteHeader(http.StatusOK)
    json.NewEncoder(w).Encode(map[string]string{"status": "UP"})
}
EOF

cat <<EOF > app/inventory/go.mod
module inventory

go 1.21

require (
    github.com/prometheus/client_golang v1.17.0
    go.opentelemetry.io/otel v1.19.0
    go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracehttp v1.19.0
    go.opentelemetry.io/otel/sdk v1.19.0
)
EOF
```

#### Step 9: Deploy Applications

```bash
# Build and push images (using your registry)
docker build -t myregistry/frontend:v1 app/frontend
docker build -t myregistry/orders:v1 app/orders
docker build -t myregistry/inventory:v1 app/inventory

docker push myregistry/frontend:v1
docker push myregistry/orders:v1
docker push myregistry/inventory:v1

# Kubernetes manifests
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: shop
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: shop
spec:
  replicas: 2
  selector:
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "3000"
        prometheus.io/path: "/metrics"
    spec:
      containers:
      - name: frontend
        image: myregistry/frontend:v1
        ports:
        - containerPort: 3000
        env:
        - name: ORDERS_URL
          value: "http://orders:8080"
        livenessProbe:
          httpGet:
            path: /health
            port: 3000
          initialDelaySeconds: 10
        readinessProbe:
          httpGet:
            path: /health
            port: 3000
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  namespace: shop
spec:
  selector:
    app: frontend
  ports:
  - port: 80
    targetPort: 3000
  type: LoadBalancer
EOF

# Deploy orders and inventory similarly
```

### Phase 3: Dashboards and Alerts (90 minutes)

#### Step 10: Create Application Dashboard

```bash
# Export dashboard JSON (create in Grafana UI first, then export)
# Or use this template:

cat <<'EOF' > app-dashboard.json
{
  "dashboard": {
    "title": "Application Observability",
    "panels": [
      {
        "title": "Request Rate",
        "targets": [
          {
            "expr": "sum(rate(http_requests_total[5m])) by (service)"
          }
        ],
        "type": "graph"
      },
      {
        "title": "Error Rate",
        "targets": [
          {
            "expr": "sum(rate(http_requests_total{status_code=~\"5..\"}[5m])) / sum(rate(http_requests_total[5m]))"
          }
        ],
        "type": "graph"
      },
      {
        "title": "P99 Latency",
        "targets": [
          {
            "expr": "histogram_quantile(0.99, rate(http_request_duration_seconds_bucket[5m]))"
          }
        ],
        "type": "graph"
      },
      {
        "title": "Recent Logs",
        "targets": [
          {
            "expr": "{namespace=\"shop\"}"
          }
        ],
        "type": "logs"
      },
      {
        "title": "Trace Samples",
        "type": "jaeger"
      }
    ]
  }
}
EOF

# Import to Grafana
kubectl create configmap grafana-dashboard-app \
  --from-file=app-dashboard.json \
  -n monitoring \
  -o yaml --dry-run=client | kubectl apply -f -
```

#### Step 11: Configure Alerts

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: application-alerts
  namespace: monitoring
spec:
  groups:
  - name: application
    interval: 30s
    rules:
    - alert: HighErrorRate
      expr: |
        sum(rate(http_requests_total{status_code=~"5.."}[5m]))
        /
        sum(rate(http_requests_total[5m]))
        > 0.05
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High HTTP error rate"
        description: "Error rate is {{ \$value | humanizePercentage }}"
        runbook_url: "https://runbooks.example.com/HighErrorRate"
    
    - alert: HighLatency
      expr: |
        histogram_quantile(0.99,
          rate(http_request_duration_seconds_bucket[5m])
        ) > 1
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High request latency"
        description: "P99 latency is {{ \$value }}s"
    
    - alert: ServiceDown
      expr: up{job="kubernetes-pods"} == 0
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "Service {{ \$labels.job }} is down"
        description: "{{ \$labels.instance }} has been down for 5 minutes"
EOF
```

#### Step 12: Configure AlertManager

```bash
kubectl apply -f - <<EOF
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
      group_by: ['alertname', 'cluster']
      group_wait: 10s
      group_interval: 10s
      repeat_interval: 12h
      receiver: 'slack'
      routes:
      - match:
          severity: critical
        receiver: 'pagerduty'
      - match:
          severity: warning
        receiver: 'slack'
    
    receivers:
    - name: 'slack'
      slack_configs:
      - channel: '#alerts'
        title: '{{ template "slack.default.title" . }}'
        text: '{{ template "slack.default.text" . }}'
    
    - name: 'pagerduty'
      pagerduty_configs:
      - service_key: 'YOUR_PAGERDUTY_KEY'
    
    - name: 'email'
      email_configs:
      - to: 'ops@example.com'
        from: 'alertmanager@example.com'
        smarthost: 'smtp.example.com:587'
        auth_username: 'alertmanager'
        auth_password: 'password'
EOF
```

### Phase 4: Validation and Testing (60 minutes)

#### Step 13: Generate Load

```bash
# Deploy load generator
kubectl run load-gen --image=busybox --restart=Never -- /bin/sh -c \
  "while true; do wget -q -O- http://frontend.shop/orders; sleep 1; done"

# Or use hey for more realistic load
docker run -it --rm williamyeh/hey \
  -z 10m \ -c 10 \
  -q 10 \
  http://frontend.shop/
```

#### Step 14: Verify Metrics Collection

```bash
# Check Prometheus targets
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090

# Visit http://localhost:9090/targets
# Ensure all application pods are UP

# Query metrics
curl -s 'http://localhost:9090/api/v1/query?query=http_requests_total' | jq '.'
```

#### Step 15: Verify Logs in Loki

```bash
# Port-forward Grafana
kubectl port-forward -n monitoring svc/grafana 3000:80

# Login to Grafana (http://localhost:3000)
# Navigate to Explore → Loki
# Query: {namespace="shop"}
# Should see application logs
```

#### Step 16: Verify Traces in Jaeger

```bash
# Port-forward Jaeger
kubectl port-forward -n monitoring svc/jaeger-query 16686:16686

# Visit http://localhost:16686
# Select "frontend" service
# Should see traces with spans across services
```

## Deliverables

### 1. Working Observability Stack

- [ ] Prometheus collecting metrics from all services
- [ ] Grafana dashboards for cluster, applications, logs
- [ ] Loki aggregating logs from all namespaces
- [ ] Jaeger tracing requests across microservices
- [ ] AlertManager routing alerts to Slack/PagerDuty

### 2. Instrumented Application

- [ ] Frontend, Orders, Inventory services deployed
- [ ] OpenTelemetry instrumentation configured
- [ ] Custom metrics exposed
- [ ] Structured logging implemented
- [ ] Distributed tracing enabled

### 3. Documentation

- [ ] Architecture diagram
- [ ] Dashboard screenshots
- [ ] Alert runbooks
- [ ] Troubleshooting guide

## Validation Checklist

```bash
# Run validation script
cat <<'EOF' > validate.sh
#!/bin/bash

echo "🔍 Validating Observability Stack..."

# Check Prometheus
echo -n "Prometheus: "
kubectl get pod -n monitoring -l app.kubernetes.io/name=prometheus -o jsonpath='{.items[0].status.phase}'
echo ""

# Check Loki
echo -n "Loki: "
kubectl get pod -n monitoring -l app.kubernetes.io/name=loki -o jsonpath='{.items[0].status.phase}'
echo ""

# Check Jaeger
echo -n "Jaeger: "
kubectl get pod -n monitoring -l app=jaeger -o jsonpath='{.items[0].status.phase}'
echo ""

# Check Grafana
echo -n "Grafana: "
kubectl get pod -n monitoring -l app.kubernetes.io/name=grafana -o jsonpath='{.items[0].status.phase}'
echo ""

# Check application pods
echo "Application pods:"
kubectl get pods -n shop

# Check metrics endpoint
echo -n "Metrics available: "
kubectl exec -n shop $(kubectl get pod -n shop -l app=frontend -o jsonpath='{.items[0].metadata.name}') \
  -- wget -q -O- http://localhost:3000/metrics | grep -c "http_requests_total"

echo "✅ Validation complete"
EOF

chmod +x validate.sh
./validate.sh
```

## Troubleshooting

### Issue: Prometheus not scraping pods

**Solution**: Verify ServiceMonitor created:
```bash
kubectl get servicemonitor -n shop
```

### Issue: No logs in Loki

**Solution**: Check Promtail DaemonSet:
```bash
kubectl logs -n monitoring -l app.kubernetes.io/name=promtail
```

### Issue: Traces not appearing

**Solution**: Verify OTLP collector endpoint:
```bash
kubectl get svc -n monitoring jaeger-collector
```

## Advanced Enhancements

1. **Add Tempo** for scalable tracing backend
2. **Deploy Mimir** for long-term Prometheus storage
3. **Implement SLO tracking** with sloth
4. **Add cost analysis** with OpenCost
5. **Create synthetic monitoring** with Blackbox Exporter

## Key Learnings

- Unified observability requires correlation between logs, metrics, traces
- Instrumentation should be standardized (OpenTelemetry)
- Dashboards should be role-based (SRE, developer, business)
- Alerts need actionable runbooks
- Storage and retention must be planned carefully

## References

- [Prometheus Operator](https://github.com/prometheus-operator/prometheus-operator)
- [Grafana Loki](https://grafana.com/oss/loki/)
- [Jaeger Tracing](https://www.jaegertracing.io/)
- [OpenTelemetry](https://opentelemetry.io/)
- [The Observability Engineering Book](https://www.oreilly.com/library/view/observability-engineering/9781492076438/)
