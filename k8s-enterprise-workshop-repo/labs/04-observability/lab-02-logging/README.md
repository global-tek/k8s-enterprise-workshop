# Lab 02: Logging Stack - Centralized Log Management

## Objective
Deploy a centralized logging solution to collect, store, and analyze logs from all Kubernetes workloads using OpenSearch (Fluentd/OpenSearch/OpenSearch Dashboards) or Loki stack.

## Duration
120 minutes

## Prerequisites
- Kubernetes cluster (1.21+)
- kubectl installed
- Helm installed
- 12GB+ RAM available in cluster
- Understanding of log aggregation patterns

## Learning Outcomes
- Deploy OpenSearch cluster for log storage
- Configure Fluentd/Fluent Bit for log collection
- Create log visualizations and dashboards
- Implement log retention policies
- Query logs efficiently
- Set up log-based alerts
- Compare EFK vs Loki architectures

## Architecture

### OpenSearch Stack (EFK)
```
┌──────────────────────────────────────────────────────────────┐
│                    Kubernetes Cluster                         │
│                                                               │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐         │
│  │   Pod A     │  │   Pod B     │  │   Pod C     │         │
│  │  stdout/err │  │  stdout/err │  │  stdout/err │         │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘         │
│         │                │                │                  │
│         └────────────────┼────────────────┘                  │
│                          │                                   │
│                /var/log/containers/*.log                     │
│                          │                                   │
│  ┌───────────────────────▼──────────────────────┐           │
│  │     Fluent Bit DaemonSet                      │           │
│  │  - Lightweight log collector                  │           │
│  │  - Filter and enrich logs                     │           │
│  │  - Parse JSON, multiline                      │           │
│  └───────────────────┬───────────────────────────┘           │
│                      │                                        │
│                      │ HTTP/JSON                             │
│                      │                                        │
│  ┌───────────────────▼───────────────────────────┐           │
│  │       OpenSearch Cluster                       │           │
│  │  - Index and store logs                        │           │
│  │  - Full-text search                            │           │
│  │  - Data nodes (3 replicas)                     │           │
│  │  - Index lifecycle management                  │           │
│  └───────────────────┬───────────────────────────┘           │
│                      │                                        │
│                      │ Query API                             │
│                      │                                        │
│  ┌───────────────────▼───────────────────────────┐           │
│  │       OpenSearch Dashboards                    │           │
│  │  - Visualize logs                              │           │
│  │  - Create dashboards                           │           │
│  │  - Configure alerts                            │           │
│  └────────────────────────────────────────────────┘           │
└──────────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Part A: OpenSearch Stack (Recommended)

### Step 1: Install OpenSearch

> **What:** Install OpenSearch.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Add OpenSearch Helm repository
helm repo add opensearch https://opensearch-project.github.io/helm-charts/
helm repo update

# Create namespace
kubectl create namespace logging

# Install OpenSearch cluster
helm install opensearch opensearch/opensearch \
  --namespace logging \
  --set replicas=3 \
  --set minimumMasterNodes=2 \
  --set persistence.enabled=true \
  --set persistence.size=30Gi \
  --set resources.requests.memory=2Gi \
  --set resources.requests.cpu=1000m \
  --set opensearchJavaOpts="-Xms1g -Xmx1g" \
  --set config.opensearch\.yml.cluster\.max_shards_per_node=1000

# Wait for OpenSearch cluster (this may take 5-10 minutes)
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/name=opensearch \
  -n logging \
  --timeout=600s
```

### Step 2: Install OpenSearch Dashboards

> **What:** Install OpenSearch Dashboards.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Install Dashboards (UI)
helm install opensearch-dashboards opensearch/opensearch-dashboards \
  --namespace logging \
  --set opensearchHosts=https://opensearch-cluster-master:9200 \
  --set resources.requests.memory=512Mi

# Wait for Dashboards
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/name=opensearch-dashboards \
  -n logging \
  --timeout=300s
```

### Step 3: Access OpenSearch Dashboards

> **What:** Access OpenSearch Dashboards.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Port-forward to Dashboards
kubectl port-forward -n logging svc/opensearch-dashboards 5601:5601 &

# Default credentials
echo "OpenSearch Dashboards: http://localhost:5601"
echo "Username: admin"
echo "Password: admin"
```

### Step 4: Install Fluent Bit

> **What:** Install Fluent Bit.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Add Fluent Helm repository
helm repo add fluent https://fluent.github.io/helm-charts
helm repo update

