# Lab 04: Chaos Engineering with Chaos Mesh

## Lab Overview

Learn chaos engineering principles and practices using Chaos Mesh. This lab covers controlled failure injection to validate system resilience, automated chaos experiments, observability during chaos, and building confidence in disaster recovery procedures.

## Lab Objectives

- Install and configure Chaos Mesh
- Inject pod failures and network chaos
- Simulate stress and I/O failures
- Perform time chaos experiments
- Create automated chaos scenarios
- Build chaos experiment workflows
- Measure and improve system resilience

## Prerequisites

- Kubernetes cluster
- kubectl configured
- Helm 3.x installed
- Monitoring stack (Prometheus/Grafana)
- Sample application deployed

## Technologies Used

- **Chaos Mesh**: Chaos engineering platform
- **Prometheus**: Metrics collection
- **Grafana**: Chaos dashboards
- **Argo Workflows**: Chaos automation

## Lab Duration

2 hours

## Lab Structure

```
lab-04-chaos-engineering/
├── README.md
├── installation/
│   └── chaos-mesh-install.sh
├── experiments/
│   ├── pod-chaos/
│   │   ├── pod-kill.yaml
│   │   └── pod-failure.yaml
│   ├── network-chaos/
│   │   ├── network-delay.yaml
│   │   ├── network-loss.yaml
│   │   └── network-partition.yaml
│   ├── stress-chaos/
│   │   ├── cpu-stress.yaml
│   │   └── memory-stress.yaml
│   ├── io-chaos/
│   │   └── disk-failure.yaml
│   └── time-chaos/
│       └── clock-skew.yaml
├── workflows/
│   ├── chaos-workflow.yaml
│   └── scheduled-chaos.yaml
├── observability/
│   ├── chaos-dashboard.yaml
│   └── alerts.yaml
└── scenarios/
    ├── black-friday.yaml
    └── region-failover.yaml
```

## Exercise 1: Install Chaos Mesh (15 minutes)

### Step 1: Install Chaos Mesh

> **What:** Install Chaos Mesh.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Add Chaos Mesh Helm repository
helm repo add chaos-mesh https://charts.chaos-mesh.org
helm repo update

# Create namespace
kubectl create namespace chaos-mesh

# Install Chaos Mesh
helm install chaos-mesh chaos-mesh/chaos-mesh \
  --namespace chaos-mesh \
  --version 2.6.0 \
  --set chaosDaemon.runtime=containerd \
  --set chaosDaemon.socketPath=/run/containerd/containerd.sock \
  --set dashboard.create=true \
  --set dashboard.service.type=LoadBalancer

# Wait for all pods to be ready
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/instance=chaos-mesh \
  -n chaos-mesh \
  --timeout=300s

# Get dashboard URL
kubectl get svc -n chaos-mesh chaos-dashboard

# Port-forward to access dashboard locally
kubectl port-forward -n chaos-mesh svc/chaos-dashboard 2333:2333 &

echo "Chaos Mesh Dashboard: http://localhost:2333"
```

### Step 2: Deploy Sample Application

> **What:** Deploy Sample Application.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Create namespace for chaos experiments
kubectl create namespace chaos-demo

# Deploy sample web application
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: chaos-demo
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web-app
  template:
    metadata:
      labels:
        app: web-app
    spec:
      containers:
      - name: web
        image: nginx:1.25
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 500m
            memory: 512Mi
        livenessProbe:
          httpGet:
            path: /
            port: 80
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /
            port: 80
          periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: web-app
  namespace: chaos-demo
spec:
  selector:
    app: web-app
  ports:
  - port: 80
    targetPort: 80
  type: LoadBalancer
---
# Deploy backend service
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend-api
  namespace: chaos-demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: backend-api
  template:
    metadata:
      labels:
        app: backend-api
    spec:
      containers:
      - name: api
        image: hashicorp/http-echo:latest
        args:
        - "-text=Backend API Response"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
        resources:
          requests:
            cpu: 50m
            memory: 64Mi
---
apiVersion: v1
kind: Service
metadata:
  name: backend-api
  namespace: chaos-demo
spec:
  selector:
    app: backend-api
  ports:
  - port: 8080
    targetPort: 8080
EOF

# Wait for deployments
kubectl wait --for=condition=available deployment \
  --all -n chaos-demo --timeout=120s
```

