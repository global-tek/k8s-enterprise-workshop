# Module 06: GitOps

## Overview

This module covers GitOps principles and practices using ArgoCD and Flux. You'll learn how to implement declarative, Git-based continuous delivery, manage multi-environment deployments, and automate application lifecycle management in Kubernetes.

## Learning Objectives

By the end of this module, you will be able to:

- Understand GitOps principles and benefits
- Install and configure ArgoCD
- Deploy applications using ArgoCD Applications
- Implement multi-environment strategies with ApplicationSets
- Use Flux for GitOps workflows
- Manage Helm charts and Kustomize with GitOps
- Implement progressive delivery patterns
- Troubleshoot GitOps deployments

## Prerequisites

- Completed Module 01 (Foundation)
- Git fundamentals and workflows
- Understanding of Kubernetes manifests
- Familiarity with Helm and Kustomize (recommended)

## Module Content

### 1. GitOps Principles

**Core Concepts:**
1. **Declarative**: System state described declaratively
2. **Versioned**: Desired state stored in Git
3. **Automated**: Changes automatically applied
4. **Continuously Reconciled**: System converges to desired state

**Benefits:**
- **Audit Trail**: Git history as change log
- **Rollback**: Easy with Git revert
- **Disaster Recovery**: Cluster state in Git
- **Collaboration**: Pull requests for changes
- **Security**: Git as single source of truth

**Workflow:**
```
┌──────────┐         ┌─────────┐         ┌────────────┐
│   Dev    │ ─push─> │   Git   │ <─pull─ │  ArgoCD/   │
│          │         │  Repo   │         │   Flux     │
└──────────┘         └─────────┘         └──────┬─────┘
                                                 │
                                                 │ apply
                                                 ▼
                                         ┌───────────────┐
                                         │  Kubernetes   │
                                         │   Cluster     │
                                         └───────────────┘
```

### 2. ArgoCD

Declarative GitOps continuous delivery tool.

#### Installation

```bash
# Create namespace
kubectl create namespace argocd

# Install ArgoCD
kubectl apply -n argocd -f \
  https://raw.githubusercontent.com/argoproj/argo-cd/v2.9.3/manifests/install.yaml

# Wait for pods
kubectl wait --for=condition=Ready pods --all -n argocd --timeout=300s

# Get initial admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d

# Port-forward to UI
kubectl port-forward svc/argocd-server -n argocd 8080:443

# Access UI: https://localhost:8080
# Username: admin
# Password: (from above command)
```

#### ArgoCD CLI

```bash
# Install CLI
brew install argocd

# Login
argocd login localhost:8080

# Change password
argocd account update-password

# List applications
argocd app list
```

### 3. ArgoCD Applications

#### Basic Application

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: sample-app
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/example/myapp
    targetRevision: main
    path: kubernetes/production
  
  destination:
    server: https://kubernetes.default.svc
    namespace: production
  
  syncPolicy:
    automated:
      prune: true      # Delete resources not in Git
      selfHeal: true   # Sync when cluster state drifts
      allowEmpty: false
    syncOptions:
    - CreateNamespace=true
    retry:
      limit: 5
      backoff:
        duration: 5s
        factor: 2
        maxDuration: 3m
```

#### Helm Application

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: nginx-helm
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://charts.bitnami.com/bitnami
    chart: nginx
    targetRevision: 15.4.0
    helm:
      parameters:
      - name: replicaCount
        value: "3"
      - name: service.type
        value: LoadBalancer
      values: |
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
  
  destination:
    server: https://kubernetes.default.svc
    namespace: web
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
```

#### Kustomize Application

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: kustomize-app
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/example/myapp
    targetRevision: main
    path: overlays/production
    kustomize:
      namePrefix: prod-
      commonLabels:
        environment: production
      images:
      - name: myapp
        newTag: v1.2.3
  
  destination:
    server: https://kubernetes.default.svc
    namespace: production
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

### 4. ApplicationSets

Manage multiple Applications from a single resource.

#### Git Generator (Directory)

```yaml
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: multi-env-apps
  namespace: argocd
spec:
  generators:
  - git:
      repoURL: https://github.com/example/myapp
      revision: main
      directories:
      - path: environments/*
  
  template:
    metadata:
      name: '{{path.basename}}-app'
    spec:
      project: default
      source:
        repoURL: https://github.com/example/myapp
        targetRevision: main
        path: '{{path}}'
      destination:
        server: https://kubernetes.default.svc
        namespace: '{{path.basename}}'
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
```

**Directory Structure:**
```
environments/
├── dev/
│   └── deployment.yaml
├── staging/
│   └── deployment.yaml
└── production/
    └── deployment.yaml
```

**Result**: Creates 3 Applications (dev-app, staging-app, production-app)

#### List Generator (Multi-Cluster)

