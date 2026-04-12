# Lab 03: Multi-Environment Deployments

## Lab Overview

Implement multi-environment deployment strategies using GitOps with ArgoCD. Learn how to manage dev, staging, and production environments with Kustomize overlays, Helm values, and environment-specific configurations.

## Lab Objectives

- Design multi-environment Git repository structure
- Implement Kustomize overlays for environment-specific configs
- Use Helm with environment-specific values
- Configure environment promotion workflows
- Implement environment isolation and RBAC
- Manage secrets across environments
- Set up environment-specific sync policies

## Duration

120-150 minutes

## Prerequisites

- Completed Lab 01 and Lab 02
- Understanding of Kustomize and Helm
- Multiple namespaces or clusters for environments
- ArgoCD CLI configured

## Lab Architecture

```
┌────────────────────────────────────────────────────────┐
│        Multi-Environment GitOps Architecture           │
└────────────────────────────────────────────────────────┘

Git Repository Structure:
├── base/                    # Common resources
│   ├── deployment.yaml
│   ├── service.yaml
│   └── kustomization.yaml
├── overlays/
│   ├── dev/                 # Development overrides
│   │   ├── kustomization.yaml
│   │   ├── replicas.yaml
│   │   └── namespace.yaml
│   ├── staging/             # Staging overrides
│   │   ├── kustomization.yaml
│   │   ├── resources.yaml
│   │   └── ingress.yaml
│   └── production/          # Production overrides
│       ├── kustomization.yaml
│       ├── hpa.yaml
│       └── pdb.yaml

ArgoCD Applications:
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│   dev-app   │    │ staging-app │    │  prod-app   │
│  namespace: │    │  namespace: │    │  namespace: │
│     dev     │    │   staging   │    │ production  │
└──────┬──────┘    └──────┬──────┘    └──────┬──────┘
       │                  │                   │
       ▼                  ▼                   ▼
┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│ Dev Cluster │    │Staging Clstr│    │ Prod Cluster│
└─────────────┘    └─────────────┘    └─────────────┘

Promotion Flow:
dev (auto-sync) → staging (manual) → production (manual + approval)
```

## Exercise 1: Repository Structure Setup

### Step 1: Create Base Application

> **What:** Create Base Application.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
mkdir -p ~/gitops-multi-env/{base,overlays/{dev,staging,production}}
cd ~/gitops-multi-env

# Base deployment
cat <<EOF > base/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 1  # Overridden in each environment
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      containers:
      - name: app
        image: myapp:latest  # Tag overridden per environment
        ports:
        - containerPort: 8080
        env:
        - name: ENVIRONMENT
          value: "base"  # Overridden
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
EOF

# Base service
cat <<EOF > base/service.yaml
apiVersion: v1
kind: Service
metadata:
  name: myapp
spec:
  type: ClusterIP
  ports:
  - port: 80
    targetPort: 8080
  selector:
    app: myapp
EOF

# Base ConfigMap
cat <<EOF > base/configmap.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: myapp-config
data:
  app.properties: |
    server.port=8080
    logging.level=INFO
EOF

# Base kustomization
cat <<EOF > base/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
- deployment.yaml
- service.yaml
- configmap.yaml

commonLabels:
  app.kubernetes.io/name: myapp
  app.kubernetes.io/managed-by: argocd
EOF
```

### Step 2: Create Development Overlay

> **What:** Create Development Overlay.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# Development namespace
cat <<EOF > overlays/dev/namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: dev
  labels:
    environment: dev
EOF

# Development patches
cat <<EOF > overlays/dev/deployment-patch.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 2
  template:
    spec:
      containers:
      - name: app
        image: myapp:dev-latest
        env:
        - name: ENVIRONMENT
          value: "development"
        - name: LOG_LEVEL
          value: "DEBUG"
        resources:
          requests:
            cpu: 50m
            memory: 64Mi
          limits:
            cpu: 100m
            memory: 128Mi
EOF

# Development ConfigMap overlay
cat <<EOF > overlays/dev/configmap-patch.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: myapp-config
data:
  app.properties: |
    server.port=8080
    logging.level=DEBUG
    feature.flags.experimental=true
EOF

# Development kustomization
cat <<EOF > overlays/dev/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: dev

resources:
- ../../base
- namespace.yaml

patchesStrategicMerge:
- deployment-patch.yaml
- configmap-patch.yaml

commonLabels:
  environment: dev

images:
- name: myapp
  newName: myapp
  newTag: dev-latest

configMapGenerator:
- name: dev-env-vars
  literals:
  - RATE_LIMIT=1000
  - DEBUG_MODE=true
EOF
```

