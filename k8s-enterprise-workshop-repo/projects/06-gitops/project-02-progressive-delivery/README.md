# Project 02: Progressive Delivery Pipeline with ArgoCD and Flagger

## Project Overview

Build an end-to-end progressive delivery pipeline combining ArgoCD for GitOps, Flagger for automated canary deployments, and metric-based promotion decisions. This project demonstrates production-grade continuous deployment with automated testing, rollback, and observability.

## Project Objectives

- Integrate ArgoCD with Flagger for progressive delivery
- Implement automated canary analysis with Prometheus
- Configure A/B testing and blue-green strategies
- Set up webhook notifications for deployment events
- Implement automated rollback on failures
- Configure load testing during canary phases
- Integrate with multiple service meshes (Istio, Linkerd)
- Build deployment approval workflows

## Technologies Used

- **ArgoCD 2.9**: GitOps continuous delivery
- **Flagger 1.33**: Progressive delivery operator
- **Istio 1.20** or **Linkerd 2.14**: Service mesh
- **Prometheus**: Metrics collection
- **Grafana**: Visualization and alerting
- **Flagger LoadTester**: Automated load generation
- **Slack/MS Teams**: Notifications

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│      Progressive Delivery Pipeline Architecture            │
└────────────────────────────────────────────────────────────┘

Git Push Flow:
┌─────────────┐
│   Git Repo  │
│   (Source)  │
└──────┬──────┘
       │ 1. Push new version
       ▼
┌─────────────────────┐
│   ArgoCD Sync       │
│   - Detect change   │
│   - Apply manifests │
└──────┬──────────────┘
       │ 2. Update Canary resource
       ▼
┌─────────────────────┐        ┌──────────────────┐
│   Flagger           │───────▶│  Service Mesh    │
│   - Create canary   │        │  (Traffic Split) │
│   - Progressive     │        └──────────────────┘
│     rollout         │
└──────┬──────────────┘
       │
       │ 3. Run analysis
       ▼
┌─────────────────────────────────────────────┐
│   Canary Analysis                           │
│   ┌──────────┐  ┌──────────┐  ┌──────────┐│
│   │Prometheus│  │Load Test │  │ Webhooks ││
│   │ Metrics  │  │  Traffic │  │Integration││
│   └──────────┘  └──────────┘  └──────────┘│
└─────────────┬───────────────────────────────┘
              │
              ▼
       ┌──────────────┐
       │   Decision   │
       │   Promote or │
       │   Rollback   │
       └──────┬───────┘
              │
       ┌──────┴───────┐
       ▼              ▼
┌────────────┐  ┌────────────┐
│  Promote   │  │  Rollback  │
│  to Stable │  │  to Last   │
└────────────┘  └────────────┘

Traffic Progression:
Stage 1: 0%  → 5%  Canary (validate deployment)
Stage 2: 5%  → 10% (load test + metrics)
Stage 3: 10% → 25% (normal traffic analysis)
Stage 4: 25% → 50% (extended analysis)
Stage 5: 50% → 100% (final promotion)
```

## Duration

8-10 hours

## Project Structure

```
projects/06-gitops/project-02-progressive-delivery/
├── README.md
├── infrastructure/
│   ├── argocd/
│   │   └── applications.yaml
│   ├── flagger/
│   │   ├── installation.yaml
│   │   └── loadtester.yaml
│   ├── istio/
│   │   └── installation.yaml
│   └── prometheus/
│       └── configuration.yaml
├── applications/
│   ├── demo-app/
│   │   ├── base/
│   │   │   ├── deployment.yaml
│   │   │   ├── service.yaml
│   │   │   └── kustomization.yaml
│   │   ├── canary/
│   │   │   ├── canary.yaml
│   │   │   ├── metric-templates.yaml
│   │   │   └── kustomization.yaml
│   │   └── blue-green/
│   │       └── canary-bluegreen.yaml
│   └── e-commerce/
│       ├── frontend/
│       │   └── canary.yaml
│       ├── api-gateway/
│       │   └── canary.yaml
│       └── backend-services/
│           └── canary.yaml
├── analysis/
│   ├── metric-templates/
│   │   ├── request-success-rate.yaml
│   │   ├── request-duration.yaml
│   │   └── error-rate.yaml
│   ├── alert-providers/
│   │   ├── slack.yaml
│   │   └── teams.yaml
│   └── webhooks/
│       ├── pre-rollout.yaml
│       └── post-rollout.yaml
├── testing/
│   ├── load-tests/
│   │   └── k6-scripts/
│   └── smoke-tests/
│       └── test-suite.yaml
└── docs/
    ├── deployment-workflow.md
    ├── metrics-guide.md
    └── troubleshooting.md
