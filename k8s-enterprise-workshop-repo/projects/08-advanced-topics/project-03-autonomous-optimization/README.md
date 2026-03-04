# Project 03: Autonomous Kubernetes Optimization Engine

## Project Overview

Build an autonomous optimization engine that continuously analyzes and optimizes Kubernetes clusters for cost efficiency, performance, security posture, and compliance. The system uses machine learning for workload prediction, automated policy enforcement for security, FinOps practices for cost optimization, and compliance scanning with auto-remediation.

## Project Objectives

- Implement ML-based resource right-sizing
- Build automated cost optimization workflows
- Create security vulnerability scanning and remediation
- Deploy compliance monitoring with auto-remediation
- Implement intelligent workload placement
- Build predictive scaling and capacity planning
- Create comprehensive audit and reporting
- Integrate chaos engineering for resilience testing

## Technologies Used

- **VPA (Vertical Pod Autoscaler)**: Resource recommendations
- **KEDA**: Event-driven autoscaling
- **Karpenter**: Node autoscaling and optimization
- **Falco**: Runtime security monitoring
- **Kyverno**: Policy enforcement and remediation
- **OpenCost**: Cost analytics
- **kube-green**: Automated shutdown/startup
- **Prometheus/Thanos**: Metrics collection
- **JupyterHub**: ML model development
- **ArgoCD**: GitOps deployment

## Architecture

```
┌────────────────────────────────────────────────────────────────────────┐
│           Autonomous Kubernetes Optimization Engine                    │
│                                                                         │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │  Optimization Control Plane                                       │  │
│  │  ┌────────────────────────────────────────────────────────────┐  │  │
│  │  │ Decision Engine (Python/Go)                                 │  │  │
│  │  │  ┌──────────┬──────────┬──────────┬──────────┬──────────┐  │  │  │
│  │  │  │ Cost     │ Perf     │ Security │ Compliance│ Capacity │  │  │  │
│  │  │  │ Optimizer│ Analyzer │ Scanner  │ Monitor   │ Planner  │  │  │  │
│  │  │  └─────┬────┴────┬─────┴────┬─────┴────┬─────┴────┬─────┘  │  │  │
│  │  │        │         │          │          │          │         │  │  │
│  │  │        └─────────┴──────────┴──────────┴──────────┘         │  │  │
│  │  │                           │                                  │  │  │
│  │  │                    Recommendation                            │  │  │
│  │  │                        Renderer                              │  │  │
│  │  │                           │                                  │  │  │
│  │  │             ┌─────────────┴─────────────┐                   │  │  │
│  │  │             ▼                           ▼                   │  │  │
│  │  │      [Auto-Remediation]        [Manual Review Queue]        │  │  │
│  │  │                                                              │  │  │
│  │  └──────────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────────┘  │
│                            ▲                  │                          │
│                            │                  │                          │
│  ┌─────────────────────────┴──┐    ┌──────────▼──────────────────────┐  │
│  │  Data Collection Layer      │    │  Remediation Layer              │  │
│  │  ┌────────────────────────┐ │    │  ┌────────────────────────────┐ │  │
│  │  │ Prometheus/Thanos      │ │    │  │ GitOps (ArgoCD)            │ │  │
│  │  │  - Resource metrics    │ │    │  │  - Config updates          │ │  │
│  │  │  - Cost data           │ │    │  │  - PR creation             │ │  │
│  │  │  - Performance metrics │ │    │  │  - Auto-merge (safe)       │ │  │
│  │  └────────────────────────┘ │    │  └────────────────────────────┘ │  │
│  │  ┌────────────────────────┐ │    │  ┌────────────────────────────┐ │  │
│  │  │ Falco                  │ │    │  │ Kyverno                    │ │  │
│  │  │  - Security events     │ │    │  │  - Policy mutations        │ │  │
│  │  │  - Anomaly detection   │ │    │  │  - Auto-remediation        │ │  │
│  │  └────────────────────────┘ │    │  └────────────────────────────┘ │  │
│  │  ┌────────────────────────┐ │    │  ┌────────────────────────────┐ │  │
│  │  │ Audit Logs             │ │    │  │ kubectl/API calls          │ │  │
│  │  │  - K8s API audit       │ │    │  │  - Direct remediation      │ │  │
│  │  │  - Compliance checks   │ │    │  │  - Emergency fixes         │ │  │
│  │  └────────────────────────┘ │    │  └────────────────────────────┘ │  │
│  └──────────────────────────────┘    └─────────────────────────────────┘  │
│                                                                            │
│  ┌──────────────────────────────────────────────────────────────────────┐ │
│  │  ML/Analytics Layer                                                   │ │
│  │  ┌────────────────────────────────────────────────────────────────┐  │ │
│  │  │ JupyterHub - Model Development                                  │  │ │
│  │  │  ┌──────────────────────────────────────────────────────────┐  │  │ │
│  │  │  │ Models:                                                   │  │  │ │
│  │  │  │  - Workload forecasting (LSTM/Prophet)                   │  │  │ │
│  │  │  │  - Anomaly detection (Isolation Forest)                  │  │  │ │
│  │  │  │  - Resource optimization (Reinforcement Learning)        │  │  │ │
│  │  │  │  - Cost prediction (Gradient Boosting)                   │  │  │ │
│  │  │  │  - Failure prediction (Random Forest)                    │  │  │ │
│  │  │  └──────────────────────────────────────────────────────────┘  │  │ │
│  │  │  ┌──────────────────────────────────────────────────────────┐  │  │ │
│  │  │  │ Model Serving:                                            │  │  │ │
│  │  │  │  - TensorFlow Serving / Seldon Core                      │  │  │ │
│  │  │  │  - REST/gRPC APIs                                         │  │  │ │
│  │  │  │  - Model versioning                                       │  │  │ │
│  │  │  └──────────────────────────────────────────────────────────┘  │  │ │
│  │  └────────────────────────────────────────────────────────────────┘  │ │
│  └──────────────────────────────────────────────────────────────────────┘ │
│                                                                            │
│  ┌──────────────────────────────────────────────────────────────────────┐ │
│  │  Kubernetes Clusters (Optimization Targets)                           │ │
│  │  ┌────────────────────────────────────────────────────────────────┐  │ │
│  │  │ Cluster Components:                                             │  │ │
│  │  │                                                                  │  │ │
│  │  │ ┌──────────────┬──────────────┬──────────────┬──────────────┐  │  │ │
│  │  │ │ VPA          │ KEDA         │ Karpenter    │ kube-green   │  │  │ │
│  │  │ │ Right-sizing │ Event        │ Node         │ Idle         │  │  │ │
│  │  │ │              │ Scaling      │ Optimization │ Shutdown     │  │  │ │
│  │  │ └──────────────┴──────────────┴──────────────┴──────────────┘  │  │ │
│  │  │                                                                  │  │ │
│  │  │ ┌──────────────────────────────────────────────────────────┐  │  │ │
│  │  │ │ Workload Optimization:                                    │  │  │ │
│  │  │ │  - Resource requests/limits adjusted                     │  │  │ │
│  │  │ │  - Topology spread constraints                           │  │  │ │
│  │  │ │  - Affinity/anti-affinity rules                          │  │  │ │
│  │  │ │  - QoS class optimization                                │  │  │ │
│  │  │ │  - PDB configuration                                      │  │  │ │
│  │  │ └──────────────────────────────────────────────────────────┘  │  │ │
│  │  │                                                                  │  │ │
│  │  │ ┌──────────────────────────────────────────────────────────┐  │  │ │
│  │  │ │ Node Optimization:                                        │  │  │ │
│  │  │ │  - Instance type selection                               │  │  │ │
│  │  │ │  - Spot/preemptible instances                            │  │  │ │
│  │  │ │  - Multi-AZ distribution                                 │  │  │ │
│  │  │ │  - Consolidation                                          │  │  │ │
│  │  │ └──────────────────────────────────────────────────────────┘  │  │ │
│  │  └────────────────────────────────────────────────────────────────┘  │ │
│  └──────────────────────────────────────────────────────────────────────┘ │
│                                                                            │
│  Optimization Loop (Continuous):                                           │
│  1. Collect metrics (1m intervals)                                         │
│  2. Analyze data (5m intervals)                                            │
│  3. Generate recommendations (15m intervals)                               │
│  4. Execute safe remediations (30m intervals)                              │
│  5. Monitor impact (continuous)                                            │
│  6. Learn and adapt (daily model updates)                                  │
└────────────────────────────────────────────────────────────────────────────┘
```

