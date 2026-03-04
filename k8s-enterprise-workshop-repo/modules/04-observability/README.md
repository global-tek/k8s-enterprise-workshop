# Module 04: Observability

## Overview

Build comprehensive observability into your Kubernetes platforms with monitoring, logging, tracing, and alerting.

## Learning Objectives

- Deploy Prometheus and Grafana for metrics
- Implement centralized logging with OpenSearch/EFK
- Configure distributed tracing with Jaeger
- Set up alerting with AlertManager
- Create SLI/SLO dashboards for SRE practices
- Implement custom metrics and exporters

## Topics Covered

### 1. The Three Pillars of Observability

```
┌─────────────────────────────────────────────┐
│         Metrics (What's happening)          │
│  - Prometheus                               │
│  - Time-series data                         │
│  - Aggregations and trends                  │
├─────────────────────────────────────────────┤
│         Logs (What happened)                │
│  - OpenSearch/EFK                           │
│  - Event details                            │
│  - Debugging information                    │
├─────────────────────────────────────────────┤
│         Traces (Where it happened)          │
│  - Jaeger/Tempo                             │
│  - Request flows                            │
│  - Performance bottlenecks                  │
└─────────────────────────────────────────────┘
```

### 2. Prometheus Stack

```yaml
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: app-metrics
  namespace: monitoring
spec:
  selector:
    matchLabels:
      app: my-app
  endpoints:
  - port: metrics
    interval: 30s
    path: /metrics
---
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: app-alerts
  namespace: monitoring
spec:
  groups:
  - name: app
    interval: 30s
    rules:
    - alert: HighErrorRate
      expr: |
        rate(http_requests_total{status=~"5.."}[5m]) > 0.05
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "High error rate detected"
        description: "Error rate is {{ $value }} errors/sec"
```

### 3. Logging Stack

**FluentBit DaemonSet** for log collection:
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: fluent-bit-config
  namespace: logging
data:
  fluent-bit.conf: |
    [SERVICE]
        Flush         5
        Daemon        off
        Log_Level     info

    [INPUT]
        Name              tail
        Tag               kube.*
        Path              /var/log/containers/*.log
        Parser            docker
        DB                /var/log/flb.db
        Mem_Buf_Limit     5MB

    [FILTER]
        Name                kubernetes
        Match               kube.*
        Kube_URL            https://kubernetes.default.svc:443
        Merge_Log           On
        Keep_Log            Off
        K8S-Logging.Parser  On
        K8S-Logging.Exclude On

    [OUTPUT]
        Name            es
        Match           kube.*
        Host            opensearch
        Port            9200
        Index           kubernetes
        Type            _doc
```

### 4. Distributed Tracing

```yaml
apiVersion: jaegertracing.io/v1
kind: Jaeger
metadata:
  name: jaeger
  namespace: observability
spec:
  strategy: production
  storage:
    type: elasticsearch
    elasticsearch:
      nodeCount: 3
      redundancyPolicy: SingleRedundancy
      storage:
        size: 50Gi
  ingress:
    enabled: true
    hosts:
      - jaeger.example.com
```

### 5. Grafana Dashboards

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: kubernetes-dashboard
  namespace: monitoring
  labels:
    grafana_dashboard: "1"
data:
  kubernetes-cluster.json: |
    {
      "dashboard": {
        "title": "Kubernetes Cluster Overview",
        "panels": [
          {
            "title": "CPU Usage",
            "targets": [{
              "expr": "sum(rate(container_cpu_usage_seconds_total[5m])) by (node)"
            }]
          },
          {
            "title": "Memory Usage",
            "targets": [{
              "expr": "sum(container_memory_working_set_bytes) by (node)"
            }]
          }
        ]
      }
    }
```

### 6. SLI/SLO Monitoring

**Service Level Indicators**:
- Request latency (p50, p95, p99)
- Error rate
- Availability
- Throughput

**Service Level Objectives**:
```yaml
apiVersion: openslo/v1alpha1
kind: SLO
metadata:
  name: api-availability
spec:
  service: api-service
  indicator:
    metadata:
      name: availability
    spec:
      ratioMetric:
        good:
          promql: sum(rate(http_requests_total{status!~"5.."}[5m]))
        total:
          promql: sum(rate(http_requests_total[5m]))
  objectives:
  - displayName: "99.9% availability"
    target: 0.999
    timeWindow:
      duration: 30d
      calendar:
        startTime: 2024-01-01T00:00:00Z
```

## Labs

1. **[Lab 01: Prometheus Stack](../../labs/04-observability/lab-01-prometheus)** - Deploy monitoring
2. **[Lab 02: Logging Pipeline](../../labs/04-observability/lab-02-logging)** - Centralized logs
3. **[Lab 03: Distributed Tracing](../../labs/04-observability/lab-03-tracing)** - Jaeger setup
4. **[Lab 04: Grafana Dashboards](../../labs/04-observability/lab-04-grafana)** - Custom dashboards
5. **[Lab 05: Alerting](../../labs/04-observability/lab-05-alerting)** - AlertManager config

## Projects

1. **[Complete Observability Platform](../../projects/04-observability/project-01-platform)** - Full stack deployment
2. **[SRE Dashboard](../../projects/04-observability/project-02-sre)** - SLI/SLO tracking
3. **[Automated Incident Response](../../projects/04-observability/project-03-automation)** - Self-healing systems

## Best Practices

- **Use labels consistently** for filtering and grouping
- **Set appropriate retention** periods for metrics and logs
- **Create actionable alerts** (avoid alert fatigue)
- **Monitor the monitoring** system itself
- **Use dashboards as code** (GitOps)
- **Implement log sampling** for high-volume systems

## Tools

- **Prometheus**: Metrics collection
- **Grafana**: Visualization
- **OpenSearch/EFK**: Log aggregation
- **Jaeger/Tempo**: Distributed tracing
- **AlertManager**: Alert routing
- **Thanos**: Long-term Prometheus storage
- **Loki**: Log aggregation (Prometheus for logs)

## Next Steps

Proceed to **[Module 05: Service Mesh](../05-service-mesh/README.md)** for advanced traffic management.

---

**You can't improve what you don't measure.**