```

## Implementation Steps

### Phase 1: Infrastructure Setup (2 hours)

#### Step 1: Install Flagger

```bash
# Add Flagger Helm repository
helm repo add flagger https://flagger.app
helm repo update

# Install Flagger with Istio integration
helm upgrade -i flagger flagger/flagger \
  --namespace flagger-system \
  --create-namespace \
  --set meshProvider=istio \
  --set metricsServer=http://prometheus.istio-system:9090 \
  --set slack.url=https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK \
  --set slack.channel=deployments \
  --set slack.user=flagger

# Verify installation
kubectl -n flagger-system rollout status deployment/flagger

# Install Flagger LoadTester
helm upgrade -i flagger-loadtester flagger/loadtester \
  --namespace flagger-system \
  --set cmd.timeout=1h

# Verify loadtester
kubectl -n flagger-system get pods -l app=flagger-loadtester
```

#### Step 2: Configure Prometheus for Flagger Metrics

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: prometheus-flagger
  namespace: istio-system
data:
  prometheus.yml: |
    global:
      scrape_interval: 15s
      evaluation_interval: 15s
    
    scrape_configs:
    # Istio mesh metrics
    - job_name: 'istio-mesh'
      kubernetes_sd_configs:
      - role: endpoints
        namespaces:
          names:
          - istio-system
      relabel_configs:
      - source_labels: [__meta_kubernetes_service_name, __meta_kubernetes_endpoint_port_name]
        action: keep
        regex: istio-telemetry;prometheus
    
    # Envoy sidecar metrics
    - job_name: 'envoy-stats'
      metrics_path: /stats/prometheus
      kubernetes_sd_configs:
      - role: pod
      relabel_configs:
      - source_labels: [__meta_kubernetes_pod_container_port_name]
        action: keep
        regex: '.*-envoy-prom'
      - source_labels: [__address__, __meta_kubernetes_pod_annotation_prometheus_io_port]
        action: replace
        regex: ([^:]+)(?::\d+)?;(\d+)
        replacement: \$1:15090
        target_label: __address__
      - action: labelmap
        regex: __meta_kubernetes_pod_label_(.+)
      - source_labels: [__meta_kubernetes_namespace]
        target_label: namespace
      - source_labels: [__meta_kubernetes_pod_name]
        target_label: pod_name
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: flagger
  namespace: flagger-system
spec:
  selector:
    matchLabels:
      app: flagger
  endpoints:
  - port: http-metrics
EOF
```

### Phase 2: Canary Deployment Configuration (2 hours)

#### Step 3: Create Demo Application

```bash
# Create namespace with Istio injection
kubectl create namespace production
kubectl label namespace production istio-injection=enabled

# Create demo application
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: podinfo
  namespace: production
  labels:
    app: podinfo
spec:
  minReadySeconds: 5
  revisionHistoryLimit: 5
  progressDeadlineSeconds: 60
  strategy:
    rollingUpdate:
      maxUnavailable: 1
    type: RollingUpdate
  selector:
    matchLabels:
      app: podinfo
  template:
    metadata:
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "9797"
      labels:
        app: podinfo
    spec:
      containers:
      - name: podinfod
        image: ghcr.io/stefa nprodan/podinfo:6.5.0
        imagePullPolicy: IfNotPresent
        ports:
        - name: http
          containerPort: 9898
          protocol: TCP
        - name: http-metrics
          containerPort: 9797
          protocol: TCP
        - name: grpc
          containerPort: 9999
          protocol: TCP
        command:
        - ./podinfo
        - --port=9898
        - --port-metrics=9797
        - --grpc-port=9999
        - --grpc-service-name=podinfo
        - --level=info
        - --random-delay=false
        - --random-error=false
        env:
        - name: PODINFO_UI_COLOR
          value: "#34577c"
        livenessProbe:
          exec:
            command:
            - podcli
            - check
            - http
            - localhost:9898/healthz
          initialDelaySeconds: 5
          timeoutSeconds: 5
        readinessProbe:
          exec:
            command:
            - podcli
            - check
            - http
            - localhost:9898/readyz
          initialDelaySeconds: 5
          timeoutSeconds: 5
        resources:
          limits:
            cpu: 2000m
            memory: 512Mi
          requests:
            cpu: 100m
            memory: 64Mi
---
apiVersion: v1
kind: Service
metadata:
  name: podinfo
  namespace: production
  labels:
    app: podinfo
spec:
  type: ClusterIP
  ports:
  - port: 9898
    targetPort: http
    protocol: TCP
    name: http
  - port: 9797
    targetPort: http-metrics
    protocol: TCP
    name: http-metrics
  selector:
    app: podinfo
EOF
```

