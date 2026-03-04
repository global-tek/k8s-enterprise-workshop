# Project 03: GitOps at Scale - Enterprise Multi-Cluster Management

## Project Overview

Implement enterprise-scale GitOps for managing hundreds of applications across multiple Kubernetes clusters with centralized control, policy governance, disaster recovery, and compliance automation. This project demonstrates production patterns for large-scale GitOps deployments.

## Project Objectives

- Deploy multi-cluster ArgoCD with cluster sharding
- Implement ApplicationSet for scalable app management
- Configure automated cluster provisioning and onboarding
- Set up centralized policy management with Kyverno/OPA
- Implement GitOps-based DR and cluster migration
- Configure cost optimization and resource governance
- Set up compliance automation and audit trails
- Implement secret propagation across clusters

## Technologies Used

- **ArgoCD 2.9**: Multi-cluster GitOps
- **ArgoCD ApplicationSet**: Large-scale app deployment
- **Cluster API (CAPI)**: Cluster lifecycle management
- **Kyverno**: Policy management and generation
- **External Secrets Operator**: Secret sync
- **Crossplane**: Infrastructure as Code
- **Prometheus/Thanos**: Multi-cluster monitoring
- **Velero**: Cross-cluster backup/restore

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│        Enterprise Multi-Cluster GitOps Architecture        │
└────────────────────────────────────────────────────────────┘

Management Cluster:
┌──────────────────────────────────────────────────────────┐
│  ArgoCD Control Plane (Sharded)                          │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐        │
│  │Application │  │Application │  │Application │        │
│  │Controller-0│  │Controller-1│  │Controller-2│        │
│  │(Shard 0)   │  │(Shard 1)   │  │(Shard 2)   │        │
│  └─────┬──────┘  └─────┬──────┘  └─────┬──────┘        │
│        │                │                │               │
│        ▼                ▼                ▼               │
│  ┌──────────────────────────────────────────────┐       │
│  │     ApplicationSet Controller                │       │
│  │  - Cluster Generator                         │       │
│  │  - Git Generator                             │       │
│  │  - Matrix Generator                          │       │
│  └──────────┬───────────────────────────────────┘       │
│             │                                            │
│             ▼                                            │
│  ┌──────────────────────────────────────────────┐       │
│  │   Policy & Governance Layer                  │       │
│  │   - Kyverno (Policy Engine)                  │       │
│  │   - OPA (Complex Policies)                   │       │
│  │   - Audit Logs                               │       │
│  └──────────────────────────────────────────────┘       │
└──────────────────┬───────────────────────────────────────┘
                   │
      ┌────────────┼────────────┐
      │            │            │
      ▼            ▼            ▼
┌──────────┐ ┌──────────┐ ┌──────────┐
│ Cluster  │ │ Cluster  │ │ Cluster  │
│ US-EAST  │ │ US-WEST  │ │ EU-WEST  │
│ (Prod)   │ │ (Prod)   │ │ (Prod)   │
└────┬─────┘ └────┬─────┘ └────┬─────┘
     │            │            │
     ▼            ▼            ▼
┌──────────┐ ┌──────────┐ ┌──────────┐
│Namespaces│ │Namespaces│ │Namespaces│
│ ~100 apps│ │ ~100 apps│ │ ~100 apps│
└──────────┘ └──────────┘ └──────────┘

Scale Metrics:
- 10+ Kubernetes clusters
- 300+ Applications
- 50+ Development teams
- 1000+ Deployments/day
```

## Duration

12-15 hours

## Project Structure

```
projects/06-gitops/project-03-gitops-at-scale/
├── README.md
├── management-cluster/
│   ├── argocd/
│   │   ├── ha-installation.yaml
│   │   ├── sharding-config.yaml
│   │   └── cluster-credentials.yaml
│   ├── applicationsets/
│   │   ├── platform-apps.yaml
│   │   ├── tenant-apps.yaml
│   │   └── generators/
│   ├── cluster-api/
│   │   ├── cluster-templates/
│   │   └── cluster-provisioning.yaml
│   └── policies/
│       ├── kyverno/
│       └── opa/
├── clusters/
│   ├── production/
│   │   ├── us-east-1/
│   │   ├── us-west-2/
│   │   └── eu-west-1/
│   ├── staging/
│   │   └── shared/
│   └── development/
│       └── shared/
├── apps/
│   ├── catalog/
│   │   ├── platform/
│   │   │   ├── ingress-nginx/
│   │   │   ├── cert-manager/
│   │   │   └── external-secrets/
│   │   └── business/
│   │       ├── team-a/
│   │       └── team-b/
│   └── templates/
│       ├── app-template.yaml
│       └── appset-template.yaml
├── automation/
│   ├── cluster-onboarding/
│   │   └── onboard-cluster.sh
│   ├── app-migration/
│   │   └── migrate-apps.sh
│   └── cost-optimization/
│       └── right-sizing.yaml
└── docs/
    ├── scale-considerations.md
    ├── disaster-recovery.md
    └── operations-runbook.md