### Step 3: Create Staging Overlay

> **What:** Create Staging Overlay.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# Staging namespace
cat <<EOF > overlays/staging/namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: staging
  labels:
    environment: staging
EOF

# Staging patches
cat <<EOF > overlays/staging/deployment-patch.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 3
  template:
    spec:
      containers:
      - name: app
        image: myapp:v1.0.0  # Tagged release
        env:
        - name: ENVIRONMENT
          value: "staging"
        - name: LOG_LEVEL
          value: "INFO"
        resources:
          requests:
            cpu: 200m
            memory: 256Mi
          limits:
            cpu: 500m
            memory: 512Mi
EOF

# Staging Ingress
cat <<EOF > overlays/staging/ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: myapp
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-staging
spec:
  ingressClassName: nginx
  rules:
  - host: myapp-staging.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: myapp
            port:
              number: 80
  tls:
  - hosts:
    - myapp-staging.example.com
    secretName: myapp-staging-tls
EOF

# Staging kustomization
cat <<EOF > overlays/staging/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: staging

resources:
- ../../base
- namespace.yaml
- ingress.yaml

patchesStrategicMerge:
- deployment-patch.yaml

commonLabels:
  environment: staging

images:
- name: myapp
  newName: myapp
  newTag: v1.0.0

configMapGenerator:
- name: staging-env-vars
  literals:
  - RATE_LIMIT=5000
  - CACHE_ENABLED=true
EOF
```

### Step 4: Create Production Overlay

> **What:** Create Production Overlay.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# Production namespace
cat <<EOF > overlays/production/namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: production
  labels:
    environment: production
EOF

# Production deployment with high availability
cat <<EOF > overlays/production/deployment-patch.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 5
  strategy:
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  template:
    metadata:
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "9090"
    spec:
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - myapp
            topologyKey: kubernetes.io/hostname
      containers:
      - name: app
        image: myapp:v1.0.0
        env:
        - name: ENVIRONMENT
          value: "production"
        - name: LOG_LEVEL
          value: "WARN"
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
          limits:
            cpu: 1000m
            memory: 1Gi
        livenessProbe:
          httpGet:
            path: /health
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: 8080
          initialDelaySeconds: 10
          periodSeconds: 5
EOF

# Production HPA
cat <<EOF > overlays/production/hpa.yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: myapp
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: myapp
  minReplicas: 5
  maxReplicas: 20
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
EOF

# Production PDB
cat <<EOF > overlays/production/pdb.yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: myapp
spec:
  minAvailable: 3
  selector:
    matchLabels:
      app: myapp
EOF

# Production Ingress
cat <<EOF > overlays/production/ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: myapp
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/rate-limit: "100"
spec:
  ingressClassName: nginx
  rules:
  - host: myapp.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: myapp
            port:
              number: 80
  tls:
  - hosts:
    - myapp.example.com
    secretName: myapp-prod-tls
EOF

# Production kustomization
cat <<EOF > overlays/production/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: production

resources:
- ../../base
- namespace.yaml
- hpa.yaml
- pdb.yaml
- ingress.yaml

patchesStrategicMerge:
- deployment-patch.yaml

commonLabels:
  environment: production

commonAnnotations:
  monitoring: enabled
  backup: daily

images:
- name: myapp
  newName: myapp
  newTag: v1.0.0

replicas:
- name: myapp
  count: 5

configMapGenerator:
- name: prod-env-vars
  literals:
  - RATE_LIMIT=10000
  - CACHE_ENABLED=true
  - CACHE_TTL=3600
EOF

# Commit to Git
git add .
git commit -m "Multi-environment Kustomize structure"
git push
```

