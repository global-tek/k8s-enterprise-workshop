# Lab 04: Kubernetes Cost Optimization and FinOps

## Lab Overview

Implement comprehensive cost optimization strategies for Kubernetes using FinOps principles. Learn to measure, monitor, and optimize cloud spending with tools like OpenCost, Kubecost, and kube-green.

## Lab Objectives

- Install and configure OpenCost for cost visibility
- Implement resource right-sizing recommendations
- Set up cost allocation and showback
- Automate cost optimization with policies
- Implement cluster autoscaling strategies
- Use spot/preemptible instances
- Schedule non-production workload shutdown

## Prerequisites

- Kubernetes cluster (v1.27+) on cloud provider (AWS/GCP/Azure)
- kubectl configured
- Helm 3.x
- Prometheus installed
- Cloud provider credentials

## Duration

90-120 minutes

## Lab Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│              Kubernetes Cost Optimization Platform                    │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Cost Visibility Layer                                          │  │
│  │  ┌──────────────┬──────────────┬──────────────┬──────────────┐ │  │
│  │  │  OpenCost    │  Kubecost    │  Cloud Costs │  Grafana     │ │  │
│  │  │  - Real-time │  - Alloc     │  - Billing   │  - Dashboard │ │  │
│  │  │  - Per pod   │  - Showback  │  - Tags      │  - Alerts    │ │  │
│  │  └──────────────┴──────────────┴──────────────┴──────────────┘ │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                             ▲                                         │
│                             │ Metrics                                 │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Metrics Collection      │                                       │ │
│  │  ┌──────────────────────┴────────────────────────────────┐     │ │
│  │  │ Prometheus                                             │     │ │
│  │  │  - cAdvisor metrics (CPU, memory, network)            │     │ │
│  │  │  - Node exporter (node resources)                     │     │ │
│  │  │  - Kube-state-metrics (cluster state)                 │     │ │
│  │  │  - Cloud provider billing API                         │     │ │
│  │  └────────────────────────────────────────────────────────┘     │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Optimization Layer                                             │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Cluster Autoscaler                                        │  │  │
│  │  │  - Node scaling (scale down idle nodes)                  │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Vertical Pod Autoscaler (VPA)                            │  │  │
│  │  │  - Right-size requests/limits                            │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Karpenter / Cluster Proportional Autoscaler             │  │  │
│  │  │  - Spot instances, bin packing                           │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ kube-green                                                │  │  │
│  │  │  - Schedule shutdown (dev/test after hours)              │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                                                                       │
│  Cost Savings Strategies:                                             │
│  - Right-sizing: 20-40% reduction                                    │
│  - Spot instances: 50-90% reduction                                  │
│  - Autoscaling: 30-50% reduction                                     │
│  - Shutdown schedules: 60-80% reduction (non-prod)                   │
└──────────────────────────────────────────────────────────────────────┘
```

## Setup

### Step 1: Install OpenCost

> **What:** Install OpenCost.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# Add OpenCost Helm repository
helm repo add opencost https://opencost.github.io/opencost-helm-chart
helm repo update

# Install OpenCost
helm install opencost opencost/opencost \
  --namespace opencost \
  --create-namespace \
  --set opencost.exporter.defaultClusterId=production-cluster \
  --set opencost.prometheus.existingPrometheusUrl=http://prometheus-server.monitoring:80

# Verify installation
kubectl get pods -n opencost

# Port-forward to access UI
kubectl port-forward -n opencost service/opencost 9003:9003

# Access at http://localhost:9003
```

### Step 2: Configure Cloud Provider Integration

> **What:** Configure Cloud Provider Integration.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# For AWS
kubectl create secret generic cloud-credentials \
  -n opencost \
  --from-literal=aws_access_key_id=YOUR_ACCESS_KEY \
  --from-literal=aws_secret_access_key=YOUR_SECRET_KEY

# Update OpenCost values
cat <<EOF > opencost-values.yaml
opencost:
  exporter:
    cloudProviderApiKey: "YOUR_API_KEY"
    aws:
      access_key_id:
        existingSecret:
          name: cloud-credentials
          key: aws_access_key_id
      secret_access_key:
        existingSecret:
          name: cloud-credentials
          key: aws_secret_access_key
      region: us-east-1
  
  prometheus:
    existingPrometheusUrl: http://prometheus-server.monitoring:80
  
  ui:
    enabled: true
    ingress:
      enabled: true
      hosts:
        - opencost.example.com
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
EOF

helm upgrade opencost opencost/opencost \
  -n opencost \
  -f opencost-values.yaml