## Exercise 2: Pod Chaos Experiments (25 minutes)

### Step 3: Pod Kill Experiment

> **What:** Pod Kill Experiment.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Kill random pods to test resilience
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: pod-kill
  namespace: chaos-demo
spec:
  action: pod-kill
  mode: one  # Kill one pod at a time
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  scheduler:
    cron: "@every 2m"  # Kill a pod every 2 minutes
  duration: "30s"
EOF

# Watch pods being killed and recreated
kubectl get pods -n chaos-demo -w

# Check experiment status
kubectl describe podchaos pod-kill -n chaos-demo

# View experiment events
kubectl get events -n chaos-demo --sort-by='.lastTimestamp'
```

### Step 4: Pod Failure Experiment

> **What:** Pod Failure Experiment.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Make pods fail (containers crash)
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: pod-failure
  namespace: chaos-demo
spec:
  action: pod-failure
  mode: fixed-percent
  value: "50"  # Affect 50% of pods
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: backend-api
  duration: "2m"
  scheduler:
    cron: "@every 5m"
EOF

# Monitor pod failures
kubectl get pods -n chaos-demo -l app=backend-api -w
```

### Step 5: Container Kill Experiment

> **What:** Container Kill Experiment.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Kill specific container in pods
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: container-kill
  namespace: chaos-demo
spec:
  action: container-kill
  mode: all  # Affect all matching pods
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  containerNames:
  - web
  duration: "30s"
EOF
```

## Exercise 3: Network Chaos Experiments (25 minutes)

### Step 6: Network Delay

> **What:** Network Delay.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Add network latency
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: NetworkChaos
metadata:
  name: network-delay
  namespace: chaos-demo
spec:
  action: delay
  mode: all
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  delay:
    latency: "500ms"      # Add 500ms delay
    correlation: "50"     # 50% correlation (realistic variation)
    jitter: "100ms"       # ±100ms jitter
  duration: "2m"
  direction: to          # Delay outgoing traffic
  target:
    mode: all
    selector:
      namespaces:
      - chaos-demo
      labelSelectors:
        app: backend-api
EOF

# Test latency impact
kubectl run -n chaos-demo test-pod --rm -it --restart=Never \
  --image=curlimages/curl -- sh -c \
  "time curl http://backend-api:8080"
```

### Step 7: Network Packet Loss

> **What:** Network Packet Loss.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Simulate packet loss
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: NetworkChaos
metadata:
  name: network-loss
  namespace: chaos-demo
spec:
  action: loss
  mode: all
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  loss:
    loss: "25"           # 25% packet loss
    correlation: "25"    # Correlation for burst loss
  duration: "3m"
  direction: to
  target:
    mode: all
    selector:
      namespaces:
      - chaos-demo
      labelSelectors:
        app: backend-api
EOF

# Monitor error rate increase
kubectl logs -n chaos-demo -l app=web-app --tail=50
```

### Step 8: Network Partition

> **What:** Network Partition.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Create network partition (split brain scenario)
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: NetworkChaos
metadata:
  name: network-partition
  namespace: chaos-demo
spec:
  action: partition
  mode: all
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  direction: both
  target:
    mode: all
    selector:
      namespaces:
      - chaos-demo
      labelSelectors:
        app: backend-api
  duration: "1m"
EOF

# Test connectivity during partition
kubectl exec -n chaos-demo deployment/web-app -- \
  curl -m 5 http://backend-api:8080 || echo "Connection failed (expected)"
```

### Step 9: Bandwidth Limitation

> **What:** Bandwidth Limitation.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Limit network bandwidth
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: NetworkChaos
metadata:
  name: bandwidth-limit
  namespace: chaos-demo
spec:
  action: bandwidth
  mode: all
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  bandwidth:
    rate: "1mbps"        # Limit to 1 Mbps
    limit: 20000         # Queue limit bytes
    buffer: 10000        # Buffer size bytes
  duration: "2m"