## Duration

26-30 hours

## Project Structure

```
projects/08-advanced-topics/project-03-autonomous-optimization/
├── README.md
├── control-plane/
│   ├── decision-engine/
│   │   ├── main.go
│   │   ├── pkg/
│   │   │   ├── cost/
│   │   │   │   ├── optimizer.go
│   │   │   │   └── analyzer.go
│   │   │   ├── performance/
│   │   │   │   ├── analyzer.go
│   │   │   │   └── profiler.go
│   │   │   ├── security/
│   │   │   │   ├── scanner.go
│   │   │   │   └── remediation.go
│   │   │   ├── compliance/
│   │   │   │   ├── monitor.go
│   │   │   │   └── auditor.go
│   │   │   └── capacity/
│   │   │       ├── planner.go
│   │   │       └── forecaster.go
│   │   └── kubernetes/
│   │       └── deployment.yaml
│   ├── ml-models/
│   │   ├── notebooks/
│   │   │   ├── workload-forecasting.ipynb
│   │   │   ├── anomaly-detection.ipynb
│   │   │   └── cost-optimization.ipynb
│   │   ├── models/
│   │   │   ├── lstm_workload_predictor/
│   │   │   ├── isolation_forest_anomaly/
│   │   │   └── gradient_boost_cost/
│   │   └── serving/
│   │       └── seldon-deployment.yaml
│   └── api/
│       └── openapi.yaml
├── collectors/
│   ├── prometheus/
│   │   ├── deployment.yaml
│   │   └── rules/
│   ├── opencost/
│   │   └── values.yaml
│   └── falco/
│       ├── values.yaml
│       └── rules/
├── optimizers/
│   ├── vpa/
│   │   └── recommender-config.yaml
│   ├── keda/
│   │   └── scaled-objects/
│   ├── karpenter/
│   │   ├── provisioner.yaml
│   │   └── templates/
│   └── kube-green/
│       └── sleepinfo.yaml
├── policies/
│   ├── kyverno/
│   │   ├── cost-policies.yaml
│   │   ├── security-policies.yaml
│   │   ├── compliance-policies.yaml
│   │   └── auto-remediation.yaml
│   └── opa/
│       └── rego-policies/
├── remediation/
│   ├── gitops/
│   │   └── argocd-config/
│   └── actions/
│       ├── resize-workloads.yaml
│       ├── update-node-groups.yaml
│       └── apply-security-patches.yaml
└── dashboards/
    ├── grafana/
    │   ├── optimization-overview.json
    │   ├── cost-savings.json
    │   └── security-posture.json
    └── reports/
        └── weekly-report-template.yaml
```