## Exercise 2: Create ArgoCD Applications for Each Environment

### Step 1: Development Application (Auto-Sync)

> **What:** Development Application (Auto-Sync).
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp-dev
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/gitops-multi-env.git
    targetRevision: main
    path: overlays/dev
  
  destination:
    server: https://kubernetes.default.svc
    namespace: dev
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
    
  # Development gets latest changes immediately
  info:
  - name: Environment
    value: Development
  - name: Auto-Sync
    value: Enabled
EOF
```

### Step 2: Staging Application (Manual Sync)

> **What:** Staging Application (Manual Sync).
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp-staging
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/gitops-multi-env.git
    targetRevision: release-staging  # Different branch
    path: overlays/staging
  
  destination:
    server: https://kubernetes.default.svc
    namespace: staging
  
  # Manual sync only
  syncPolicy:
    syncOptions:
    - CreateNamespace=true
    retry:
      limit: 2
  
  info:
  - name: Environment
    value: Staging
  - name: Auto-Sync
    value: Disabled - Manual Promotion
EOF
```

### Step 3: Production Application (Manual Sync with Sync Window)

> **What:** Production Application (Manual Sync with Sync Window).
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp-production
  namespace: argocd
  annotations:
    notifications.argoproj.io/subscribe.on-deployed.slack: prod-deployments
spec:
  project: production  # Separate project with restrictions
  
  source:
    repoURL: https://github.com/yourorg/gitops-multi-env.git
    targetRevision: release-production  # Production release branch
    path: overlays/production
  
  destination:
    server: https://kubernetes.default.svc
    namespace: production
  
  # No automated sync - manual only during maintenance windows
  syncPolicy:
    syncOptions:
    - CreateNamespace=true
    - ApplyOutOfSyncOnly=true
    retry:
      limit: 1
  
  info:
  - name: Environment
    value: Production
  - name: Auto-Sync
    value: Disabled - Maintenance Window Only
  - name: Approvers
    value: ops-team@example.com
EOF
```

## Exercise 3: Helm-Based Multi-Environment Setup

### Step 1: Create Helm Chart Structure

> **What:** Create Helm Chart Structure.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
mkdir -p ~/gitops-helm-multi-env/{chart,environments}
cd ~/gitops-helm-multi-env

# Create Helm chart
helm create chart/myapp

# Modify values.yaml
cat <<EOF > chart/myapp/values.yaml
replicaCount: 1

image:
  repository: myapp
  tag: latest
  pullPolicy: IfNotPresent

service:
  type: ClusterIP
  port: 80

ingress:
  enabled: false
  className: nginx
  annotations: {}
  hosts: []
  tls: []

resources:
  requests:
    cpu: 100m
    memory: 128Mi
  limits:
    cpu: 200m
    memory: 256Mi

autoscaling:
  enabled: false
  minReplicas: 1
  maxReplicas: 10

env: {}
configMap: {}
EOF
```

### Step 2: Create Environment-Specific Values

> **What:** Create Environment-Specific Values.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# Development values
cat <<EOF > environments/dev-values.yaml
replicaCount: 2

image:
  repository: myapp
  tag: dev-latest
  pullPolicy: Always

env:
  ENVIRONMENT: development
  LOG_LEVEL: DEBUG
  DEBUG_MODE: "true"

resources:
  requests:
    cpu: 50m
    memory: 64Mi
  limits:
    cpu: 100m
    memory: 128Mi

ingress:
  enabled: true
  className: nginx
  hosts:
  - host: myapp-dev.example.com
    paths:
    - path: /
      pathType: Prefix

configMap:
  app.properties: |
    feature.flags.experimental=true
    database.pool.size=5
EOF

# Staging values
cat <<EOF > environments/staging-values.yaml
replicaCount: 3

image:
  repository: myapp
  tag: v1.0.0

env:
  ENVIRONMENT: staging
  LOG_LEVEL: INFO

resources:
  requests:
    cpu: 200m
    memory: 256Mi
  limits:
    cpu: 500m
    memory: 512Mi