```

## Cost Visibility

### Step 3: Deploy Cost Dashboard

> **What:** Deploy Cost Dashboard.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# Create Grafana dashboard
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: opencost-dashboard
  namespace: monitoring
  labels:
    grafana_dashboard: "1"
data:
  opencost.json: |
    {
      "annotations": {
        "list": []
      },
      "editable": true,
      "fiscalYearStartMonth": 0,
      "graphTooltip": 0,
      "id": null,
      "links": [],
      "liveNow": false,
      "panels": [
        {
          "datasource": "Prometheus",
          "fieldConfig": {
            "defaults": {
              "unit": "currencyUSD"
            }
          },
          "gridPos": {
            "h": 8,
            "w": 12,
            "x": 0,
            "y": 0
          },
          "id": 1,
          "targets": [
            {
              "expr": "sum(node_cpu_hourly_cost * on(node) group_left() avg(rate(node_cpu_seconds_total[5m])) by (node))",
              "legendFormat": "CPU Cost"
            },
            {
              "expr": "sum(node_ram_hourly_cost * on(node) group_left() avg(node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) by (node) / 1024 / 1024 / 1024)",
              "legendFormat": "Memory Cost"
            }
          ],
          "title": "Hourly Compute Cost",
          "type": "timeseries"
        },
        {
          "datasource": "Prometheus",
          "fieldConfig": {
            "defaults": {
              "unit": "currencyUSD"
            }
          },
          "gridPos": {
            "h": 8,
            "w": 12,
            "x": 12,
            "y": 0
          },
          "id": 2,
          "targets": [
            {
              "expr": "sum(container_cpu_allocation{}) * avg(node_cpu_hourly_cost) * 730",
              "legendFormat": "{{namespace}}"
            }
          ],
          "title": "Estimated Monthly Cost by Namespace",
          "type": "piechart"
        },
        {
          "datasource": "Prometheus",
          "gridPos": {
            "h": 8,
            "w": 24,
            "x": 0,
            "y": 8
          },
          "id": 3,
          "targets": [
            {
              "expr": "topk(10, sum by(pod, namespace)(rate(container_cpu_usage_seconds_total[5m])) * on(node) group_left() avg(node_cpu_hourly_cost) by (node) * 730)",
              "legendFormat": "{{namespace}}/{{pod}}"
            }
          ],
          "title": "Top 10 Most Expensive Pods (Monthly)",
          "type": "table"
        }
      ],
      "refresh": "30s",
      "schemaVersion": 38,
      "style": "dark",
      "tags": ["cost", "finops"],
      "templating": {
        "list": []
      },
      "time": {
        "from": "now-6h",
        "to": "now"
      },
      "timezone": "browser",
      "title": "Kubernetes Cost Dashboard",
      "uid": "k8s-cost",
      "version": 0
    }
EOF
```

### Step 4: Cost Allocation and Showback

> **What:** Cost Allocation and Showback.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# Query cost by team
curl -G http://localhost:9003/allocation/compute \
  -d window=7d \
  -d aggregate=label:team

# Cost by namespace
curl -G http://localhost:9003/allocation/compute \
  -d window=30d \
  -d aggregate=namespace

# Generate showback report
cat <<'EOF' > generate-showback.sh
#!/bin/bash
set -euo pipefail

OPENCOST_URL="http://opencost.opencost:9003"
WINDOW="30d"

echo "Generating showback report for ${WINDOW}..."

# Fetch cost data
COST_DATA=$(curl -s -G "${OPENCOST_URL}/allocation/compute" \
  -d window=${WINDOW} \
  -d aggregate=namespace \
  -d accumulate=true)

# Parse and format
echo "Namespace,CPU Cost,Memory Cost,Total Cost" > showback-report.csv

echo "$COST_DATA" | jq -r '.data[] | 
  [.name, .cpuCost, .ramCost, (.cpuCost + .ramCost)] | 
  @csv' >> showback-report.csv

echo "Report generated: showback-report.csv"

# Send to Slack
TOTAL_COST=$(echo "$COST_DATA" | jq '[.data[].cpuCost + .data[].ramCost] | add')

curl -X POST https://hooks.slack.com/services/YOUR/WEBHOOK/URL \
  -H 'Content-Type: application/json' \
  -d "{
    \"text\": \"Monthly Cloud Cost Report\",
    \"attachments\": [{
      \"color\": \"#36a64f\",
      \"fields\": [
        {\"title\": \"Total Cost\", \"value\": \"\$${TOTAL_COST}\", \"short\": true},
        {\"title\": \"Period\", \"value\": \"${WINDOW}\", \"short\": true}
      ]
    }]
  }"
EOF

chmod +x generate-showback.sh

# Schedule monthly report
kubectl apply -f - <<EOF
apiVersion: batch/v1
kind: CronJob
metadata:
  name: showback-report
  namespace: opencost