## Implementation Steps

### Phase 1: Infrastructure Setup (6 hours)

#### Step 1: Deploy Core Components

```bash
# Create namespace
kubectl create namespace optimization-system

# Install VPA
kubectl apply -f https://github.com/kubernetes/autoscaler/releases/download/vertical-pod-autoscaler-0.14.0/vertical-pod-autoscaler.yaml

# Configure VPA recommender with ML integration
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: vpa-recommender-config
  namespace: kube-system
data:
  recommender.yaml: |
    recommenderName: default
    checkpointInterval: 10m
    memory-saver: true
    recommendation-margin-fraction: 0.15
    pod-recommendation-min-cpu-millicores: 25
    pod-recommendation-min-memory-mb: 100
    target-cpu-percentile: 0.95
    target-memory-percentile: 0.95
EOF

# Install KEDA for event-driven autoscaling
helm repo add kedacore https://kedacore.github.io/charts
helm install keda kedacore/keda \
  --namespace keda \
  --create-namespace \
  --set operator.replicaCount=2

# Install Karpenter for node optimization
helm upgrade --install karpenter oci://public.ecr.aws/karpenter/karpenter \
  --version v0.32.0 \
  --namespace karpenter \
  --create-namespace \
  --set settings.clusterName=production-cluster \
  --set settings.interruptionQueueName=karpenter-interruption-queue

# Configure Karpenter Provisioner
cat <<EOF | kubectl apply -f -
apiVersion: karpenter.sh/v1alpha5
kind: Provisioner
metadata:
  name: default
spec:
  requirements:
    - key: karpenter.sh/capacity-type
      operator: In
      values: ["spot", "on-demand"]
    - key: kubernetes.io/arch
      operator: In
      values: ["amd64", "arm64"]
  limits:
    resources:
      cpu: 1000
      memory: 1000Gi
  providerRef:
    name: default
  consolidation:
    enabled: true
  ttlSecondsAfterEmpty: 30
  ttlSecondsUntilExpired: 604800  # 7 days
---
apiVersion: karpenter.k8s.aws/v1alpha1
kind: AWSNodeTemplate
metadata:
  name: default
spec:
  subnetSelector:
    karpenter.sh/discovery: production-cluster
  securityGroupSelector:
    karpenter.sh/discovery: production-cluster
  instanceProfile: KarpenterNodeInstanceProfile
  amiFamily: AL2
  tags:
    managed-by: karpenter
    optimization: enabled
EOF

# Install kube-green for idle resource management
kubectl apply -f https://github.com/kube-green/kube-green/releases/latest/download/kube-green.yaml

# Install OpenCost
helm install opencost opencost/opencost \
  --namespace opencost \
  --create-namespace \
  --set opencost.exporter.defaultClusterId=production \
  --set opencost.prometheus.existingPrometheusUrl=http://prometheus-server:80 \
  --set opencost.ui.enabled=true
```

#### Step 2: Deploy Falco for Runtime Security

```bash
# Install Falco with custom rules
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm install falco falcosecurity/falco \
  --namespace falco \
  --create-namespace \
  --set driver.kind=ebpf \
  --set falco.grpc.enabled=true \
  --set falco.grpcOutput.enabled=true

# Create custom Falco rules for optimization opportunities
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-rules-optimization
  namespace: falco
data:
  optimization-rules.yaml: |
    - rule: High Memory Usage Process
      desc: Detect processes using excessive memory
      condition: >
        evt.type = execve and
        proc.vmrss > 1000000000
      output: >
        High memory process detected
        (command=%proc.cmdline memory=%proc.vmrss container=%container.name)
      priority: WARNING
      tags: [optimization, memory]
    
    - rule: CPU Throttling Detected
      desc: Container experiencing CPU throttling
      condition: >
        container.cpu.throttled.time > 1000000000
      output: >
        CPU throttling detected
        (container=%container.name throttled_time=%container.cpu.throttled.time)
      priority: WARNING
      tags: [optimization, cpu]
    
    - rule: Idle Container
      desc: Container with very low resource usage
      condition: >
        container.cpu.usage.percent < 1 and
        container.memory.usage.percent < 5
      output: >
        Idle container detected
        (container=%container.name cpu=%container.cpu.usage.percent memory=%container.memory.usage.percent)
      priority: INFO
      tags: [optimization, idle]
EOF
```

### Phase 2: ML Model Development (8 hours)

#### Step 3: Deploy JupyterHub for Model Development

```bash
# Install JupyterHub
helm repo add jupyterhub https://jupyterhub.github.io/helm-chart/
helm install jupyterhub jupyterhub/jupyterhub \
  --namespace jupyterhub \
  --create-namespace \
  --values - <<EOF
hub:
  config:
    Authenticator:
      admin_users:
        - admin
    DummyAuthenticator:
      password: changeme
    JupyterHub:
      authenticator_class: dummy
singleuser:
  image:
    name: jupyter/tensorflow-notebook
    tag: latest
  storage:
    capacity: 10Gi
  cpu:
    limit: 4
    guarantee: 2
  memory:
    limit: 8G
    guarantee: 4G
EOF
```