# Install Fluent Bit with OpenSearch output
helm install fluent-bit fluent/fluent-bit \
  --namespace logging \
  --set config.outputs='[OUTPUT]
    Name opensearch
    Match kube.*
    Host opensearch-cluster-master
    Port 9200
    HTTP_User admin
    HTTP_Passwd admin
    Logstash_Format On
    Logstash_Prefix kubernetes
    Time_Key @timestamp
    Suppress_Type_Name On
    tls On
    tls.verify Off' \
  --set config.filters='[FILTER]
    Name kubernetes
    Match kube.*
    Kube_URL https://kubernetes.default.svc:443
    Kube_CA_File /var/run/secrets/kubernetes.io/serviceaccount/ca.crt
    Kube_Token_File /var/run/secrets/kubernetes.io/serviceaccount/token
    Kube_Tag_Prefix kube.var.log.containers.
    Merge_Log On
    Keep_Log Off
    K8S-Logging.Parser On
    K8S-Logging.Exclude On
    Labels On
    Annotations Off' \
  --set config.inputs='[INPUT]
    Name tail
    Path /var/log/containers/*.log
    multiline.parser docker, cri
    Tag kube.*
    Mem_Buf_Limit 5MB
    Skip_Long_Lines On'

# Verify Fluent Bit DaemonSet
kubectl get ds fluent-bit -n logging
kubectl get pods -n logging -l app.kubernetes.io/name=fluent-bit
```

### Step 5: Deploy Sample Application with Logging

> **What:** Deploy Sample Application with Logging.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Create demo namespace
kubectl create namespace app-demo

# Deploy multi-tier application
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: app-demo
  labels:
    app: backend
    tier: backend
spec:
  replicas: 2
  selector:
    matchLabels:
      app: backend
  template:
    metadata:
      labels:
        app: backend
        tier: backend
    spec:
      containers:
      - name: backend
        image: busybox
        command: ["/bin/sh"]
        args:
        - -c
        - |
          while true; do
            echo "{\"level\":\"info\",\"msg\":\"Processing request\",\"requestId\":\"$RANDOM\"}"
            sleep 2
            if [ \$((RANDOM % 10)) -eq 0 ]; then
              echo "{\"level\":\"error\",\"msg\":\"Database connection failed\",\"error\":\"timeout\"}" >&2
            fi
          done
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: app-demo
  labels:
    app: frontend
    tier: frontend
spec:
  replicas: 2
  selector:
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
        tier: frontend
    spec:
      containers:
      - name: frontend
        image: nginx:alpine
        ports:
        - containerPort: 80
EOF

kubectl wait --for=condition=ready pod -l app=backend -n app-demo --timeout=120s
kubectl wait --for=condition=ready pod -l app=frontend -n app-demo --timeout=120s
```

### Step 6: Configure Index Pattern in OpenSearch Dashboards

> **What:** Configure Index Pattern in OpenSearch Dashboards.
> **Why:** This centralizes application logs before you inspect and search them at scale.


1. Open http://localhost:5601
2. Login with admin/admin
3. Go to **Management** > **Stack Management** > **Index Patterns**
4. Click **Create index pattern**
5. Enter: `kubernetes-*`
6. Click **Next step**
7. Select **@timestamp** as time field
8. Click **Create index pattern**

### Step 7: Explore Logs in Discover

> **What:** Explore Logs in Discover.
> **Why:** This centralizes application logs before you inspect and search them at scale.


1. Go to **Discover** (left sidebar)
2. Select `kubernetes-*` index pattern
3. Adjust time range (top right) to "Last 15 minutes"
4. View logs streaming in real-time

**Filter examples:**
```
kubernetes.namespace_name: "app-demo"
kubernetes.labels.app: "backend"
level: "error"
kubernetes.pod_name: backend-*
```

### Step 8: Create Visualizations

> **What:** Create Visualizations.
> **Why:** This centralizes application logs before you inspect and search them at scale.


Create visualization for error rate:

1. Go to **Visualize** > **Create visualization**
2. Select **Line** chart
3. Choose `kubernetes-*` index
4. **Metrics**: Count
5. **Buckets**: Date Histogram on @timestamp
6. **Add sub-bucket**: Split series by `level.keyword`
7. Click **Update**
8. Save as "Log Levels Over Time"

### Step 9: Build Dashboard

> **What:** Build Dashboard.
> **Why:** This centralizes application logs before you inspect and search them at scale.


1. Go to **Dashboard** > **Create dashboard**
2. Click **Add** > Select visualizations:
   - Log Levels Over Time
   - Top Namespaces (Create: Terms aggregation on `kubernetes.namespace_name.keyword`)
   - Error Logs (Create: Data table filtered by `level: error`)
3. Arrange panels
4. Save dashboard as "Kubernetes Logs Overview"

### Step 10: Set Up Index Lifecycle Management

> **What:** Set Up Index Lifecycle Management.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Create ILM policy via API
kubectl exec -n logging opensearch-cluster-master-0 -- curl -X PUT \
  "https://localhost:9200/_plugins/_ism/policies/logs_policy" \
  -u admin:admin \
  -k \
  -H 'Content-Type: application/json' \
  -d '{
    "policy": {
      "description": "Kubernetes logs lifecycle policy",
      "default_state": "hot",
      "states": [
        {
          "name": "hot",
          "actions": [],
          "transitions": [
            {
              "state_name": "warm",
              "conditions": {
                "min_index_age": "7d"
              }
            }
          ]
        },
        {
          "name": "warm",
          "actions": [
            {
              "replica_count": {
                "number_of_replicas": 1
              }
            }
          ],
          "transitions": [
            {
              "state_name": "delete",
              "conditions": {
                "min_index_age": "30d"
              }
            }
          ]
        },
        {
          "name": "delete",
          "actions": [
            {
              "delete": {}
            }
          ]
        }
      ]
    }
  }'

# Apply policy to kubernetes-* indices
kubectl exec -n logging opensearch-cluster-master-0 -- curl -X PUT \
  "https://localhost:9200/kubernetes-*/_settings" \
  -u admin:admin \
  -k \
  -H 'Content-Type: application/json' \
  -d '{
    "index": {
      "plugins.index_state_management.policy_id": "logs_policy"
    }
  }'