ingress:
  enabled: true
  className: nginx
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-staging
  hosts:
  - host: myapp-staging.example.com
    paths:
    - path: /
      pathType: Prefix
  tls:
  - secretName: myapp-staging-tls
    hosts:
    - myapp-staging.example.com

configMap:
  app.properties: |
    database.pool.size=10
    cache.enabled=true
    cache.ttl=1800
EOF

# Production values
cat <<EOF > environments/production-values.yaml
replicaCount: 5

image:
  repository: myapp
  tag: v1.0.0

env:
  ENVIRONMENT: production
  LOG_LEVEL: WARN

resources:
  requests:
    cpu: 500m
    memory: 512Mi
  limits:
    cpu: 1000m
    memory: 1Gi

autoscaling:
  enabled: true
  minReplicas: 5
  maxReplicas: 20
  targetCPUUtilizationPercentage: 70

podDisruptionBudget:
  enabled: true
  minAvailable: 3

ingress:
  enabled: true
  className: nginx
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/rate-limit: "100"
  hosts:
  - host: myapp.example.com
    paths:
    - path: /
      pathType: Prefix
  tls:
  - secretName: myapp-prod-tls
    hosts:
    - myapp.example.com

configMap:
  app.properties: |
    database.pool.size=50
    cache.enabled=true
    cache.ttl=3600
    metrics.enabled=true

affinity:
  podAntiAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
    - labelSelector:
        matchExpressions:
        - key: app.kubernetes.io/name
          operator: In
          values:
          - myapp
      topologyKey: kubernetes.io/hostname
EOF

git add .
git commit -m "Helm multi-environment setup"
git push
```

### Step 3: Create ArgoCD Applications for Helm

> **What:** Create ArgoCD Applications for Helm.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# Dev Helm application
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp-helm-dev
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/gitops-helm-multi-env.git
    targetRevision: main
    path: chart/myapp
    helm:
      releaseName: myapp
      valueFiles:
      - ../../environments/dev-values.yaml
      parameters:
      - name: image.tag
        value: dev-latest
  
  destination:
    server: https://kubernetes.default.svc
    namespace: dev
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
EOF

# Production Helm application
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp-helm-production
  namespace: argocd
spec:
  project: production
  
  source:
    repoURL: https://github.com/yourorg/gitops-helm-multi-env.git
    targetRevision: v1.0.0  # Tagged release
    path: chart/myapp
    helm:
      releaseName: myapp
      valueFiles:
      - ../../environments/production-values.yaml
      parameters:
      - name: image.tag
        value: v1.0.0
  
  destination:
    server: https://kubernetes.default.svc
    namespace: production
  
  # Manual sync only
  syncPolicy:
    syncOptions:
    - CreateNamespace=true
EOF
```

## Exercise 4: Environment Promotion Workflow

### Step 1: Promote from Dev to Staging

> **What:** Promote from Dev to Staging.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# Tag dev build when ready for staging
IMAGE_TAG="v1.0.0-rc1"

# Update staging values
sed -i "s/tag: .*/tag: $IMAGE_TAG/" environments/staging-values.yaml

git add environments/staging-values.yaml
git commit -m "Promote $IMAGE_TAG to staging"
git push origin main:release-staging

# Manually trigger sync
argocd app sync myapp-staging
argocd app wait myapp-staging --health
```

### Step 2: Promote from Staging to Production

> **What:** Promote from Staging to Production.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# After staging validation, promote to production
RELEASE_TAG="v1.0.0"

# Update production values
 -i "s/tag: .*/tag: $RELEASE_TAG/" environments/production-values.yaml

# Create production release branch
git checkout -b release-production
git add environments/production-values.yaml
git commit -m "Release $RELEASE_TAG to production"
git tag -a $RELEASE_TAG -m "Production release $RELEASE_TAG"
git push origin release-production
git push origin $RELEASE_TAG

# Sync production (during maintenance window)
argocd app sync myapp-production
argocd app wait myapp-production --health
```

## Exercise 5: Environment Isolation and RBAC

### Step 1: Create Environment-Specific Projects

> **What:** Create Environment-Specific Projects.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
# Development project - permissive
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: development
  namespace: argocd