#### Step 4: Create Workload Forecasting Model

Create a Jupyter notebook for workload forecasting:

```python
# workload-forecasting.ipynb

import pandas as pd
import numpy as np
from sklearn.preprocessing import MinMaxScaler
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import LSTM, Dense, Dropout
from prometheus_api_client import PrometheusConnect
import joblib

# Connect to Prometheus
prom = PrometheusConnect(url="http://prometheus-server.monitoring:80")

# Query historical CPU usage
query = 'sum(rate(container_cpu_usage_seconds_total[5m])) by (pod, namespace)'
data = prom.custom_query_range(
    query=query,
    start_time=(datetime.now() - timedelta(days=30)),
    end_time=datetime.now(),
    step='5m'
)

# Prepare data
df = pd.DataFrame(data)
scaler = MinMaxScaler()
scaled_data = scaler.fit_transform(df['value'].values.reshape(-1, 1))

# Create sequences
def create_sequences(data, seq_length=12):  # 12 * 5min = 1 hour lookback
    X, y = [], []
    for i in range(len(data) - seq_length):
        X.append(data[i:i+seq_length])
        y.append(data[i+seq_length])
    return np.array(X), np.array(y)

X, y = create_sequences(scaled_data)

# Split train/test
split = int(0.8 * len(X))
X_train, X_test = X[:split], X[split:]
y_train, y_test = y[:split], y[split:]

# Build LSTM model
model = Sequential([
    LSTM(128, return_sequences=True, input_shape=(X_train.shape[1], 1)),
    Dropout(0.2),
    LSTM(64, return_sequences=True),
    Dropout(0.2),
    LSTM(32),
    Dropout(0.2),
    Dense(1)
])

model.compile(optimizer='adam', loss='mse', metrics=['mae'])

# Train
history = model.fit(
    X_train, y_train,
    epochs=50,
    batch_size=32,
    validation_data=(X_test, y_test),
    verbose=1
)

# Save model
model.save('/models/lstm_workload_predictor')
joblib.dump(scaler, '/models/lstm_scaler.pkl')

# Prediction function
def predict_workload(lookback_data, horizon=12):
    """Predict next 'horizon' timesteps (default 1 hour)"""
    scaled_input = scaler.transform(lookback_data.reshape(-1, 1))
    predictions = []
    
    current_sequence = scaled_input[-12:]  # Last hour
    
    for _ in range(horizon):
        pred = model.predict(current_sequence.reshape(1, 12, 1))
        predictions.append(pred[0, 0])
        current_sequence = np.append(current_sequence[1:], pred)
    
    return scaler.inverse_transform(np.array(predictions).reshape(-1, 1))

# Evaluation
predictions = model.predict(X_test)
predictions = scaler.inverse_transform(predictions)
actual = scaler.inverse_transform(y_test)

mae = np.mean(np.abs(predictions - actual))
print(f"Mean Absolute Error: {mae}")

# Save predictions for validation
pd.DataFrame({
    'actual': actual.flatten(),
    'predicted': predictions.flatten()
}).to_csv('/models/validation_results.csv')
```

#### Step 5: Create Anomaly Detection Model

```python
# anomaly-detection.ipynb

from sklearn.ensemble import IsolationForest
from sklearn.preprocessing import StandardScaler
import pandas as pd
import numpy as np

# Collect resource metrics
metrics_query = '''
    {
        cpu: sum(rate(container_cpu_usage_seconds_total[5m])) by (pod, namespace),
        memory: sum(container_memory_usage_bytes) by (pod, namespace),
        network_rx: sum(rate(container_network_receive_bytes_total[5m])) by (pod, namespace),
        network_tx: sum(rate(container_network_transmit_bytes_total[5m])) by (pod, namespace),
        restarts: sum(kube_pod_container_status_restarts_total) by (pod, namespace),
        throttling: sum(rate(container_cpu_cfs_throttled_seconds_total[5m])) by (pod, namespace)
    }
'''

# Fetch and combine metrics
# ... (data fetching code)

# Feature engineering
features = pd.DataFrame({
    'cpu_usage': cpu_data,
    'memory_usage': memory_data,
    'network_total': network_rx + network_tx,
    'restart_rate': restarts,
    'throttle_rate': throttling,
    'cpu_variance': cpu_data.rolling(window=12).var(),
    'memory_variance': memory_data.rolling(window=12).var()
})

# Scale features
scaler = StandardScaler()
scaled_features = scaler.fit_transform(features.fillna(0))

# Train Isolation Forest
iso_forest = IsolationForest(
    contamination=0.1,  # Expected 10% anomalies
    random_state=42,
    n_estimators=100,
    max_samples='auto'
)

iso_forest.fit(scaled_features)

# Predict anomalies
anomaly_scores = iso_forest.decision_function(scaled_features)
anomalies = iso_forest.predict(scaled_features)

# Identify top anomalies
anomaly_df = pd.DataFrame({
    'pod': features.index,
    'anomaly_score': anomaly_scores,
    'is_anomaly': anomalies == -1
})

top_anomalies = anomaly_df[anomaly_df['is_anomaly']].nlargest(20, 'anomaly_score', keep='first')

# Save model
joblib.dump(iso_forest, '/models/isolation_forest_anomaly.pkl')
joblib.dump(scaler, '/models/anomaly_scaler.pkl')

# Categorize anomalies
def categorize_anomaly(row):
    if row['cpu_usage'] > features['cpu_usage'].quantile(0.95):
        return 'high_cpu'
    elif row['memory_usage'] > features['memory_usage'].quantile(0.95):
        return 'high_memory'
    elif row['restart_rate'] > 0:
        return 'frequent_restarts'
    elif row['throttle_rate'] > 0:
        return 'cpu_throttling'
    else:
        return 'unknown'

top_anomalies['category'] = top_anomalies.apply(categorize_anomaly, axis=1)
top_anomalies.to_csv('/models/detected_anomalies.csv')
```