```

## Implementation Steps

### Phase 1: Management Cluster Setup (3 hours)

#### Step 1: Deploy Sharded ArgoCD

```bash
# Install ArgoCD with sharding for scale
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: ArgoCD
metadata:
  name: argocd
  namespace: argocd
spec:
  # High Availability with Sharding
  controller:
    # Enable sharding for handling 300+ applications
    sharding:
      enabled: true
      replicas: 5  # 5 shards = 60 apps per shard
    
    # Resource allocation per shard
    resources:
      limits:
        cpu: 4000m
        memory: 8Gi
      requests:
        cpu: 2000m
        memory: 4Gi
    
    # Environment for sharding
    env:
    - name: ARGOCD_APPLICATION_CONTROLLER_SHARD_NUMBER
      valueFrom:
        fieldRef:
          fieldPath: metadata.annotations['controller.argocd.argoproj.io/shard-number']
    - name: ARGOCD_CONTROLLER_REPLICAS
      value: "5"
    
    # Performance tuning
    - name: ARGOCD_RECONCILIATION_TIMEOUT
      value: "180s"
    - name: ARGOCD_REPO_SERVER_TIMEOUT_SECONDS
      value: "180"
    
    # Status processors for scale
    processors:
      status: 40
      operation: 20
  
  # Repo server scaling
  repo:
    replicas: 5
    resources:
      limits:
        cpu: 2000m
        memory: 4Gi
      requests:
        cpu: 1000m
        memory: 2Gi
    
    # Cache optimization
    env:
    - name: ARGOCD_EXEC_TIMEOUT
      value: "180s"
    - name: ARGOCD_GIT_ATTEMPTS_COUNT
      value: "3"
  
  # API server scaling
  server:
    replicas: 3
    autoscale:
      enabled: true
      minReplicas: 3
      maxReplicas: 10
      targetCPUUtilizationPercentage: 70
    
    resources:
      limits:
        cpu: 1000m
        memory: 1Gi
      requests:
        cpu: 500m
        memory: 512Mi
  
  # Redis HA for caching
  redis:
    resources:
      limits:
        cpu: 500m
        memory: 1Gi
      requests:
        cpu: 250m
        memory: 512Mi
  
  ha:
    enabled: true
    redisProxyImage: haproxy
    redisProxyVersion: "2.6.2"
  
  # ApplicationSet controller
  applicationSet:
    replicas: 2
    resources:
      limits:
        cpu: 1000m
        memory: 1Gi
      requests:
        cpu: 500m
        memory: 512Mi
EOF
```

#### Step 2: Configure Cluster Registration Automation

```bash
cat <<'EOF' > register-cluster.sh
#!/bin/bash

set -euo pipefail

CLUSTER_NAME=$1
CLUSTER_CONTEXT=$2
ENVIRONMENT=${3:-production}
REGION=${4:-us-east-1}

if [ -z "$CLUSTER_NAME" ] || [ -z "$CLUSTER_CONTEXT" ]; then
  echo "Usage: $0 <cluster-name> <cluster-context> [environment] [region]"
  exit 1
fi

echo "Registering cluster: $CLUSTER_NAME ($ENVIRONMENT - $REGION)"

# Add cluster to ArgoCD
argocd cluster add "$CLUSTER_CONTEXT" \
  --name "$CLUSTER_NAME" \
  --upsert \
  --label environment="$ENVIRONMENT" \
  --label region="$REGION" \
  --label managed-by=argocd \
  --annotation cost-center=platform-team

# Create cluster secret with additional metadata
kubectl patch secret -n argocd \
  "cluster-$CLUSTER_NAME" \
  --type merge \
  -p "{
    \"metadata\": {
      \"labels\": {
        \"environment\": \"$ENVIRONMENT\",
        \"region\": \"$REGION\",
        \"argocd.argoproj.io/secret-type\": \"cluster\"
      }
    }
  }"