spec:
  description: Development environment
  
  sourceRepos:
  - '*'
  
  destinations:
  - namespace: 'dev-*'
    server: https://kubernetes.default.svc
  - namespace: development
    server: https://kubernetes.default.svc
  
  namespaceResourceWhitelist:
  - group: '*'
    kind: '*'
  
  syncWindows:
  - kind: allow
    schedule: '* * * * *'  # Always allowed
    duration: 24h
EOF

# Production project - strict
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: production
  namespace: argocd
spec:
  description: Production environment with strict controls
  
  sourceRepos:
  - 'https://github.com/yourorg/gitops-multi-env.git'
  - 'https://github.com/yourorg/gitops-helm-multi-env.git'
  
  destinations:
  - namespace: production
    server: https://kubernetes.default.svc
  
  clusterResourceWhitelist:
  - group: ''
    kind: Namespace
  
  namespaceResourceWhitelist:
  - group: 'apps'
    kind: Deployment
  - group: 'apps'
    kind: StatefulSet
  - group: ''
    kind: Service
  - group: ''
    kind: ConfigMap
  - group: ''
    kind: Secret
  - group: 'networking.k8s.io'
    kind: Ingress
  - group: 'autoscaling'
    kind: HorizontalPodAutoscaler
  - group: 'policy'
    kind: PodDisruptionBudget
  
  # Deny dangerous resources
  namespaceResourceBlacklist:
  - group: ''
    kind: ResourceQuota
  - group: ''
    kind: LimitRange
  
  # Maintenance window: Sunday 2-4 AM
  syncWindows:
  - kind: deny
    schedule: '* * * * 1-6'  # Deny Mon-Sat
    duration: 24h
    applications:
    - '*'
  - kind: allow
    schedule: '0 2 * * 0'  # Allow Sunday 2 AM
    duration: 2h
    manualSync: true
EOF
```

### Step 2: Configure Environment-Specific RBAC

> **What:** Configure Environment-Specific RBAC.
> **Why:** This creates base manifests and overlays before you promote changes across environments.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-rbac-cm
  namespace: argocd
data:
  policy.csv: |
    # Default deny
    p, role:none, *, *, */*, deny
    
    # Developers - full access to dev, read-only to staging
    p, role:developer, applications, *, development/*, allow
    p, role:developer, applications, get, staging/*, allow
    p, role:developer, applications, sync, development/*, allow
    g, developers, role:developer
    
    # QA Team - full access to staging
    p, role:qa, applications, *, staging/*, allow
    p, role:qa, applications, sync, staging/*, allow
    g, qa-team, role:qa
    
    # Ops Team - full access to production
    p, role:ops, applications, *, production/*, allow
    p, role:ops, applications, sync, production/*, allow
    p, role:ops, projects, get, production, allow
    g, ops-team, role:ops
    
    # Read-only access for all
    p, role:readonly, applications, get, */*, allow
    p, role:readonly, repositories, get, *, allow
    g, everyone, role:readonly
EOF
```

## Validation

### Verify Multi-Environment Setup

```bash
# List all applications
argocd app list

# Check each environment
argocd app get myapp-dev
argocd app get myapp-staging
argocd app get myapp-production

# Verify namespace isolation
kubectl get pods -n dev
kubectl get pods -n staging
kubectl get pods -n production

# Compare configurations
kubectl get deployment myapp -n dev -o yaml > /tmp/dev-deployment.yaml
kubectl get deployment myapp -n production -o yaml > /tmp/prod-deployment.yaml
diff /tmp/dev-deployment.yaml /tmp/prod-deployment.yaml
```

## Key Learnings

1. **Environment isolation** - Separate namespaces and projects
2. **Kustomize overlays** - Environment-specific patches
3. **Helm values** - Parameterized deployments
4. **Promotion workflows** - Controlled release process
5. **RBAC** - Role-based environment access
6. **Sync windows** - Maintenance window enforcement
7. **Git branching** - Environment-specific branches

## References

- [Kustomize Documentation](https://kustomize.io/)
- [Helm Best Practices](https://helm.sh/docs/chart_best_practices/)
- [ArgoCD Multi-Tenancy](https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/#projects)
