# Module 08: Advanced Topics

## Overview

This final module covers advanced Kubernetes concepts and emerging technologies. You'll learn about Custom Resource Definitions (CRDs), operators, event-driven autoscaling with KEDA, vertical pod autoscaling, and advanced node management with Karpenter.

## Learning Objectives

By the end of this module, you will be able to:

- Create and use Custom Resource Definitions (CRDs)
- Understand Kubernetes operators and controller patterns
- Implement event-driven autoscaling with KEDA
- Deploy Vertical Pod Autoscaler (VPA)
- Use Karpenter for advanced node provisioning
- Understand admission webhooks (validating and mutating)
- Implement custom controllers
- Apply advanced scheduling techniques

## Prerequisites

- Completed all previous modules (01-07)
- Strong understanding of Kubernetes architecture
- Familiarity with Go programming (for operator development)
- Understanding of Kubernetes API and controllers

## Module Content

### 1. Custom Resource Definitions (CRDs)

Extend Kubernetes API with custom resources.

#### Creating a CRD

```yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: applications.example.com
spec:
  group: example.com
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            properties:
              replicas:
                type: integer
                minimum: 1
                maximum: 10
              image:
                type: string
              resources:
                type: object
                properties:
                  requests:
                    type: object
                    properties:
                      cpu:
                        type: string
                      memory:
                        type: string
                  limits:
                    type: object
                    properties:
                      cpu:
                        type: string
                      memory:
                        type: string
          status:
            type: object
            properties:
              conditions:
                type: array
                items:
                  type: object
                  properties:
                    type:
                      type: string
                    status:
                      type: string
                    lastTransitionTime:
                      type: string
                      format: date-time
                    reason:
                      type: string
                    message:
                      type: string
              phase:
                type: string
    additionalPrinterColumns:
    - name: Replicas
      type: integer
      jsonPath: .spec.replicas
    - name: Phase
      type: string
      jsonPath: .status.phase
    - name: Age
      type: date
      jsonPath: .metadata.creationTimestamp
    subresources:
      status: {}
      scale:
        specReplicasPath: .spec.replicas
        statusReplicasPath: .status.replicas
  scope: Namespaced
  names:
    plural: applications
    singular: application
    kind: Application
    shortNames:
    - app
```

#### Using the CRD

```yaml
apiVersion: example.com/v1
kind: Application
metadata:
  name: my-application
  namespace: default
spec:
  replicas: 3
  image: nginx:1.25
  resources:
    requests:
      cpu: "100m"
      memory: "128Mi"
    limits:
      cpu: "200m"
      memory: "256Mi"
```

**Access Custom Resources:**
```bash
# List applications
kubectl get applications
kubectl get app  # using short name

# Describe
kubectl describe application my-application

# Get YAML
kubectl get application my-application -o yaml

# Scale (if subresources.scale defined)
kubectl scale application my-application --replicas=5
```

### 2. Kubernetes Operators

Operators = CRDs + Controllers (domain-specific knowledge encoded).

#### Operator Pattern

```
┌─────────────────────────────────────┐
│          Kubernetes API             │
└───────────────┬─────────────────────┘
                │
        ┌───────▼────────┐
        │  Watch Events  │
        └───────┬────────┘
                │
        ┌───────▼────────┐
        │   Controller   │ (Reconciliation Loop)
        └───────┬────────┘
                │
    ┌───────────┴────────────┐
    │                        │
┌───▼──────┐        ┌────────▼────┐
│  Create  │        │   Update    │
│ Resources│        │  Resources  │
└──────────┘        └─────────────┘
```

#### Controller Reconciliation Loop

```
Desired State (CR) ──> Compare ──> Actual State
                          │
                          ▼
                     Take Action
                          │
                          └──> Update Status
```

#### Building an Operator (Kubebuilder)

```bash
# Install Kubebuilder
curl -L -o kubebuilder https://go.kubebuilder.io/dl/latest/$(go env GOOS)/$(go env GOARCH)
chmod +x kubebuilder && mv kubebuilder /usr/local/bin/

# Initialize project
mkdir my-operator && cd my-operator
kubebuilder init --domain example.com --repo github.com/myorg/my-operator

# Create API
kubebuilder create api --group apps --version v1 --kind Application

# Implement controller logic (api/v1/application_types.go, controllers/application_controller.go)

# Install CRDs
make install

# Run operator locally
make run

# Build and deploy
make docker-build docker-push IMG=myregistry/my-operator:v1.0.0
make deploy IMG=myregistry/my-operator:v1.0.0
```