### Phase 3: Decision Engine (7 hours)

#### Step 6: Build Cost Optimizer

```go
// control-plane/decision-engine/pkg/cost/optimizer.go

package cost

import (
    "context"
    "fmt"
    "time"
    
    "github.com/prometheus/client_golang/api"
    v1 "github.com/prometheus/client_golang/api/prometheus/v1"
    corev1 "k8s.io/api/core/v1"
    metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
    "k8s.io/client-go/kubernetes"
)

type CostOptimizer struct {
    kubeClient *kubernetes.Clientset
    promAPI    v1.API
    threshold  float64 // Cost reduction threshold percentage
}

type Recommendation struct {
    Type        string
    Target      string
    Namespace   string
    Action      string
    Savings     float64
    Confidence  float64
    Impact      string
    AutoApply   bool
}

func NewCostOptimizer(kubeClient *kubernetes.Clientset, promURL string) (*CostOptimizer, error) {
    client, err := api.NewClient(api.Config{Address: promURL})
    if err != nil {
        return nil, err
    }
    
    return &CostOptimizer{
        kubeClient: kubeClient,
        promAPI:    v1.NewAPI(client),
        threshold:  10.0, // 10% minimum savings
    }, nil
}

func (co *CostOptimizer) AnalyzeAndRecommend(ctx context.Context) ([]Recommendation, error) {
    recommendations := []Recommendation{}
    
    // 1. Identify oversized pods
    oversizedRecs, err := co.findOversizedPods(ctx)
    if err != nil {
        return nil, fmt.Errorf("failed to find oversized pods: %w", err)
    }
    recommendations = append(recommendations, oversizedRecs...)
    
    // 2. Find idle workloads
    idleRecs, err := co.findIdleWorkloads(ctx)
    if err != nil {
        return nil, fmt.Errorf("failed to find idle workloads: %w", err)
    }
    recommendations = append(recommendations, idleRecs...)
    
    // 3. Check for node optimization opportunities
    nodeRecs, err := co.optimizeNodes(ctx)
    if err != nil {
        return nil, fmt.Errorf("failed to optimize nodes: %w", err)
    }
    recommendations = append(recommendations, nodeRecs...)
    
    // 4. Identify spot instance opportunities
    spotRecs, err := co.identifySpotOpportunities(ctx)
    if err != nil {
        return nil, fmt.Errorf("failed to identify spot opportunities: %w", err)
    }
    recommendations = append(recommendations, spotRecs...)
    
    return recommendations, nil
}

func (co *CostOptimizer) findOversizedPods(ctx context.Context) ([]Recommendation, error) {
    recommendations := []Recommendation{}
    
    // Query for CPU and memory usage vs requests
    query := `
        sum by (pod, namespace) (
            rate(container_cpu_usage_seconds_total{container!=""}[24h])
        ) / sum by (pod, namespace) (
            kube_pod_container_resource_requests{resource="cpu"}
        ) < 0.3
    `
    
    result, warnings, err := co.promAPI.Query(ctx, query, time.Now())
    if err != nil {
        return nil, err
    }
    if len(warnings) > 0 {
        fmt.Printf("Warnings: %v\n", warnings)
    }
    
    // Process results
    for _, sample := range result.(model.Vector) {
        pod := string(sample.Metric["pod"])
        namespace := string(sample.Metric["namespace"])
        utilizationPct := float64(sample.Value) * 100
        
        // Get current resource requests
        podObj, err := co.kubeClient.CoreV1().Pods(namespace).Get(ctx, pod, metav1.GetOptions{})
        if err != nil {
            continue
        }
        
        // Calculate savings
        currentCost := co.calculatePodCost(podObj)
        recommendedCost := currentCost * utilizationPct / 100
        savings := currentCost - recommendedCost
        
        if savings > co.threshold {
            recommendations = append(recommendations, Recommendation{
                Type:       "RightSize",
                Target:     fmt.Sprintf("%s/%s", namespace, pod),
                Namespace:  namespace,
                Action:     fmt.Sprintf("Reduce CPU request by %0.0f%%", 100-utilizationPct),
                Savings:    savings,
                Confidence: 0.9,
                Impact:     "low",
                AutoApply:  true, // Safe to auto-apply
            })
        }
    }
    
    return recommendations, nil
}

func (co *CostOptimizer) findIdleWorkloads(ctx context.Context) ([]Recommendation, error) {
    recommendations := []Recommendation{}
    
    // Find deployments with 0 traffic
    query := `
        sum by (namespace, deployment) (
            rate(istio_requests_total[7d])
        ) == 0
    `
    
    result, _, err := co.promAPI.Query(ctx, query, time.Now())
    if err != nil {
        return nil, err
    }
    
    for _, sample := range result.(model.Vector) {
        namespace := string(sample.Metric["namespace"])
        deployment := string(sample.Metric["deployment"])
        
        // Get deployment cost
        deploy, err := co.kubeClient.AppsV1().Deployments(namespace).Get(ctx, deployment, metav1.GetOptions{})
        if err != nil {
            continue
        }
        
        cost := co.calculateDeploymentCost(deploy)
        
        recommendations = append(recommendations, Recommendation{
            Type:       "Idle",
            Target:     fmt.Sprintf("%s/%s", namespace, deployment),
            Namespace:  namespace,
            Action:     "Scale to zero or delete if unused",
            Savings:    cost,
            Confidence: 0.95,
            Impact:     "medium",
            AutoApply:  false, // Require manual review
        })
    }
    
    return recommendations, nil
}

func (co *CostOptimizer) optimizeNodes(ctx context.Context) ([]Recommendation, error) {
    recommendations := []Recommendation{}
    
    // Find nodes with low utilization
    query := `
        avg by (node) (
            rate(node_cpu_seconds_total{mode="idle"}[1h])
        ) > 0.5
    `
    
    result, _, err := co.promAPI.Query(ctx, query, time.Now())
    if err != nil {
        return nil, err
    }
    
    for _, sample := range result.(model.Vector) {
        node := string(sample.Metric["node"])
        idlePct := float64(sample.Value) * 100
        
        // Calculate node cost
        nodeCost := co.getNodeCost(node)
        potentialSavings := nodeCost * (idlePct / 100)
        
        if potentialSavings > 50 { // $50/month threshold
            recommendations = append(recommendations, Recommendation{
                Type:       "NodeOptimization",
                Target:     node,
                Namespace:  "",
                Action:     fmt.Sprintf("Consider consolidation (%.0f%% idle)", idlePct),
                Savings:    potentialSavings,
                Confidence: 0.8,
                Impact:     "high",
                AutoApply:  false,
            })
        }
    }
    
    return recommendations, nil
}

func (co *CostOptimizer) identifySpotOpportunities(ctx context.Context) ([]Recommendation, error) {
    recommendations := []Recommendation{}
    
    // Find workloads that can tolerate interruptions
    deployments, err := co.kubeClient.AppsV1().Deployments("").List(ctx, metav1.ListOptions{})
    if err != nil {
        return nil, err
    }
    
    for _, deploy := range deployments.Items {
        // Check if already using spot
        if deploy.Spec.Template.Spec.NodeSelector["karpenter.sh/capacity-type"] == "spot" {
            continue
        }
        
        // Check if suitable for spot (has replicas and PDB)
        if *deploy.Spec.Replicas >= 2 {
            cost := co.calculateDeploymentCost(&deploy)
            savings := cost * 0.7 // 70% savings with spot
            
            recommendations = append(recommendations, Recommendation{
                Type:       "SpotInstance",
                Target:     fmt.Sprintf("%s/%s", deploy.Namespace, deploy.Name),
                Namespace:  deploy.Namespace,
                Action:     "Migrate to spot instances",
                Savings:    savings,
                Confidence: 0.85,
                Impact:     "medium",
                AutoApply:  false, // Needs PDB verification
            })
        }
    }
    
    return recommendations, nil
}

func (co *CostOptimizer) calculatePodCost(pod *corev1.Pod) float64 {
    // Simplified cost calculation
    // In production, integrate with OpenCost or cloud billing APIs
    var totalCPU, totalMemory float64
    
    for _, container := range pod.Spec.Containers {
        totalCPU += float64(container.Resources.Requests.Cpu().MilliValue()) / 1000
        totalMemory += float64(container.Resources.Requests.Memory().Value()) / (1024 * 1024 * 1024)
    }
    
    // Example pricing: $0.04/vCPU-hour, $0.005/GB-hour
    monthlyCPUCost := totalCPU * 0.04 * 730
    monthlyMemCost := totalMemory * 0.005 * 730
    
    return monthlyCPUCost + monthlyMemCost
}

func (co *CostOptimizer) calculateDeploymentCost(deploy *appsv1.Deployment) float64 {
    // Similar to calculatePodCost but for deployment
    // Would need to fetch pod template and multiply by replicas
    return 0 // Placeholder
}

func (co *CostOptimizer) getNodeCost(node string) float64 {
    // Get from cloud provider pricing API
    // Placeholder - in production, query AWS/GCP/Azure pricing
    return 100.0 // $100/month placeholder
}
```