```yaml
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: multi-cluster-guestbook
  namespace: argocd
spec:
  generators:
  - list:
      elements:
      - cluster: dev-cluster
        url: https://dev.k8s.example.com
        environment: dev
      - cluster: staging-cluster
        url: https://staging.k8s.example.com
        environment: staging
      - cluster: prod-cluster
        url: https://prod.k8s.example.com
        environment: production
  
  template:
    metadata:
      name: '{{cluster}}-guestbook'
    spec:
      project: default
      source:
        repoURL: https://github.com/example/guestbook
        targetRevision: main
        path: overlays/{{environment}}
      destination:
        server: '{{url}}'
        namespace: guestbook
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
```

#### Matrix Generator (Environments × Clusters)

```yaml
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: matrix-apps
  namespace: argocd
spec:
  generators:
  - matrix:
      generators:
      - git:
          repoURL: https://github.com/example/apps
          revision: main
          directories:
          - path: apps/*
      - list:
          elements:
          - cluster: dev
            url: https://dev-cluster
          - cluster: prod
            url: https://prod-cluster
  
  template:
    metadata:
      name: '{{path.basename}}-{{cluster}}'
    spec:
      project: default
      source:
        repoURL: https://github.com/example/apps
        targetRevision: main
        path: '{{path}}/{{cluster}}'
      destination:
        server: '{{url}}'
        namespace: '{{path.basename}}'
      syncPolicy:
        automated: {}
```

### 5. Progressive Delivery

#### Sync Waves

Control order of resource creation using annotations.

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: production
  annotations:
    argocd.argoproj.io/sync-wave: "0"
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
  namespace: production
  annotations:
    argocd.argoproj.io/sync-wave: "1"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app
  namespace: production
  annotations:
    argocd.argoproj.io/sync-wave: "2"
---
apiVersion: v1
kind: Service
metadata:
  name: app
  namespace: production
  annotations:
    argocd.argoproj.io/sync-wave: "3"
```

**Execution**: Resources deployed in wave order (0 → 1 → 2 → 3)

#### Sync Hooks

Execute actions at specific points in sync lifecycle.

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: db-migration
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/hook-delete-policy: HookSucceeded
spec:
  template:
    spec:
      containers:
      - name: migrate
        image: myapp:migrations
        command: ["./migrate.sh"]
      restartPolicy: Never
```

**Hook Types:**
- `PreSync`: Before manifest apply
- `Sync`: During manifest apply
- `PostSync`: After manifest apply
- `SyncFail`: When sync fails
- `Skip`: Resource not synced (manual only)

### 6. Flux

Alternative GitOps tool with focus on extensibility.

#### Installation

```bash
# Install Flux CLI
brew install fluxcd/tap/flux

# Check prerequisites
flux check --pre

# Bootstrap Flux with GitHub
export GITHUB_TOKEN=<your-token>

flux bootstrap github \
  --owner=<github-username> \
  --repository=fleet-infra \
  --branch=main \
  --path=./clusters/production \
  --personal
```

#### GitRepository Source

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: GitRepository
metadata:
  name: myapp
  namespace: flux-system
spec:
  interval: 1m
  url: https://github.com/example/myapp
  ref:
    branch: main
  secretRef:
    name: git-credentials  # If private repo
```

#### Kustomization Resource

```yaml
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: myapp-production
  namespace: flux-system
spec:
  interval: 10m
  sourceRef:
    kind: GitRepository
    name: myapp
  path: ./overlays/production
  prune: true
  healthChecks:
  - apiVersion: apps/v1
    kind: Deployment
    name: myapp
    namespace: production
  timeout: 5m
```

#### HelmRepository and HelmRelease

```yaml
apiVersion: source.toolkit.fluxcd.io/v1beta2
kind: HelmRepository
metadata:
  name: bitnami
  namespace: flux-system
spec:
  interval: 1h
  url: https://charts.bitnami.com/bitnami
---
apiVersion: helm.toolkit.fluxcd.io/v2beta1
kind: HelmRelease
metadata:
  name: nginx
  namespace: default
spec:
  interval: 10m
  chart:
    spec:
      chart: nginx
      version: '15.x'
      sourceRef:
        kind: HelmRepository
        name: bitnami
        namespace: flux-system
  values:
    replicaCount: 3
    service:
      type: LoadBalancer
```

### 7. Multi-Environment Strategies

#### Directory Structure

**Option 1: Environment Directories**
```
repo/
├── base/
│   ├── deployment.yaml
│   ├── service.yaml
│   └── kustomization.yaml
├── overlays/
│   ├── dev/
│   │   ├── kustomization.yaml
│   │   └── patches.yaml
│   ├── staging/
│   │   ├── kustomization.yaml
│   │   └── patches.yaml
│   └── production/
│       ├── kustomization.yaml
│       └── patches.yaml
```

**Option 2: Separate Repos**
```
myapp-dev/         (dev environment)
myapp-staging/     (staging environment)
myapp-production/  (production environment)
```

**Option 3: Branches**
```
repo/
├── main          (production)
├── staging       (staging)
└── development   (dev)
```

### 8. Secrets Management with GitOps

**Never commit secrets to Git!**

#### Sealed Secrets

```bash
# Install Sealed Secrets controller
kubectl apply -f https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/controller.yaml