### 3. KEDA (Kubernetes Event-Driven Autoscaling)

Scale applications based on external metrics and events.

#### Installation

```bash
# Add Helm repository
helm repo add kedacore https://kedacore.github.io/charts
helm repo update

# Install KEDA
helm install keda kedacore/keda \
  --namespace keda \
  --create-namespace \
  --set operator.replicaCount=2
```

#### ScaledObject

**Prometheus Scaler:**
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: prometheus-scaler
  namespace: default
spec:
  scaleTargetRef:
    name: my-deployment
  minReplicaCount: 2
  maxReplicaCount: 20
  pollingInterval: 30
  cooldownPeriod: 300
  triggers:
  - type: prometheus
    metadata:
      serverAddress: http://prometheus.monitoring:9090
      metricName: http_requests_total
      query: |
        sum(rate(http_requests_total{deployment="my-deployment"}[2m]))
      threshold: '100'
```

**RabbitMQ Scaler:**
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: rabbitmq-scaler
spec:
  scaleTargetRef:
    name: message-processor
  minReplicaCount: 1
  maxReplicaCount: 30
  triggers:
  - type: rabbitmq
    metadata:
      queueName: work-queue
      mode: QueueLength
      value: "10"
      host: amqp://user:password@rabbitmq.default:5672/
```

**Kafka Scaler:**
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: kafka-scaler
spec:
  scaleTargetRef:
    name: kafka-consumer
  minReplicaCount: 1
  maxReplicaCount: 50
  triggers:
  - type: kafka
    metadata:
      bootstrapServers: kafka.kafka:9092
      consumerGroup: my-group
      topic: events
      lagThreshold: "100"
```

**CPU + Custom Metrics:**
```yaml
apiVersion: keda.sh/v1alpha1
kind: ScaledObject
metadata:
  name: multi-trigger-scaler
spec:
  scaleTargetRef:
    name: api-server
  minReplicaCount: 2
  maxReplicaCount: 20
  triggers:
  - type: cpu
    metricType: Utilization
    metadata:
      value: "70"
  - type: prometheus
    metadata:
      serverAddress: http://prometheus.monitoring:9090
      query: sum(rate(http_requests_total[1m]))
      threshold: '1000'
```

**Available Scalers:**
- Prometheus, Azure Monitor, Datadog, New Relic
- AWS CloudWatch, SQS, Kinesis
- GCP Pub/Sub, Stack driver
- RabbitMQ, Kafka, NATS, Redis
- PostgreSQL, MySQL, MongoDB
- HTTP, Cron

### 4. Vertical Pod Autoscaler (VPA)

Automatically adjust CPU and memory requests/limits.

#### Installation

```bash
# Clone repository
git clone https://github.com/kubernetes/autoscaler.git
cd autoscaler/vertical-pod-autoscaler

# Install VPA
./hack/vpa-up.sh

# Verify installation
kubectl get pods -n kube-system | grep vpa
```

**Components:**
- **Recommender**: Analyzes resource usage and recommends values
- **Updater**: Evicts pods that need updates
- **Admission Controller**: Applies recommendations to new pods

#### VPA Resource

**Auto Mode** (automatic updates):
```yaml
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
    updateMode: "Auto"  # Auto, Recreate, Initial, Off
  resourcePolicy:
    containerPolicies:
    - containerName: '*'
      minAllowed:
        cpu: 100m
        memory: 128Mi
      maxAllowed:
        cpu: 2000m
        memory: 4Gi
      controlledResources:
      - cpu
      - memory
```

**Recommendation Only** (Off mode):
```yaml
apiVersion: autoscaling.k8s.io/v1
kind: VerticalPodAutoscaler
metadata:
  name: my-app-vpa-recommend
spec:
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  updatePolicy:
    updateMode: "Off"  # Just recommendations, no updates
```

**Check Recommendations:**
```bash
kubectl describe vpa my-app-vpa
```

**Update Modes:**
- **Auto**: VPA updates pods automatically (with restarts)
- **Recreate**: VPA recreates pods with new resources
- **Initial**: VPA only sets resources on pod creation
- **Off**: VPA only provides recommendations

### 5. Karpenter (Advanced Node Autoscaling)

Efficient, fast node provisioning for AWS EKS.

#### Installation (AWS EKS)

```bash
# Install Karpenter
helm repo add karpenter https://charts.karpenter.sh
helm repo update