EOF
```

## Exercise 4: Stress and I/O Chaos (20 minutes)

### Step 10: CPU Stress

> **What:** CPU Stress.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Stress CPU resources
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: StressChaos
metadata:
  name: cpu-stress
  namespace: chaos-demo
spec:
  mode: one
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  stressors:
    cpu:
      workers: 2         # 2 CPU-intensive workers
      load: 80           # 80% CPU load per worker
  duration: "2m"
EOF

# Monitor CPU usage
kubectl top pods -n chaos-demo -l app=web-app
```

### Step 11: Memory Stress

> **What:** Memory Stress.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Stress memory resources
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: StressChaos
metadata:
  name: memory-stress
  namespace: chaos-demo
spec:
  mode: all
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: backend-api
  stressors:
    memory:
      workers: 1
      size: "256MB"      # Allocate 256MB
  duration: "3m"
  containerNames:
  - api
EOF

# Monitor memory usage and OOM events
kubectl top pods -n chaos-demo -l app=backend-api
kubectl get events -n chaos-demo | grep OOM
```

### Step 12: I/O Chaos (Disk Failure)

> **What:** I/O Chaos (Disk Failure).
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Simulate disk I/O errors
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: IOChaos
metadata:
  name: io-fault
  namespace: chaos-demo
spec:
  action: fault
  mode: one
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: web-app
  volumePath: /var/lib/nginx
  path: "/var/lib/nginx/**/*"
  errno: 5               # I/O error
  percent: 50            # 50% of I/O operations fail
  duration: "1m"
EOF
```

## Exercise 5: Time Chaos and Advanced Scenarios (25 minutes)

### Step 13: Clock Skew Experiment

> **What:** Clock Skew Experiment.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Simulate clock skew for testing time-sensitive logic
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: TimeChaos
metadata:
  name: clock-skew
  namespace: chaos-demo
spec:
  mode: all
  selector:
    namespaces:
    - chaos-demo
    labelSelectors:
      app: backend-api
  timeOffset: "-1h"      # Move clock back 1 hour
  duration: "5m"
  containerNames:
  - api
EOF

# Verify time difference
kubectl exec -n chaos-demo deployment/backend-api -- date
```

### Step 14: Combine Multiple Chaos Types (Chaos Workflow)

> **What:** Combine Multiple Chaos Types (Chaos Workflow).
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Install Argo Workflows for chaos orchestration
kubectl create namespace argo
kubectl apply -n argo -f https://github.com/argoproj/argo-workflows/releases/download/v3.5.0/install.yaml

# Create comprehensive chaos workflow
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Workflow
metadata:
  name: comprehensive-chaos-test
  namespace: chaos-demo
spec:
  entrypoint: chaos-workflow
  templates:
  - name: chaos-workflow
    steps:
    # Phase 1: Pod Chaos
    - - name: pod-kill-phase
        template: pod-chaos
    
    # Phase 2: Network Chaos
    - - name: network-delay-phase
        template: network-delay
      - name: network-loss-phase
        template: network-loss
    
    # Phase 3: Stress Chaos
    - - name: cpu-stress-phase
        template: cpu-stress
    
    # Phase 4: Validation
    - - name: validate
        template: health-check
  
  # Template definitions
  - name: pod-chaos
    resource:
      action: create
      manifest: |
        apiVersion: chaos-mesh.org/v1alpha1
        kind: PodChaos
        metadata:
          name: workflow-pod-kill
          namespace: chaos-demo
        spec:
          action: pod-kill
          mode: one
          selector:
            namespaces:
            - chaos-demo
            labelSelectors:
              app: web-app
          duration: "30s"
  
  - name: network-delay
    resource:
      action: create
      manifest: |
        apiVersion: chaos-mesh.org/v1alpha1
        kind: NetworkChaos
        metadata:
          name: workflow-network-delay
          namespace: chaos-demo
        spec:
          action: delay
          mode: all
          selector:
            namespaces:
            - chaos-demo
            labelSelectors:
              app: web-app
          delay:
            latency: "1s"
          duration: "1m"
  
  - name: network-loss
    resource:
      action: create
      manifest: |
        apiVersion: chaos-mesh.org/v1alpha1
        kind: NetworkChaos
        metadata:
          name: workflow-network-loss
          namespace: chaos-demo
        spec:
          action: loss
          mode: all
          selector:
            namespaces:
            - chaos-demo
          loss:
            loss: "10"
          duration: "1m"
  
  - name: cpu-stress
    resource:
      action: create
      manifest: |
        apiVersion: chaos-mesh.org/v1alpha1
        kind: StressChaos
        metadata:
          name: workflow-cpu-stress
          namespace: chaos-demo
        spec:
          mode: one
          selector:
            namespaces:
            - chaos-demo
          stressors:
            cpu:
              workers: 1
          duration: "30s"
  
  - name: health-check
    script:
      image: curlimages/curl:latest
      command: [sh]
      source: |
        #!/bin/sh
        echo "Validating service health..."
        curl -f http://web-app.chaos-demo.svc.cluster.local/ || exit 1
        echo "Service healthy after chaos!"
EOF

# Monitor workflow execution
kubectl get workflows -n chaos-demo -w
```