echo "✓ Cluster $CLUSTER_NAME registered successfully"

# Deploy base platform applications
cat <<YAML | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: ${CLUSTER_NAME}-platform
  namespace: argocd
spec:
  generators:
  - list:
      elements:
      - name: ingress-nginx
        namespace: ingress-nginx
      - name: cert-manager
        namespace: cert-manager
      - name: external-secrets
        namespace: external-secrets
  template:
    metadata:
      name: '${CLUSTER_NAME}-{{name}}'
    spec:
      project: platform
      source:
        repoURL: https://github.com/yourorg/platform-apps.git
        targetRevision: main
        path: '{{name}}'
      destination:
        name: ${CLUSTER_NAME}
        namespace: '{{namespace}}'
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
        syncOptions:
        - CreateNamespace=true
YAML

echo "✓ Platform ApplicationSet created for $CLUSTER_NAME"
EOF

chmod +x register-cluster.sh
```

### Phase 2: ApplicationSet for Scale (3 hours)

#### Step 3: Create Cluster Generator ApplicationSet

```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: cluster-addons
  namespace: argocd
spec:
  generators:
  # Cluster generator - discovers all registered clusters
  - clusters:
      selector:
        matchLabels:
          managed-by: argocd
      values:
        # Additional values from cluster secret
        revision: '{{metadata.annotations.git-revision}}'
        clusterName: '{{name}}'
  
  template:
    metadata:
      name: '{{name}}-addons'
      labels:
        cluster: '{{name}}'
        environment: '{{metadata.labels.environment}}'
    spec:
      project: platform
      
      source:
        repoURL: https://github.com/yourorg/cluster-addons.git
        targetRevision: '{{values.revision}}'
        path: 'addons/{{metadata.labels.environment}}'
      
      destination:
        name: '{{name}}'
        namespace: kube-system
      
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
        syncOptions:
        - CreateNamespace=true
        retry:
          limit: 5
          backoff:
            duration: 5s
            factor: 2
            maxDuration: 3m
---
# Git generator - for app catalog
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: app-catalog
  namespace: argocd