spec:
  schedule: "0 9 1 * *"  # 9 AM on 1st of month
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: reporter
            image: curlimages/curl:latest
            command:
            - /bin/sh
            - /scripts/generate-showback.sh
            volumeMounts:
            - name: scripts
              mountPath: /scripts
          volumes:
          - name: scripts
            configMap:
              name: showback-scripts
              defaultMode: 0755
          restartPolicy: OnFailure
EOF
```

## Cost Optimization

### Step 5: Install Vertical Pod Autoscaler

> **What:** Install Vertical Pod Autoscaler.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# Clone VPA repository
git clone https://github.com/kubernetes/autoscaler.git
cd autoscaler/vertical-pod-autoscaler

# Install VPA
./hack/vpa-up.sh

# Verify installation
kubectl get pods -n kube-system | grep vpa

# Create VPA for an application
kubectl apply -f - <<EOF
apiVersion: autoscaling.k8s.io/v1
kind: VerticalPodAutoscaler
metadata:
  name: my-app-vpa
  namespace: default
spec:
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  updatePolicy:
    updateMode: "Auto"  # Can be "Off", "Initial", "Recreate", or "Auto"
  resourcePolicy:
    containerPolicies:
    - containerName: '*'
      minAllowed:
        cpu: 100m
        memory: 128Mi
      maxAllowed:
        cpu: 2
        memory: 4Gi
      controlledResources: ["cpu", "memory"]
EOF

# View VPA recommendations
kubectl describe vpa my-app-vpa

# Expected output shows recommended resources
```

### Step 6: Implement Cluster Autoscaler

> **What:** Implement Cluster Autoscaler.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# For AWS (using cluster-autoscaler)
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cluster-autoscaler
  namespace: kube-system
  labels:
    app: cluster-autoscaler
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cluster-autoscaler
  template:
    metadata:
      labels:
        app: cluster-autoscaler
    spec:
      serviceAccountName: cluster-autoscaler
      containers:
      - image: registry.k8s.io/autoscaling/cluster-autoscaler:v1.28.0
        name: cluster-autoscaler
        command:
        - ./cluster-autoscaler
        - --v=4
        - --stderrthreshold=info
        - --cloud-provider=aws
        - --skip-nodes-with-local-storage=false
        - --expander=least-waste
        - --node-group-auto-discovery=asg:tag=k8s.io/cluster-autoscaler/enabled,k8s.io/cluster-autoscaler/my-cluster
        - --balance-similar-node-groups
        - --skip-nodes-with-system-pods=false
        - --scale-down-enabled=true
        - --scale-down-delay-after-add=10m
        - --scale-down-unneeded-time=10m
        - --scale-down-utilization-threshold=0.5
        resources:
          limits:
            cpu: 100m
            memory: 300Mi
          requests:
            cpu: 100m
            memory: 300Mi
        volumeMounts:
        - name: ssl-certs
          mountPath: /etc/ssl/certs/ca-certificates.crt
          readOnly: true
      volumes:
      - name: ssl-certs
        hostPath:
          path: /etc/ssl/certs/ca-bundle.crt
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: cluster-autoscaler
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: cluster-autoscaler
rules:
- apiGroups: [""]
  resources: ["events", "endpoints"]
  verbs: ["create", "patch"]
- apiGroups: [""]
  resources: ["pods/eviction"]
  verbs: ["create"]
- apiGroups: [""]
  resources: ["pods/status"]
  verbs: ["update"]
- apiGroups: [""]
  resources: ["endpoints"]
  resourceNames: ["cluster-autoscaler"]
  verbs: ["get", "update"]
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["watch", "list", "get", "update"]
- apiGroups: [""]
  resources: ["namespaces", "pods", "services", "replicationcontrollers", "persistentvolumeclaims", "persistentvolumes"]
  verbs: ["watch", "list", "get"]
- apiGroups: ["extensions"]
  resources: ["replicasets", "daemonsets"]
  verbs: ["watch", "list", "get"]
- apiGroups: ["policy"]
  resources: ["poddisruptionbudgets"]
  verbs: ["watch", "list"]
- apiGroups: ["apps"]
  resources: ["statefulsets", "replicasets", "daemonsets"]
  verbs: ["watch", "list", "get"]
- apiGroups: ["storage.k8s.io"]
  resources: ["storageclasses", "csinodes", "csidrivers", "csistoragecapacities"]
  verbs: ["watch", "list", "get"]
- apiGroups: ["batch"]
  resources: ["jobs", "cronjobs"]
  verbs: ["watch", "list", "get"]
- apiGroups: ["coordination.k8s.io"]
  resources: ["leases"]
  verbs: ["create"]