```

### Step 11: Create Log-Based Alert

> **What:** Create Log-Based Alert.
> **Why:** This centralizes application logs before you inspect and search them at scale.


1. In OpenSearch Dashboards, go to **Alerting** > **Monitors**
2. Click **Create monitor**
3. Configure:
   - **Monitor name**: High Error Rate
   - **Method**: Per query monitor
   - **Index**: `kubernetes-*`
   - **Query**: 
     ```json
     {
       "query": {
         "bool": {
           "must": [
             {"match": {"level": "error"}},
             {"range": {"@timestamp": {"gte": "now-5m"}}}
           ]
         }
       }
     }
     ```
   - **Trigger**: Count > 10
4. Add **Action**: Send notification (configure webhook, Slack, email)
5. Save monitor

### Step 12: Query Logs Programmatically

> **What:** Query Logs Programmatically.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Query via OpenSearch API
kubectl exec -n logging opensearch-cluster-master-0 -- curl -X GET \
  "https://localhost:9200/kubernetes-*/_search?pretty" \
  -u admin:admin \
  -k \
  -H 'Content-Type: application/json' \
  -d '{
    "query": {
      "bool": {
        "must": [
          {"match": {"kubernetes.namespace_name": "app-demo"}},
          {"match": {"level": "error"}}
        ],
        "filter": {
          "range": {
            "@timestamp": {
              "gte": "now-1h"
            }
          }
        }
      }
    },
    "size": 100,
    "sort": [{"@timestamp": "desc"}]
  }'
```

---

### Part B: Loki Stack (Alternative Lightweight Option)

### Step 13: Install Loki Stack

> **What:** Install Loki Stack.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Add Grafana Helm repository
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

# Install Loki stack (Loki + Promtail + Grafana)
helm install loki grafana/loki-stack \
  --namespace logging \
  --create-namespace \
  --set grafana.enabled=true \
  --set grafana.adminPassword=admin123 \
  --set loki.persistence.enabled=true \
  --set loki.persistence.size=30Gi \
  --set promtail.enabled=true \
  --set loki.config.table_manager.retention_deletes_enabled=true \
  --set loki.config.table_manager.retention_period=720h

# Wait for deployment
kubectl wait --for=condition=ready pod \
  -l app=loki \
  -n logging \
  --timeout=180s
```

### Step 14: Access Loki via Grafana

> **What:** Access Loki via Grafana.
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Port-forward to Grafana
kubectl port-forward -n logging svc/loki-grafana 3000:80 &

echo "Grafana: http://localhost:3000"
echo "Username: admin"
echo "Password: admin123"
```

### Step 15: Query Logs with LogQL

> **What:** Query Logs with LogQL.
> **Why:** This centralizes application logs before you inspect and search them at scale.


In Grafana > Explore > Select Loki datasource:

```logql
# All logs from app-demo namespace
{namespace="app-demo"}

# Only error logs
{namespace="app-demo"} |= "error"

# Backend pod logs
{namespace="app-demo", app="backend"}

# Count errors per minute
sum by (pod) (count_over_time({namespace="app-demo"} |= "error" [1m]))

# Rate of logs
rate({namespace="app-demo"}[5m])

# Parse JSON and filter
{namespace="app-demo"} | json | level="error"
```

### Step 16: Create Loki Dashboard

> **What:** Create Loki Dashboard.
> **Why:** This centralizes application logs before you inspect and search them at scale.


1. In Grafana, create new dashboard
2. Add panel with **Loki** datasource
3. Query: `{namespace="app-demo"} |= "error"`
4. Visualization: Logs panel
5. Add more panels:
   - Log volume: `sum(count_over_time({namespace="app-demo"}[1m]))`
   - Error rate: `sum(count_over_time({namespace="app-demo"} |= "error" [1m]))`