spec:
  generators:
  - git:
      repoURL: https://github.com/yourorg/app-catalog.git
      revision: HEAD
      directories:
      - path: apps/*/*
  
  template:
    metadata:
      name: '{{path[1]}}-{{path.basename}}'
      labels:
        team: '{{path[1]}}'
        app: '{{path.basename}}'
    spec:
      project: '{{path[1]}}'
      source:
        repoURL: https://github.com/yourorg/app-catalog.git
        targetRevision: HEAD
        path: '{{path}}'
      destination:
        server: https://kubernetes.default.svc
        namespace: '{{path[1]}}-production'
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
EOF
```

#### Step 4: Create Matrix Generator for Multi-Cluster Multi-Environment

```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: multi-cluster-apps
  namespace: argocd
spec:
  generators:
  # Matrix generator - combine clusters × apps
  - matrix:
      generators:
      # First dimension: Clusters
      - clusters:
          selector:
            matchLabels:
              environment: production
          values:
            clusterName: '{{name}}'
            environment: '{{metadata.labels.environment}}'
            region: '{{metadata.labels.region}}'
      
      # Second dimension: Git repositories
      - git:
          repoURL: https://github.com/yourorg/microservices.git
          revision: HEAD
          directories:
          - path: services/*
  
  template:
    metadata:
      name: '{{values.clusterName}}-{{path.basename}}'
      labels:
        cluster: '{{values.clusterName}}'
        service: '{{path.basename}}'
        region: '{{values.region}}'
    spec:
      project: microservices
      
      source:
        repoURL: https://github.com/yourorg/microservices.git
        targetRevision: HEAD
        path: '{{path}}'
        # Use Helm with values per region
        helm:
          valueFiles:
          - values.yaml
          - values-{{values.region}}.yaml
          parameters:
          - name: image.tag
            value: '{{metadata.annotations.image-tag}}'
          - name: replicaCount
            value: '{{metadata.annotations.replica-count}}'
      
      destination:
        name: '{{values.clusterName}}'
        namespace: microservices
      
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
        syncOptions:
        - CreateNamespace=true
---
# Pull Request Generator - for preview environments
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: pr-preview
  namespace: argocd
spec:
  generators:
  - pullRequest:
      github:
        owner: yourorg
        repo: app-catalog
        tokenRef:
          secretName: github-token
          key: token
      requeueAfterSeconds: 60
  
  template:
    metadata:
      name: 'pr-{{number}}-{{branch}}'
      annotations:
        pr-number: '{{number}}'
        pr-title: '{{title}}'
    spec:
      project: preview
      source:
        repoURL: https://github.com/yourorg/app-catalog.git
        targetRevision: '{{head_sha}}'
        path: apps/demo-app
      destination:
        server: https://kubernetes.default.svc
        namespace: 'preview-pr-{{number}}'
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
        syncOptions:
        - CreateNamespace=true
EOF
```

### Phase 3: Policy and Governance (2 hours)

#### Step 5: Deploy Kyverno for Policy Management

```bash
# Install Kyverno
helm repo add kyverno https://kyverno.github.io/kyverno/
helm repo update

helm install kyverno kyverno/kyverno \
  --namespace kyverno \
  --create-namespace \
  --set replicaCount=3

# Create cluster-wide policy
cat <<EOF | kubectl apply -f -
# Require resource limits/requests
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: require-resources
  annotations:
    policies.kyverno.io/title: Require Resource Limits
    policies.kyverno.io/category: Best Practices
    policies.kyverno.io/severity: medium
spec:
  validationFailureAction: enforce
  background: true
  rules:
  - name: validate-resources
    match:
      any:
      - resources:
          kinds:
          - Deployment
          - StatefulSet
    validate:
      message: "CPU and memory resource requests and limits are required."
      pattern:
        spec:
          template:
            spec:
              containers:
              - resources:
                  requests:
                    memory: "?*"
                    cpu: "?*"
                  limits:
                    memory: "?*"
                    cpu: "?*"
---
# Auto-generate NetworkPolicy
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: add-networkpolicy
spec:
  background: true
  rules:
  - name: default-deny
    match:
      any:
      - resources:
          kinds:
          - Namespace
    generate:
      apiVersion: networking.k8s.io/v1
      kind: NetworkPolicy
      name: default-deny
      namespace: "{{request.object.metadata.name}}"
      synchronize: true
      data:
        spec:
          podSelector: {}
          policyTypes:
          - Ingress
          - Egress
---
# Propagate secrets across clusters
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: sync-secrets
spec:
  generateExistingOnPolicyUpdate: true
  rules:
  - name: sync-regcred
    match:
      any:
      - resources:
          kinds:
          - Namespace
    generate:
      apiVersion: v1
      kind: Secret
      name: regcred
      namespace: "{{request.object.metadata.name}}"
      synchronize: true
      clone:
        namespace: default
        name: regcred
EOF
```

### Phase 4: Disaster Recovery and Migration (2 hours)

#### Step 6: Configure Cross-Cluster Backup

```bash
# Install Velero on each cluster
for cluster in us-east-1 us-west-2 eu-west-1; do
  kubectl config use-context $cluster
  
  velero install \
    --provider aws \
    --plugins velero/velero-plugin-for-aws:v1.8.0 \
    --bucket "argocd-backups-$cluster" \
    --backup-location-config region=$cluster \
    --snapshot-location-config region=$cluster \
    --secret-file ./credentials-velero
done

# Create scheduled backups for ArgoCD state
cat <<EOF | kubectl apply -f -
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: argocd-hourly
  namespace: velero
spec:
  schedule: "0 * * * *"
  template:
    includedNamespaces:
    - argocd
    includedResources:
    - applications
    - appprojects
    - secrets
    - configmaps
    storageLocation: default
    ttl: 168h0m0s  # 7 days
---
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: all-apps-daily
  namespace: velero
spec:
  schedule: "0 2 * * *"
  template:
    labelSelector:
      matchLabels:
        managed-by: argocd
    includedNamespaces:
    - "*"
    ttl: 720h0m0s  # 30 days
EOF
```

#### Step 7: Create Cluster Migration Tool

```bash
cat <<'EOF' > migrate-apps.sh
#!/bin/bash

set -euo pipefail

SOURCE_CLUSTER=$1
TARGET_CLUSTER=$2
NAMESPACE=${3:-"*"}

echo "Migrating applications from $SOURCE_CLUSTER to $TARGET_CLUSTER"

# Get all applications in source cluster
apps=$(argocd app list --cluster "$SOURCE_CLUSTER" -o name)

for app in $apps; do
  if [ "$NAMESPACE" != "*" ]; then
    app_ns=$(argocd app get "$app" -o json | jq -r '.spec.destination.namespace')
    if [ "$app_ns" != "$NAMESPACE" ]; then
      continue
    fi
  fi
  
  echo "Migrating: $app"
  
  # Update application destination
  argocd app set "$app" \
    --dest-name "$TARGET_CLUSTER" \
    --sync-option CreateNamespace=true
  
  # Trigger sync
  argocd app sync "$app" --async
  
  echo "✓ $app migrated and syncing to $TARGET_CLUSTER"
done

echo "Migration initiated for all applications"
echo "Monitor progress with: argocd app list --cluster $TARGET_CLUSTER"
EOF

chmod +x migrate-apps.sh
```

### Phase 5: Cost Optimization (2 hours)

#### Step 8: Implement Resource Right-Sizing

```bash
cat <<EOF | kubectl apply -f -
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: cost-optimization
spec:
  background: true
  rules:
  # Limit dev environment resources
  - name: limit-dev-resources
    match:
      any:
      - resources:
          kinds:
          - Deployment
          namespaces:
          - "dev-*"
    validate:
      message: "Dev deployments limited to 1 CPU and 2Gi memory"
      pattern:
        spec:
          template:
            spec:
              containers:
              - resources:
                  limits:
                    cpu: "<=1"
                    memory: "<=2Gi"
  
  # Ensure HPA for production
  - name: require-hpa-production
    match:
      any:
      - resources:
          kinds:
          - Deployment
          namespaces:
          - "prod-*"
    generate:
      apiVersion: autoscaling/v2
      kind: HorizontalPodAutoscaler
      name: "{{request.object.metadata.name}}"
      namespace: "{{request.object.metadata.namespace}}"
      synchronize: true
      data:
        spec:
          scaleTargetRef:
            apiVersion: apps/v1
            kind: Deployment
            name: "{{request.object.metadata.name}}"
          minReplicas: 2
          maxReplicas: 10
          metrics:
          - type: Resource
            resource:
              name: cpu
              target:
                type: Utilization
                averageUtilization: 70
EOF

# Cost monitoring dashboard
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: cost-dashboard
  namespace: monitoring
data:
  dashboard.json: |
    {
      "title": "GitOps Cost Optimization",
      "panels": [
        {
          "title": "Cost by Cluster",
          "targets": [{
            "expr": "sum(rate(container_cpu_usage_seconds_total[5m])) by (cluster) * 730 * 0.0416"
          }]
        },
        {
          "title": "Over-Provisioned Resources",
          "targets": [{
            "expr": "(kube_pod_container_resource_requests - kube_pod_container_resource_usage) / kube_pod_container_resource_requests"
          }]
        },
        {
          "title": "Unused Persistent Volumes",
          "targets": [{
            "expr": "kube_persistentvolume_status_phase{phase=\"Available\"} == 1"
          }]
        }
      ]
    }
EOF
```

## Validation

### Scale Test

```bash
# Register 10 clusters
for i in {1..10}; do
  ./register-cluster.sh "cluster-$i" "context-$i" production "us-east-$i"
done

# Deploy 300 applications
argocd app list | wc -l

# Check shard distribution
for i in {0..4}; do
  echo "Shard $i:"
  kubectl logs -n argocd argocd-application-controller-$i --tail=1 | grep "apps"
done

# Performance metrics
argocd app list --output json | jq '.[] | {name:.metadata.name, sync:.status.sync.status, health:.status.health.status}' | head -50
```

### Disaster Recovery Test

```bash
# Simulate cluster failure
kubectl config use-context us-east-1
kubectl delete namespace production --force

# Restore from backup
velero restore create --from-backup all-apps-daily-20240228

# Migrate to another cluster
./migrate-apps.sh us-east-1 us-west-2

# Verify migration
argocd app list --cluster us-west-2
```

## Key Learnings

1. **Sharding** - Controller sharding for 300+ apps
2. **ApplicationSet** - Generators for scale automation
3. **Policy governance** - Centralized Kyverno policies
4. **Multi-cluster DR** - Velero cross-cluster backup
5. **Cost optimization** - Resource right-sizing automation
6. **Cluster automation** - Self-service onboarding
7. **Observability at scale** - Multi-cluster monitoring

## References

- [ArgoCD at Scale](https://argo-cd.readthedocs.io/en/stable/operator-manual/high_availability/)
- [ApplicationSet Documentation](https://argocd-applicationset.readthedocs.io/)
- [Kyverno Policies](https://kyverno.io/policies/)