#### Step 7: Build Security Scanner

```go
// control-plane/decision-engine/pkg/security/scanner.go

package security

import (
    "context"
    "fmt"
    
    corev1 "k8s.io/api/core/v1"
    metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
    "k8s.io/client-go/kubernetes"
)

type SecurityScanner struct {
    kubeClient *kubernetes.Clientset
}

type SecurityIssue struct {
    Severity    string // Critical, High, Medium, Low
    Type        string
    Resource    string
    Namespace   string
    Description string
    Remediation string
    AutoFix     bool
}

func NewSecurityScanner(kubeClient *kubernetes.Clientset) *SecurityScanner {
    return &SecurityScanner{kubeClient: kubeClient}
}

func (ss *SecurityScanner) ScanCluster(ctx context.Context) ([]SecurityIssue, error) {
    issues := []SecurityIssue{}
    
    // 1. Check for pods running as root
    rootIssues, err := ss.checkRunAsRoot(ctx)
    if err != nil {
        return nil, err
    }
    issues = append(issues, rootIssues...)
    
    // 2. Check for privileged containers
    privIssues, err := ss.checkPrivilegedContainers(ctx)
    if err != nil {
        return nil, err
    }
    issues = append(issues, privIssues...)
    
    // 3. Check for missing resource limits
    limitIssues, err := ss.checkResourceLimits(ctx)
    if err != nil {
        return nil, err
    }
    issues = append(issues, limitIssues...)
    
    // 4. Check for exposed secrets
    secretIssues, err := ss.checkExposedSecrets(ctx)
    if err != nil {
        return nil, err
    }
    issues = append(issues, secretIssues...)
    
    return issues, nil
}

func (ss *SecurityScanner) checkRunAsRoot(ctx context.Context) ([]SecurityIssue, error) {
    issues := []SecurityIssue{}
    
    pods, err := ss.kubeClient.CoreV1().Pods("").List(ctx, metav1.ListOptions{})
    if err != nil {
        return nil, err
    }
    
    for _, pod := range pods.Items {
        if pod.Spec.SecurityContext == nil || 
           pod.Spec.SecurityContext.RunAsNonRoot == nil ||
           !*pod.Spec.SecurityContext.RunAsNonRoot {
            
            issues = append(issues, SecurityIssue{
                Severity:    "High",
                Type:        "RunAsRoot",
                Resource:    fmt.Sprintf("Pod/%s", pod.Name),
                Namespace:   pod.Namespace,
                Description: "Pod running as root user",
                Remediation: "Add securityContext.runAsNonRoot: true",
                AutoFix:     true,
            })
        }
    }
    
    return issues, nil
}

func (ss *SecurityScanner) checkPrivilegedContainers(ctx context.Context) ([]SecurityIssue, error) {
    issues := []SecurityIssue{}
    
    pods, err := ss.kubeClient.CoreV1().Pods("").List(ctx, metav1.ListOptions{})
    if err != nil {
        return nil, err
    }
    
    for _, pod := range pods.Items {
        for _, container := range pod.Spec.Containers {
            if container.SecurityContext != nil && 
               container.SecurityContext.Privileged != nil &&
               *container.SecurityContext.Privileged {
                
                issues = append(issues, SecurityIssue{
                    Severity:    "Critical",
                    Type:        "Privileged",
                    Resource:    fmt.Sprintf("Pod/%s, Container/%s", pod.Name, container.Name),
                    Namespace:   pod.Namespace,
                    Description: "Container running in privileged mode",
                    Remediation: "Remove privileged: true unless absolutely necessary",
                    AutoFix:     false, // Requires manual review
                })
            }
        }
    }
    
    return issues, nil
}

func (ss *SecurityScanner) checkResourceLimits(ctx context.Context) ([]SecurityIssue, error) {
    issues := []SecurityIssue{}
    
    pods, err := ss.kubeClient.CoreV1().Pods("").List(ctx, metav1.ListOptions{})
    if err != nil {
        return nil, err
    }
    
    for _, pod := range pods.Items {
        for _, container := range pod.Spec.Containers {
            if container.Resources.Limits == nil || 
               container.Resources.Limits.Cpu().IsZero() ||
               container.Resources.Limits.Memory().IsZero() {
                
                issues = append(issues, SecurityIssue{
                    Severity:    "Medium",
                    Type:        "MissingLimits",
                    Resource:    fmt.Sprintf("Pod/%s, Container/%s", pod.Name, container.Name),
                    Namespace:   pod.Namespace,
                    Description: "Container without resource limits (DoS risk)",
                    Remediation: "Add resources.limits for CPU and memory",
                    AutoFix:     true, // Can use VPA recommendations
                })
            }
        }
    }
    
    return issues, nil
}

func (ss *SecurityScanner) checkExposedSecrets(ctx context.Context) ([]SecurityIssue, error) {
    issues := []SecurityIssue{}
    
    // Check for secrets in environment variables
    pods, err := ss.kubeClient.CoreV1().Pods("").List(ctx, metav1.ListOptions{})
    if err != nil {
        return nil, err
    }
    
    sensitivePatterns := []string{"password", "token", "key", "secret", "credential"}
    
    for _, pod := range pods.Items {
        for _, container := range pod.Spec.Containers {
            for _, env := range container.Env {
                for _, pattern := range sensitivePatterns {
                    if contains(env.Name, pattern) && env.ValueFrom == nil {
                        issues = append(issues, SecurityIssue{
                            Severity:    "High",
                            Type:        "ExposedSecret",
                            Resource:    fmt.Sprintf("Pod/%s, Container/%s", pod.Name, container.Name),
                            Namespace:   pod.Namespace,
                            Description: fmt.Sprintf("Potential secret in environment variable: %s", env.Name),
                            Remediation: "Use Secret resource with valueFrom.secretKeyRef",
                            AutoFix:     false,
                        })
                    }
                }
            }
        }
    }
    
    return issues, nil
}

func contains(s, substr string) bool {
    return strings.Contains(strings.ToLower(s), strings.ToLower(substr))
}
```