- apiGroups: ["coordination.k8s.io"]
  resourceNames: ["cluster-autoscaler"]
  resources: ["leases"]
  verbs: ["get", "update"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: cluster-autoscaler
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: cluster-autoscaler
subjects:
- kind: ServiceAccount
  name: cluster-autoscaler
  namespace: kube-system
EOF
```

### Step 7: Schedule Non-Production Shutdown with kube-green

> **What:** Schedule Non-Production Shutdown with kube-green.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# Install kube-green
kubectl apply -f https://github.com/kube-green/kube-green/releases/latest/download/kube-green.yaml

# Create sleep schedule for development
kubectl apply -f - <<EOF
apiVersion: kube-green.com/v1alpha1
kind: SleepInfo
metadata:
  name: dev-sleep-schedule
  namespace: development
spec:
  weekdays: "1-5"  # Monday to Friday
  sleepAt: "20:00"  # 8 PM
  wakeUpAt: "08:00"  # 8 AM
  timeZone: "America/New_York"
  suspendDeployments: true
  suspendStatefulSets: false
  suspendCronJobs: true
  excludeRef:
    - apiVersion: apps/v1
      kind: Deployment
      name: always-on-service
---
apiVersion: kube-green.com/v1alpha1
kind: SleepInfo
metadata:
  name: weekend-shutdown
  namespace: development
spec:
  weekdays: "6-7"  # Saturday and Sunday
  sleepAt: "00:00"  # Midnight Saturday
  wakeUpAt: "00:00"  # Midnight Monday (handled by weekdays filter)
  timeZone: "America/New_York"
  suspendDeployments: true
  suspendStatefulSets: true
EOF

# Verify sleep schedule
kubectl get sleepinfo -n development

# Test immediately (for testing)
kubectl annotate sleepinfo dev-sleep-schedule \
  -n development \
  kube-green.com/force-sleep="true"
```

### Step 8: Spot Instance Integration

> **What:** Spot Instance Integration.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# Label nodes for spot instances
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: spot-tolerant-app
spec:
  tolerations:
  - key: "spot"
    operator: "Equal"
    value: "true"
    effect: "NoSchedule"
  affinity:
    nodeAffinity:
      preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 100
        preference:
          matchExpressions:
          - key: karpenter.sh/capacity-type
            operator: In
            values:
            - spot
  containers:
  - name: app
    image: nginx:latest
EOF

# Create PodDisruptionBudget for spot instances
kubectl apply -f - <<EOF
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: spot-pdb
  namespace: default
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: spot-tolerant-app
EOF
```

## Monitor and Alert

### Step 9: Cost Alerts

> **What:** Cost Alerts.
> **Why:** This creates cost visibility before you right-size workloads or automate shutdowns.


```bash
# Create Prometheus alerting rules
kubectl apply -f - <<EOF
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: cost-alerts
  namespace: monitoring
spec:
  groups:
  - name: cost
    interval: 30s
    rules:
    - alert: HighMonthlyCost
      expr: sum(node_cpu_hourly_cost * 730 + node_ram_hourly_cost * 730) > 10000
      for: 1h
      labels:
        severity: warning
      annotations:
        summary: "Projected monthly cost exceeds budget"
        description: "Projected monthly cost is \${{ \$value | humanize }}"
    
    - alert: RapidCostIncrease
      expr: rate(sum(node_cpu_hourly_cost + node_ram_hourly_cost)[1h]) > 1.5
      for: 15m
      labels:
        severity: critical
      annotations:
        summary: "Rapid cost increase detected"
        description: "Hourly cost increased by {{ \$value | humanizePercentage }} in the last hour"
    
    - alert: UnderutilizedNodes
      expr: (1 - avg(rate(node_cpu_seconds_total{mode="idle"}[5m]))) < 0.2
      for: 6h
      labels:
        severity: info
      annotations:
        summary: "Node {{ \$labels.instance }} is underutilized"
        description: "CPU utilization is only {{ \$value | humanizePercentage }}"
EOF
```

## Cleanup

```bash
# Remove kube-green
kubectl delete -f https://github.com/kube-green/kube-green/releases/latest/download/kube-green.yaml

# Remove OpenCost
helm uninstall opencost -n opencost
kubectl delete namespace opencost
```

## Key Learnings

1. **Cost visibility** - Real-time cost monitoring
2. **Right-sizing** - VPA for optimal resource requests
3. **Autoscaling** - Scale nodes and pods efficiently
4. **Spot instances** - 50-90% cost savings
5. **Scheduling** - Shutdown non-prod after hours
6. **Showback** - Cost allocation to teams
7. **Alerting** - Budget and anomaly detection
8. **FinOps culture** - Continuous optimization

## References

- [OpenCost](https://www.opencost.io/)
- [Kubecost](https://www.kubecost.com/)
- [FinOps Foundation](https://www.finops.org/)
- [VPA](https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler)
- [Cluster Autoscaler](https://github.com/kubernetes/autoscaler/tree/master/cluster-autoscaler)
- [kube-green](https://kube-green.dev/)