#### Step 4: Create Canary Resource

```bash
cat <<EOF | kubectl apply -f -
apiVersion: flagger.app/v1beta1
kind: Canary
metadata:
  name: podinfo
  namespace: production
spec:
  # Deployment reference
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: podinfo
  
  # HPA reference (optional)
  autoscalerRef:
    apiVersion: autoscaling/v2
    kind: HorizontalPodAutoscaler
    name: podinfo
  
  # Service mesh provider
  provider: istio
  
  # Service configuration
  service:
    # Service port
    port: 9898
    # Container port
    targetPort: 9898
    # Gateway configuration
    gateways:
    - public-gateway.istio-system.svc.cluster.local
    # VirtualService hosts
    hosts:
    - podinfo.example.com
    # Traffic policy
    trafficPolicy:
      tls:
        mode: ISTIO_MUTUAL
    # Retry policy
    retries:
      attempts: 3
      perTryTimeout: 1s
      retryOn: "gateway-error,connect-failure,refused-stream"
  
  # Analysis configuration
  analysis:
    # Schedule interval
    interval: 1m
    # Max number of failed metric checks before rollback
    threshold: 5
    # Max traffic percentage routed to canary
    maxWeight: 50
    # Canary increment step
    stepWeight: 5
    # Prometheus checks
    metrics:
    - name: request-success-rate
      # Minimum req success rate (non 5xx responses)
      thresholdRange:
        min: 99
      interval: 1m
    - name: request-duration
      # Maximum req duration P99
      thresholdRange:
        max: 500
      interval: 30s
    # Load testing
    webhooks:
    - name: load-test
      type: rollout
      url: http://flagger-loadtester.flagger-system/
      timeout: 5s
      metadata:
        type: cmd
        cmd: "hey -z 1m -q 10 -c 2 http://podinfo.production:9898/"
    - name: smoke-test
      type: pre-rollout
      url: http://flagger-loadtester.flagger-system/
      timeout: 15s
      metadata:
        type: cmd
        cmd: "curl -sd 'test' http://podinfo-canary.production:9898/token | grep token"
    - name: acceptance-test
      type: pre-rollout
      url: http://flagger-loadtester.flagger-system/
      timeout: 10s
      metadata:
        type: bash
        cmd: "curl -s http://podinfo-canary.production:9898/ | grep OK"
    # Notification webhooks
    - name: slack-notification
      type: event
      url: https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK
      metadata:
        summary: "Canary deployment"
        details: |
          Canary {{ .Name }} in {{ .Namespace }}:
          {{ .Message }}
EOF

# Create metric templates
cat <<EOF | kubectl apply -f -
apiVersion: flagger.app/v1beta1
kind: MetricTemplate
metadata:
  name: request-success-rate
  namespace: production
spec:
  provider:
    type: prometheus
    address: http://prometheus.istio-system:9090
  query: |
    sum(
      rate(
        istio_requests_total{
          reporter="destination",
          destination_workload_namespace="{{ namespace }}",
          destination_workload="{{ target }}",
          response_code!~"5.*"
        }[{{ interval }}]
      )
    )
    /
    sum(
      rate(
        istio_requests_total{
          reporter="destination",
          destination_workload_namespace="{{ namespace }}",
          destination_workload="{{ target }}"
        }[{{ interval }}]
      )
    )
    * 100
---
apiVersion: flagger.app/v1beta1
kind: MetricTemplate
metadata:
  name: request-duration
  namespace: production
spec:
  provider:
    type: prometheus
    address: http://prometheus.istio-system:9090
  query: |
    histogram_quantile(
      0.99,
      sum(
        rate(
          istio_request_duration_milliseconds_bucket{
            reporter="destination",
            destination_workload_namespace="{{ namespace }}",
            destination_workload="{{ target }}"
          }[{{ interval }}]
        )
      ) by (le)
    )
EOF
```

### Phase 3: Automated Analysis (2 hours)

#### Step 5: Configure Advanced Metric Templates