# Create sealed secret
kubectl create secret generic mysecret \
  --from-literal=password=secret123 \
  --dry-run=client -o yaml | \
  kubeseal -o yaml > sealed-secret.yaml

# Commit sealed-secret.yaml to Git (safe)
git add sealed-secret.yaml
git commit -m "Add sealed secret"
```

#### External Secrets Operator

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: database-credentials
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: db-credentials
  data:
  - secretKey: password
    remoteRef:
      key: database/prod
      property: password
```

**Git repository contains**: ExternalSecret manifest (not the actual secret)

### 9. ArgoCD Projects

Organize and control applications.

```yaml
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: production
  namespace: argocd
spec:
  description: Production applications
  
  sourceRepos:
  - 'https://github.com/example/*'
  
  destinations:
  - namespace: 'production'
    server: https://kubernetes.default.svc
  - namespace: 'staging'
    server: https://kubernetes.default.svc
  
  clusterResourceWhitelist:
  - group: ''
    kind: Namespace
  - group: 'rbac.authorization.k8s.io'
    kind: ClusterRole
  
  namespaceResourceWhitelist:
  - group: 'apps'
    kind: Deployment
  - group: ''
    kind: Service
  - group: ''
    kind: ConfigMap
  
  roles:
  - name: developers
    description: Developers
    policies:
    - p, proj:production:developers, applications, get, production/*, allow
    - p, proj:production:developers, applications, sync, production/*, allow
    groups:
    - developers-team
```

## Hands-On Labs

### Lab 1: ArgoCD Basics
See `labs/06-gitops/lab1-argocd.md`

**Objectives:**
- Install ArgoCD
- Create Application from Git repository
- Sync and observe changes
- Test automated sync and self-heal

### Lab 2: Multi-Environment with ApplicationSets
See `labs/06-gitops/lab2-applicationsets.md`

**Objectives:**
- Create environment-specific overlays
- Deploy ApplicationSet with Git generator
- Test changes across environments
- Implement progressive rollout

### Lab 3: Flux Workflow
See `labs/06-gitops/lab3-flux.md`

**Objectives:**
- Bootstrap Flux
- Create GitRepository and Kustomization
- Deploy Helm charts with Flux
- Implement automated image updates

## Quick Reference

### ArgoCD CLI

```bash
# Login
argocd login <server>

# List apps
argocd app list

# Create app
argocd app create myapp \
  --repo https://github.com/example/myapp \
  --path kubernetes \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace default

# Sync app
argocd app sync myapp

# Get app details
argocd app get myapp

# Delete app
argocd app delete myapp

# Rollback
argocd app rollback myapp
```

### Flux CLI

```bash
# Check Flux components
flux check

# Create source
flux create source git myapp \
  --url=https://github.com/example/myapp \
  --branch=main

# Create kustomization
flux create kustomization myapp \
  --source=myapp \
  --path="./clusters/production" \
  --prune=true

# Reconcile
flux reconcile kustomization myapp

# Suspend/resume
flux suspend kustomization myapp
flux resume kustomization myapp

# Export configuration
flux export source git myapp > myapp-source.yaml
```

## Best Practices

1. **Single Source of Truth**: All config in Git
2. **Pull-based**: GitOps tools pull from Git
3. **Environment Separation**: Use overlays or branches
4. **Progressive Rollout**: Dev → Staging → Prod
5. **Secrets External**: Never commit secrets
6. **Automated Testing**: Validate before merge
7. **Monitoring**: Alert on sync failures
8. **RBAC**: Limit who can approve changes

## Troubleshooting

### Application OutOfSync

```bash
# Check diff
argocd app diff myapp

# Check status
argocd app get myapp

# Force sync
argocd app sync myapp --force

# Check sync waves
argocd app get myapp --show-operation
```

### Sync Failures

```bash
# View logs
kubectl logs -n argocd deployment/argocd-application-controller

# Check events
kubectl get events -n argocd

# Validate manifests
kubectl apply --dry-run=server -f manifest.yaml

# Check resource hooks
argocd app get myapp --show-operation
```

### Flux Not Reconciling

```bash
# Check controllers
flux check

# View logs
flux logs

# Force reconciliation
flux reconcile source git myapp
flux reconcile kustomization myapp

# Check suspension
flux get all
```

## Additional Resources

- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [Flux Documentation](https://fluxcd.io/docs/)
- [GitOps Principles](https://opengitops.dev/)
- [Kustomize Documentation](https://kustomize.io/)

## Next Steps

- **Module 07: Disaster Recovery** - GitOps for multi-cluster DR
- **Module 08: Advanced Topics** - Custom operators and CRDs

## Workshop Resources

- Sample manifests: `resources/06-gitops/`
- Automation scripts: `scripts/06-gitops/`
- Labs: `labs/06-gitops/`