### Step 15: Scheduled Chaos for Continuous Testing

> **What:** Scheduled Chaos for Continuous Testing.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
# Create scheduled chaos experiment
cat <<EOF | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: Schedule
metadata:
  name: daily-chaos-drill
  namespace: chaos-demo
spec:
  schedule: "0 2 * * *"  # Run daily at 2 AM
  historyLimit: 5
  concurrencyPolicy: Forbid
  type: PodChaos
  podChaos:
    action: pod-kill
    mode: one
    selector:
      namespaces:
      - chaos-demo
      labelSelectors:
        app: web-app
    duration: "1m"
---
# Weekly network chaos
apiVersion: chaos-mesh.org/v1alpha1
kind: Schedule
metadata:
  name: weekly-network-chaos
  namespace: chaos-demo
spec:
  schedule: "0 3 * * 0"  # Sundays at 3 AM
  historyLimit: 3
  type: NetworkChaos
  networkChaos:
    action: delay
    mode: all
    selector:
      namespaces:
      - chaos-demo
    delay:
      latency: "500ms"
    duration: "5m"
EOF

# List scheduled chaos experiments
kubectl get schedules -n chaos-demo
```

## Exercise 6: Observability and Reporting (20 minutes)

### Step 16: Create Chaos Dashboard

> **What:** Create Chaos Dashboard.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: chaos-dashboard
  namespace: monitoring
data:
  chaos-experiments.json: |
    {
      "title": "Chaos Engineering Dashboard",
      "panels": [
        {
          "title": "Active Chaos Experiments",
          "targets": [{
            "expr": "count(chaos_mesh_experiments{status=\"running\"})"
          }]
        },
        {
          "title": "Pod Availability During Chaos",
          "targets": [{
            "expr": "kube_deployment_status_replicas_available{namespace=\"chaos-demo\"}"
          }]
        },
        {
          "title": "Service Latency (p95)",
          "targets": [{
            "expr": "histogram_quantile(0.95, http_request_duration_seconds_bucket{namespace=\"chaos-demo\"})"
          }]
        },
        {
          "title": "Error Rate",
          "targets": [{
            "expr": "rate(http_requests_total{namespace=\"chaos-demo\",status=~\"5..\"}[5m])"
          }]
        },
        {
          "title": "Chaos Events Timeline",
          "targets": [{
            "expr": "chaos_mesh_experiments{}"
          }]
        }
      ],
      "annotations": {
        "list": [{
          "datasource": "Prometheus",
          "enable": true,
          "expr": "chaos_mesh_experiments{status=\"running\"}",
          "iconColor": "red",
          "name": "Chaos Events",
          "tagKeys": "experiment_type",
          "textFormat": "{{experiment_type}}: {{action}}",
          "titleFormat": "Chaos Experiment"
        }]
      }
    }
EOF
```

### Step 17: Configure Alerts

> **What:** Configure Alerts.
> **Why:** This injects controlled failures before you trust recovery behavior.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: chaos-alerts
  namespace: chaos-demo