### Phase 4: Auto-Remediation (3 hours)

#### Step 8: Implement Auto-Remediation with Kyverno

```yaml
# policies/kyverno/auto-remediation.yaml

apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: auto-add-resource-limits
annotations:
    policies.kyverno.io/title: Auto-add Resource Limits
    policies.kyverno.io/description: Automatically add resource limits based on VPA recommendations
spec:
  background: true
  rules:
  - name: add-limits-from-vpa
    match:
      any:
      - resources:
          kinds:
          - Pod
    preconditions:
      all:
      - key: "{{request.object.spec.containers[].resources.limits}}"
        operator: AnyNotIn
        value: ["*"]
    mutate:
      foreach:
      - list: "request.object.spec.containers"
        patchStrategicMerge:
          spec:
            containers:
            - name: "{{ element.name }}"
              resources:
                limits:
                  cpu: "{{ element.resources.requests.cpu || '100m' }}"
                  memory: "{{ element.resources.requests.memory || '128Mi' }}"
---
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: auto-fix-security-context
  annotations:
    policies.kyverno.io/title: Auto-fix Security Context
    policies.kyverno.io/description: Automatically add secure defaults
spec:
  background: true
  rules:
  - name: add-security-context
    match:
      any:
      - resources:
          kinds:
          - Pod
    exclude:
      any:
      - resources:
          namespaces:
          - kube-system
          - kube-public
    mutate:
      patchStrategicMerge:
        spec:
          securityContext:
            runAsNonRoot: true
            seccompProfile:
              type: RuntimeDefault
          containers:
          - (name): "*"
            securityContext:
              allowPrivilegeEscalation: false
              readOnlyRootFilesystem: true
              runAsNonRoot: true
              capabilities:
                drop:
                - ALL
```