```bash
cat <<EOF | kubectl apply -f -
# Error rate metric
apiVersion: flagger.app/v1beta1
kind: MetricTemplate
metadata:
  name: error-rate
  namespace: production
spec:
  provider:
    type: prometheus
    address: http://prometheus.istio-system:9090
  query: |
    sum(
      rate(
        istio_requests_total{
          reporter="destination",
          destination_workload_namespace="{{ namespace }}",
          destination_workload="{{ target }}",
          response_code=~"5.*"
        }[{{ interval }}]
      )
    )
    /
    sum(
      rate(
        istio_requests_total{
          reporter="destination",
          destination_workload_namespace="{{ namespace }}",
          destination_workload="{{ target }}"
        }[{{ interval }}]
      )
    )
    * 100
---
# Latency P50 metric
apiVersion: flagger.app/v1beta1
kind: MetricTemplate
metadata:
  name: latency-p50
  namespace: production
spec:
  provider:
    type: prometheus
    address: http://prometheus.istio-system:9090
  query: |
    histogram_quantile(
      0.50,
      sum(
        rate(
          istio_request_duration_milliseconds_bucket{
            reporter="destination",
            destination_workload_namespace="{{ namespace }}",
            destination_workload="{{ target }}"
          }[{{ interval }}]
        )
      ) by (le)
    )
---
# Custom business metric - conversion rate
apiVersion: flagger.app/v1beta1
kind: MetricTemplate
metadata:
  name: conversion-rate
  namespace: production
spec:
  provider:
    type: prometheus
    address: http://prometheus.istio-system:9090
  query: |
    sum(
      rate(
        http_requests_total{
          namespace="{{ namespace }}",
          deployment="{{ target }}",
          endpoint="/checkout"
        }[{{ interval }}]
      )
    )
    /
    sum(
      rate(
        http_requests_total{
          namespace="{{ namespace }}",
          deployment="{{ target }}",
          endpoint="/products"
        }[{{ interval }}]
      )
    )
    * 100
EOF

# Update canary to use additional metrics
kubectl patch canary podinfo -n production --type merge -p '
{
  "spec": {
    "analysis": {
      "metrics": [
        {
          "name": "request-success-rate",
          "thresholdRange": {
            "min": 99
          },
          "interval": "1m"
        },
        {
          "name": "request-duration",
          "thresholdRange": {
            "max": 500
          },
          "interval": "30s"
        },
        {
          "name": "error-rate",
          "thresholdRange": {
            "max": 1
          },
          "interval": "1m"
        },
        {
          "name": "latency-p50",
          "thresholdRange": {
            "max": 200
          },
          "interval": "1m"
        }
      ]
    }
  }
}'
```

#### Step 6: Configure A/B Testing

```bash
cat <<EOF | kubectl apply -f -
apiVersion: flagger.app/v1beta1
kind: Canary
metadata:
  name: podinfo-ab
  namespace: production
spec:
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: podinfo
  
  provider: istio
  
  service:
    port: 9898
    gateways:
    - public-gateway.istio-system.svc.cluster.local
    hosts:
    - podinfo-ab.example.com
    # A/B testing based on headers
    match:
    - headers:
        user-type:
          exact: "beta-tester"
    retries:
      attempts: 3
      perTryTimeout: 1s
  
  analysis:
    interval: 1m
    threshold: 10
    iterations: 10
    # A/B testing configuration
    match:
    - headers:
        user-type:
          exact: "beta-tester"
    
    metrics:
    - name: request-success-rate
      thresholdRange:
        min: 99
      interval: 1m
    
    webhooks:
    - name: load-test-beta-users
      type: rollout
      url: http://flagger-loadtester.flagger-system/
      metadata:
        type: cmd
        cmd: "hey -z 1m -q 10 -c 2 -H 'user-type: beta-tester' http://podinfo-ab.example.com/"
EOF
```

### Phase 4: Blue-Green Deployments (1 hour)

#### Step 7: Configure Blue-Green Strategy

```bash
cat <<EOF | kubectl apply -f -
apiVersion: flagger.app/v1beta1
kind: Canary
metadata:
  name: podinfo-bluegreen
  namespace: production
spec:
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: podinfo
  
  provider: kubernetes
  
  service:
    port: 9898
  
  analysis:
    interval: 1m
    threshold: 5
    iterations: 10
    
    # Blue-Green strategy
    # Traffic switches from blue to green all at once
    stepWeight: 100
    maxWeight: 100
    
    metrics:
    - name: request-success-rate
      thresholdRange:
        min: 99
      interval: 1m
    
    webhooks:
    # Pre-rollout checks on green
    - name: smoke-test-green
      type: pre-rollout
      url: http://flagger-loadtester.flagger-system/
      timeout: 30s
      metadata:
        type: bash
        cmd: |
          curl -s http://podinfo-canary.production:9898/healthz | grep OK &&
          curl -s http://podinfo-canary.production:9898/api/info | jq -e '.version'
    
    # Manual approval (pause until approved)
    - name: manual-approval
      type: confirm-rollout
      url: http://flagger-loadtester.flagger-system/gate/approve
    
    # Rollout to production
    - name: promote-to-production
      type: rollout
      url: http://flagger-loadtester.flagger-system/
      metadata:
        type: bash
        cmd: "echo 'Promoting to production'"
    
    # Post-rollout verification
    - name: verify-production
      type: post-rollout
      url: http://flagger-loadtester.flagger-system/
      timeout: 30s
      metadata:
        type: bash
        cmd: "curl -s http://podinfo.production:9898/healthz | grep OK"
EOF
```