### Step 17: Configure Log Retention (Loki)

> **What:** Configure Log Retention (Loki).
> **Why:** This centralizes application logs before you inspect and search them at scale.


```bash
# Update Loki config for retention
kubectl edit configmap loki -n logging

# Add to limits_config:
#   retention_period: 720h  # 30 days
#   retention_stream:
#   - selector: '{namespace="app-demo"}'
#      priority: 1
#      period: 168h  # 7 days for demo namespace

# Restart Loki
kubectl rollout restart statefulset loki -n logging
```

## Verification Checklist

### OpenSearch Stack
- [ ] OpenSearch cluster running (3 nodes)
- [ ] OpenSearch Dashboards accessible
- [ ] Fluent Bit DaemonSet on all nodes
- [ ] Index pattern created
- [ ] Logs visible in Discover
- [ ] Visualizations created
- [ ] Dashboard built
- [ ] ILM policy applied
- [ ] Alerts configured

### Loki Stack
- [ ] Loki pod running
- [ ] Promtail DaemonSet on all nodes
- [ ] Grafana accessible
- [ ] Loki datasource configured
- [ ] LogQL queries returning results
- [ ] Loki dashboard created

## Troubleshooting

**OpenSearch pods CrashLoopBackOff:**
- Check memory limits: OpenSearch needs minimum 2GB
- View logs: `kubectl logs -n logging opensearch-cluster-master-0`
- Verify vm.max_map_count: `kubectl exec -n logging opensearch-cluster-master-0 -- sysctl vm.max_map_count` (should be >= 262144)
- If needed: `minikube ssh "sudo sysctl -w vm.max_map_count=262144"` (for Minikube)

**No logs in OpenSearch:**
- Check Fluent Bit status: `kubectl logs -n logging -l app.kubernetes.io/name=fluent-bit`
- Verify output configuration
- Test connectivity: `kubectl exec -n logging fluent-bit-xxx -- curl -k -u admin:admin https://opensearch-cluster-master:9200`
- Check index creation: `kubectl exec -n logging opensearch-cluster-master-0 -- curl -k -u admin:admin https://localhost:9200/_cat/indices`

**Dashboards not accessible:**
- Port-forward running? `ps aux | grep port-forward`
- Check pod status: `kubectl get pods -n logging`
- View logs: `kubectl logs -n logging -l app.kubernetes.io/name=opensearch-dashboards`

**Loki query timeout:**
- Reduce query time range
- Check Loki resource limits
- View Loki logs: `kubectl logs -n logging -l app=loki`

## Cleanup

```bash
# Stop port-forwards
pkill -f "kubectl port-forward"

# Delete sample application
kubectl delete namespace app-demo

# Uninstall logging stack (optional)
# OpenSearch:
helm uninstall opensearch -n logging
helm uninstall opensearch-dashboards -n logging
helm uninstall fluent-bit -n logging

# OR Loki:
helm uninstall loki -n logging

# Delete namespace
kubectl delete namespace logging
```

## Key Takeaways

1. **Centralized logging** essential for observability
2. **Fluent Bit** lightweight, efficient log collector
3. **OpenSearch** powerful full-text search and analytics
4. **Loki** simpler, cost-effective alternative
5. **Index lifecycle** manages storage costs
6. **Structured logging** (JSON) enables better querying
7. **Log-based alerts** detect issues proactively
8. **Kubernetes metadata** enriches logs with context
9. **Retention policies** balance compliance and costs
10. **LogQL vs Lucene** different query paradigms

## Comparison: OpenSearch vs Loki

| Aspect | OpenSearch (EFK) | Loki |
|--------|------------------|------|
| **Indexing** | Full-text index | Index labels only |
| **Storage** | Higher (indexes everything) | Lower (stores compressed logs) |
| **Query Speed** | Faster for complex queries | Slower for full-text search |
| **Cost** | Higher resource usage | More economical |
| **Features** | Rich analytics, ML | Simpler, focused on logs |
| **Best For** | Complex analysis, compliance | Cost-conscious, Grafana users |

## Next Steps

- **[Lab 03: Distributed Tracing](../lab-03-tracing/)** - Jaeger for request tracing
- Configure log forwarding to external SIEM
- Implement log sampling for high-volume apps
- Set up multi-cluster log aggregation
- Create runbooks for common log patterns

## Additional Resources

- [OpenSearch Documentation](https://opensearch.org/docs/)
- [Fluent Bit Documentation](https://docs.fluentbit.io/)
- [Loki Documentation](https://grafana.com/docs/loki/)
- [LogQL Cheat Sheet](https://megamorf.gitlab.io/cheat-sheets/loki/)
- [OpenSearch Query DSL](https://opensearch.org/docs/latest/query-dsl/)