### Phase 5: Reporting and Dashboards (2 hours)

#### Step 9: Create Optimization Dashboard

```json
{
  "title": "Autonomous Optimization Engine",
  "panels": [
    {
      "id": 1,
      "title": "Monthly Cost Savings",
      "targets": [{
        "expr": "sum(optimization_cost_savings_total) by (category)"
      }],
      "type": "stat",
      "fieldConfig": {
        "defaults": {
          "unit": "currencyUSD"
        }
      }
    },
    {
      "id": 2,
      "title": "Active Recommendations",
      "targets": [{
        "expr": "count(optimization_recommendations{status='pending'}) by (type)"
      }],
      "type": "piechart"
    },
    {
      "id": 3,
      "title": "Auto-Applied vs Manual",
      "targets": [{
        "expr": "sum(optimization_actions_total) by (auto_applied)"
      }],
      "type": "bargauge"
    },
    {
      "id": 4,
      "title": "Security Issues Remediated",
      "targets": [{
        "expr": "sum(increase(security_issues_remediated_total[24h])) by (severity)"
      }],
      "type": "timeseries"
    },
    {
      "id": 5,
      "title": "Workload Forecast Accuracy",
      "targets": [{
        "expr": "ml_model_accuracy{model='workload_forecasting'}"
      }],
      "type": "gauge"
    },
    {
      "id": 6,
      "title": "Resource Utilization Trend",
      "targets": [{
        "expr": "avg(kube_pod_container_resource_requests{resource='cpu'}) / avg(kube_node_status_allocatable{resource='cpu'})"
      }],
      "type": "timeseries"
    }
  ]
}
```

## Testing

### Trigger Optimization Cycle

```bash
# Deploy test workload with oversized resources
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: oversized-app
  namespace: default
spec:
  replicas: 3
  selector:
    matchLabels:
      app: oversized
  template:
    metadata:
      labels:
        app: oversized
    spec:
      containers:
      - name: app
        image: nginx
        resources:
          requests:
            cpu: "2000m"      # Way too much for nginx
            memory: "4Gi"
          limits:
            cpu: "2000m"
            memory: "4Gi"
EOF

# Wait for VPA to generate recommendations
sleep 300

# Check VPA recommendations
kubectl get vpa -n default

# Check optimization engine recommendations
kubectl logs -n optimization-system deployment/decision-engine | grep oversized-app

# Verify auto-remediation
kubectl get deployment oversized-app -o yaml | grep -A 5 resources:
```

## Cleanup

```bash
# Remove optimization engine
kubectl delete namespace optimization-system

# Uninstall components
kubectl delete -f https://github.com/kubernetes/autoscaler/releases/download/vertical-pod-autoscaler-0.14.0/vertical-pod-autoscaler.yaml
helm uninstall keda -n keda
helm uninstall karpenter -n karpenter
helm uninstall opencost -n opencost
helm uninstall falco -n falco
```

## Key Learnings

1. **ML-Driven Optimization** - Using predictive models for proactive optimization
2. **Cost Management** - Automated cost reduction through right-sizing and spot instances
3. **Security Automation** - Continuous scanning and auto-remediation
4. **Vertical Pod Autoscaler** - ML-enhanced resource recommendations
5. **Event-Driven Scaling** - KEDA for workload-specific scaling
6. **Node Optimization** - Karpenter for efficient node provisioning
7. **Policy as Code** - Kyverno for automated enforcement
8. **Comprehensive Monitoring** - ML model accuracy and business impact metrics

## Future Enhancements

1. **Custom Operator** - Build custom controller for optimization CRDs
2. **Multi-Cloud** - Extend to optimize across AWS, GCP, Azure
3. **FinOps Integration** - Integrate with cloud billing APIs
4. **Advanced ML** - Reinforcement learning for optimization policies
5. **Chaos Engineering** - Integrate Chaos Mesh for resilience testing
6. **Carbon Awareness** - Optimize for carbon footprint, not just cost

## References

- [Vertical Pod Autoscaler](https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler)
- [KEDA](https://keda.sh/)
- [Karpenter](https://karpenter.sh/)
- [OpenCost](https://www.opencost.io/)
- [Kyverno](https://kyverno.io/)
- [Falco](https://falco.org/)