### Phase 5: ArgoCD Integration (2 hours)

#### Step 8: Create ArgoCD Application for Canary

```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: podinfo-canary
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/podinfo-canary.git
    targetRevision: main
    path: production
  
  destination:
    server: https://kubernetes.default.svc
    namespace: production
  
  syncPolicy:
    automated:
      prune: false  # Don't prune - Flagger manages canary resources
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
    # Ignore Flagger-managed resources
    - RespectIgnoreDifferences=true
  
  # Ignore differences in Flagger-managed fields
  ignoreDifferences:
  - group: apps
    kind: Deployment
    jsonPointers:
    - /spec/replicas  # Flagger controls replicas
  - group: v1
    kind: Service
    jsonPointers:
    - /spec/selector  # Flagger modifies selectors
EOF
```

#### Step 9: Configure Progressive Delivery Notification

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: flagger-slack-webhook
  namespace: flagger-system
data:
  slack-webhook-url: https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK
---
apiVersion: flagger.app/v1beta1
kind: AlertProvider
metadata:
  name: slack
  namespace: flagger-system
spec:
  type: slack
  channel: deployments
  username: flagger
  address: https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK
---
# Configure canary to use alert provider
apiVersion: flagger.app/v1beta1
kind: Canary
metadata:
  name: podinfo
  namespace: production
spec:
  # ... existing spec ...
  
  analysis:
    # ... existing analysis ...
    
    alerts:
    - name: "canary deployment"
      severity: info
      providerRef:
        name: slack
        namespace: flagger-system
EOF
```

### Phase 6: Testing and Validation (1 hour)

#### Step 10: Trigger Canary Deployment

```bash
# Update deployment image to trigger canary
kubectl -n production set image deployment/podinfo \
  podinfod=ghcr.io/stefanprodan/podinfo:6.5.1

# Watch canary progress
watch kubectl -n production get canary podinfo

# View canary events
kubectl -n production describe canary podinfo

# Check Flagger logs
kubectl -n flagger-system logs deployment/flagger -f

# Monitor traffic split
kubectl -n production get virtualservice podinfo -o yaml

# View metrics in Grafana
# http://grafana.example.com/d/flagger-canary
```

## Validation

### Canary Deployment Flow

```bash
# Initial state
kubectl get canary podinfo -n production
# STATUS: Initialized

# Trigger deployment
kubectl set image deployment/podinfo podinfod=ghcr.io/stefanprodan/podinfo:6.5.2 -n production

# Watch progression
watch kubectl get canary,deploy,svc -n production

# Expected flow:
# 1. Progressing (0% → 5%)
# 2. Progressing (5% → 10%)
# 3. Progressing (10% → 25%)
# 4. Progressing (25% → 50%)
# 5. Promoting (50% → 100%)
# 6. Succeeded

# Check traffic distribution
kubectl get virtualservice podinfo -n production -o yaml | grep weight
```

### Rollback Scenario

```bash
# Deploy bad version (high error rate)
kubectl set image deployment/podinfo \
  podinfod=ghcr.io/stefanprodan/podinfo:6.5.0-bad -n production

# Watch automatic rollback
watch kubectl get canary podinfo -n production

# Expected: Canary will fail analysis and rollback
# STATUS: Failed

# Verify stable version still serving traffic
curl http://podinfo.example.com
```

## Key Learnings

1. **Progressive delivery** - Gradual traffic shifting with validation
2. **Automated analysis** - Metric-based promotion decisions
3. **Flagger integration** - Seamless ArgoCD + Flagger workflow
4. **Multiple strategies** - Canary, A/B, blue-green
5. **Automated testing** - Load testing during rollout
6. **Automated rollback** - Self-healing on failures
7. **Observability** - Comprehensive metrics and notifications

## References

- [Flagger Documentation](https://docs.flagger.app/)
- [Progressive Delivery](https://flagger.app/usage/progressive-delivery/)
- [ArgoCD + Flagger](https://flagger.app/tutorials/argo-cd-progressive-delivery/)