spec:
  groups:
  - name: chaos
    interval: 30s
    rules:
    - alert: ChaosExperimentRunning
      expr: chaos_mesh_experiments{status="running"} > 0
      labels:
        severity: info
      annotations:
        summary: "Chaos experiment in progress"
        description: "{{ \$labels.experiment_type }} chaos active"
    
    - alert: HighErrorRateDuringChaos
      expr: |
        rate(http_requests_total{namespace="chaos-demo",status=~"5.."}[5m]) > 0.1
        and on() chaos_mesh_experiments{status="running"} > 0
      for: 2m
      labels:
        severity: warning
      annotations:
        summary: "High error rate during chaos"
        description: "Error rate {{ \$value }}% during chaos experiment"
    
    - alert: ServiceUnavailableDuringChaos
      expr: |
        kube_deployment_status_replicas_available{namespace="chaos-demo"} == 0
        and on() chaos_mesh_experiments{status="running"} > 0
      for: 1m
      labels:
        severity: critical
      annotations:
        summary: "Service completely unavailable"
        description: "All replicas down during chaos"
EOF
```

## Validation

```bash
# Run chaos experiment and measure impact
cat <<'EOF' > chaos-validation.sh
#!/bin/bash
set -euo pipefail

NAMESPACE="chaos-demo"
SERVICE="web-app"

echo "=== Chaos Engineering Validation ==="

# Baseline metrics
echo "Collecting baseline metrics..."
BASELINE_PODS=$(kubectl get pods -n $NAMESPACE -l app=$SERVICE --no-headers | wc -l)
echo "Baseline pods: $BASELINE_PODS"

# Apply chaos
echo "Applying pod kill chaos..."
cat <<YAML | kubectl apply -f -
apiVersion: chaos-mesh.org/v1alpha1
kind: PodChaos
metadata:
  name: validation-test
  namespace: $NAMESPACE
spec:
  action: pod-kill
  mode: fixed-percent
  value: "33"
  selector:
    namespaces:
    - $NAMESPACE
    labelSelectors:
      app: $SERVICE
  duration: "2m"
YAML

# Monitor recovery
echo "Monitoring recovery..."
sleep 10

for i in {1..12}; do
  CURRENT_PODS=$(kubectl get pods -n $NAMESPACE -l app=$SERVICE --no-headers | grep Running | wc -l)
  echo "[$i] Available pods: $CURRENT_PODS/$BASELINE_PODS"
  sleep 10
done

# Cleanup
kubectl delete podchaos validation-test -n $NAMESPACE

echo "✓ Chaos validation complete"
EOF

chmod +x chaos-validation.sh
./chaos-validation.sh
```

## Key Learnings

1. **Chaos types** - Pod, network, stress, I/O, time chaos
2. **Controlled experiments** - Duration, mode, selector
3. **Observability** - Metrics and alerts during chaos
4. **Automation** - Workflows and scheduled chaos
5. **Gradual rollout** - Start small, increase complexity
6. **Blast radius** - Limit impact with proper selectors
7. **Game days** - Regular chaos drills build confidence

## Troubleshooting

**Chaos experiment not applying:**
```bash
# Check Chaos Mesh daemon is running
kubectl get pods -n chaos-mesh

# View experiment status
kubectl describe <chaos-type> <name> -n chaos-demo

# Check RBAC permissions
kubectl auth can-i create podchaos --as=system:serviceaccount:chaos-demo:default -n chaos-demo
```

**Unable to access dashboard:**
```bash
# Check dashboard service
kubectl get svc -n chaos-mesh chaos-dashboard

# Port-forward if LoadBalancer not available
kubectl port-forward -n chaos-mesh svc/chaos-dashboard 2333:2333
```

**Experiment stuck:**
```bash
# Pause experiment
kubectl annotate <chaos-type> <name> -n chaos-demo \
  experiment.chaos-mesh.org/pause=true

# Delete experiment
kubectl delete <chaos-type> <name> -n chaos-demo
```

## Cleanup

```bash
# Delete all chaos experiments
kubectl delete podchaos --all -n chaos-demo
kubectl delete networkchaos --all -n chaos-demo
kubectl delete stresschaos --all -n chaos-demo
kubectl delete schedules --all -n chaos-demo

# Uninstall Chaos Mesh
helm uninstall chaos-mesh -n chaos-mesh
kubectl delete namespace chaos-mesh

# Delete demo namespace
kubectl delete namespace chaos-demo
```

## References

- [Chaos Mesh Documentation](https://chaos-mesh.org/docs/)
- [Principles of Chaos Engineering](https://principlesofchaos.org/)
- [Chaos Engineering at Netflix](https://netflixtechblog.com/tagged/chaos-engineering)
- [The Chaos Engineering Collection](https://medium.com/chaos-engineering)