export CLUSTER_NAME=my-cluster
export AWS_ACCOUNT_ID=123456789012
export AWS_REGION=us-east-1

helm install karpenter karpenter/karpenter \
  --namespace karpenter \
  --create-namespace \
  --set clusterName=${CLUSTER_NAME} \
  --set clusterEndpoint=$(aws eks describe-cluster --name ${CLUSTER_NAME} --query "cluster.endpoint" --output text) \
  --set aws.defaultInstanceProfile=KarpenterNodeInstanceProfile-${CLUSTER_NAME}
```

#### Provisioner

```yaml
apiVersion: karpenter.sh/v1alpha5
kind: Provisioner
metadata:
  name: default
spec:
  # Requirements for nodes
  requirements:
    - key: karpenter.sh/capacity-type
      operator: In
      values: ["spot", "on-demand"]
    - key: node.kubernetes.io/instance-type
      operator: In
      values:
        - m5.large
        - m5.xlarge
        - m5.2xlarge
    - key: topology.kubernetes.io/zone
      operator: In
      values:
        - us-east-1a
        - us-east-1b
        - us-east-1c
  
  # Limits
  limits:
    resources:
      cpu: "1000"
      memory: "1000Gi"
  
  # Provider-specific configuration
  providerRef:
    name: default
  
  # TTL for empty nodes
  ttlSecondsAfterEmpty: 30
  
  # TTL for nodes
  ttlSecondsUntilExpired: 604800  # 7 days
  
  # Consolidation
  consolidation:
    enabled: true
```

**AWSNodeTemplate:**
```yaml
apiVersion: karpenter.k8s.aws/v1alpha1
kind: AWSNodeTemplate
metadata:
  name: default
spec:
  subnetSelector:
    karpenter.sh/discovery: ${CLUSTER_NAME}
  
  securityGroupSelector:
    karpenter.sh/discovery: ${CLUSTER_NAME}
  
  instanceProfile: KarpenterNodeInstanceProfile-${CLUSTER_NAME}
  
  tags:
    Name: karpenter-node
    Environment: production
  
  blockDeviceMappings:
    - deviceName: /dev/xvda
      ebs:
        volumeSize: 100Gi
        volumeType: gp3
        encrypted: true
  
  userData: |
    #!/bin/bash
    echo "Custom user data"
```

**Benefits:**
- **Fast**: Provisions nodes in ~45 seconds (vs. minutes with Cluster Autoscaler)
- **Efficient**: Bin-packing, consolidation
- **Flexible**: Instance type selection, spot instances
- **Cost-effective**: Automatic rightsizing

### 6. Admission Webhooks

Intercept API requests before persistence.

**Types:**
- **Validating**: Accept or reject requests
- **Mutating**: Modify requests

#### Validating Webhook

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingWebhookConfiguration
metadata:
  name: pod-validator
webhooks:
- name: validate.pods.example.com
  clientConfig:
    service:
      name: validation-service
      namespace: default
      path: "/validate"
    caBundle: <base64-encoded-ca-cert>
  rules:
  - operations: ["CREATE", "UPDATE"]
    apiGroups: [""]
    apiVersions: ["v1"]
    resources: ["pods"]
  admissionReviewVersions: ["v1"]
  sideEffects: None
  timeoutSeconds: 5
  failurePolicy: Fail  # Fail or Ignore
```

#### Mutating Webhook (Add Labels)

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: MutatingWebhookConfiguration
metadata:
  name: pod-mutator
webhooks:
- name: mutate.pods.example.com
  clientConfig:
    service:
      name: mutation-service
      namespace: default
      path: "/mutate"
  rules:
  - operations: ["CREATE"]
    apiGroups: [""]
    apiVersions: ["v1"]
    resources: ["pods"]
  admissionReviewVersions: ["v1"]
  sideEffects: None
```

### 7. Advanced Scheduling

#### Node Affinity

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: with-node-affinity
spec:
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
        - matchExpressions:
          - key: node-type
            operator: In
            values:
            - highcpu
      preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 1
        preference:
          matchExpressions:
          - key: zone
            operator: In
            values:
            - us-east-1a
  containers:
  - name: app
    image: app:latest
```

#### Pod Affinity/Anti-Affinity

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: redis
spec:
  selector:
    matchLabels:
      app: redis
  replicas: 3
  template:
    metadata:
      labels:
        app: redis
    spec:
      affinity:
        # Co-locate with app pods
        podAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - web
            topologyKey: kubernetes.io/hostname
        
        # Spread redis pods across nodes
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - redis
            topologyKey: kubernetes.io/hostname
      containers:
      - name: redis
        image: redis:7
```

#### Taints and Tolerations

**Taint Node:**
```bash
kubectl taint nodes node1 key=value:NoSchedule
kubectl taint nodes node1 key=value:NoExecute
kubectl taint nodes node1 key=value:PreferNoSchedule

# Remove taint
kubectl taint nodes node1 key-
```

**Tolerate Taint:**
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: tolerant-pod
spec:
  tolerations:
  - key: "key"
    operator: "Equal"
    value: "value"
    effect: "NoSchedule"
  containers:
  - name: app
    image: app:latest
```

#### Priority Classes

```yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: high-priority
value: 1000000
globalDefault: false
description: "High priority for critical services"
---
apiVersion: v1
kind: Pod
metadata:
  name: critical-pod
spec:
  priorityClassName: high-priority
  containers:
  - name: app
    image: app:latest
```

### 8. Pod Disruption Budgets

Ensure availability during voluntary disruptions.

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: app-pdb
spec:
  minAvailable: 2  # or maxUnavailable: 1
  selector:
    matchLabels:
      app: myapp
```

## Hands-On Labs

### Lab 1: Custom Resources
See `labs/08-advanced-topics/lab1-crds.md`

**Objectives:**
- Create CRD
- Deploy custom resources
- Query and manage CRs

### Lab 2: KEDA Autoscaling
See `labs/08-advanced-topics/lab2-keda.md`

**Objectives:**
- Install KEDA
- Create ScaledObject with Prometheus
- Test scaling behavior

### Lab 3: VPA
See `labs/08-advanced-topics/lab3-vpa.md`

**Objectives:**
- Install VPA
- Create VPA resource
- Observe recommendations
- Test auto-updating

## Quick Reference

### CRD Commands

```bash
# List CRDs
kubectl get crds

# Describe CRD
kubectl describe crd applications.example.com

# Get custom resources
kubectl get applications

# Create custom resource
kubectl apply -f my-application.yaml
```

### KEDA Commands

```bash
# List ScaledObjects
kubectl get scaledobjects

# Describe ScaledObject
kubectl describe scaledobject prometheus-scaler

# View HPA created by KEDA
kubectl get hpa
```

### VPA Commands

```bash
# List VPAs
kubectl get vpa

# Describe VPA
kubectl describe vpa my-app-vpa

# View recommendations  
kubectl get vpa my-app-vpa -o jsonpath='{.status.recommendation}'
```

## Best Practices

1. **CRDs**: Version properly (v1alpha1, v1beta1, v1)
2. **Operators**: Implement proper error handling and status updates
3. **KEDA**: Start with conservative scaling parameters
4. **VPA**: Test in non-production first (can cause pod restarts)
5. **Karpenter**: Use consolidation to reduce costs
6. **Webhooks**: Always set timeoutSeconds and failurePolicy
7. **Scheduling**: Use soft constraints (preferred) when possible

## Additional Resources

- [Kubernetes API Concepts](https://kubernetes.io/docs/reference/using-api/api-concepts/)
- [Operator Pattern](https://kubernetes.io/docs/concepts/extend-kubernetes/operator/)
- [KEDA Documentation](https://keda.sh/)
- [VPA Documentation](https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler)
- [Karpenter Documentation](https://karpenter.sh/)

## Workshop Completion

Congratulations on completing all 8 modules! You now have comprehensive knowledge of:
- Kubernetes fundamentals and RBAC
- Networking with CNI, Ingress, and Network Policies
- Security with PSS, Vault, and Gatekeeper
- Observability with Prometheus, Loki, and distributed tracing
- Service mesh with Istio
- GitOps with ArgoCD and Flux
- Disaster recovery with Velero
- Advanced topics including CRDs, KEDA, VPA, and Karpenter

## Workshop Resources

- Sample manifests: `resources/08-advanced-topics/`
- Automation scripts: `scripts/08-advanced-topics/`
- Labs: `labs/08-advanced-topics/`
