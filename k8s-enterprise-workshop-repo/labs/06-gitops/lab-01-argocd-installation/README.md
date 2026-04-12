# Lab 01: ArgoCD Installation and Configuration

## Lab Overview

Install and configure ArgoCD for GitOps-based continuous deployment in a Kubernetes cluster. Learn core concepts including applications, projects, repositories, and automated sync policies.

## Lab Objectives

- Install ArgoCD using Helm and manifests
- Configure authentication and RBAC
- Set up Git repository connections
- Create ArgoCD applications and projects
- Configure sync policies and health checks
- Access the ArgoCD UI and CLI
- Understand declarative GitOps workflows

## Duration

90-120 minutes

## Prerequisites

- Kubernetes cluster (1.24+)
- kubectl configured
- Helm 3.x installed
- Git repository access
- Basic YAML knowledge

## Lab Architecture

```
┌─────────────────────────────────────────────────────┐
│              ArgoCD Architecture                     │
└─────────────────────────────────────────────────────┘

Git Repository                ArgoCD Components
┌──────────────┐             ┌──────────────────────┐
│  Manifests   │────────────▶│  Application         │
│  - YAML      │             │  Controller          │
│  - Helm      │             └──────────┬───────────┘
│  - Kustomize │                        │
└──────────────┘                        ▼
                              ┌──────────────────────┐
                              │  Repo Server         │
                              │  (manifest rendering)│
                              └──────────┬───────────┘
                                         │
                                         ▼
                              ┌──────────────────────┐
                              │  API Server          │
                              │  (REST & gRPC)       │
                              └──────────┬───────────┘
                                         │
                    ┌────────────────────┼────────────────┐
                    ▼                    ▼                ▼
           ┌────────────────┐   ┌────────────────┐  ┌─────────┐
           │  UI (Web)      │   │  CLI           │  │  Redis  │
           └────────────────┘   └────────────────┘  └─────────┘
                    │
                    ▼
           ┌────────────────────────────────────────┐
           │     Kubernetes Cluster                 │
           │  (Target applications deployed here)   │
           └────────────────────────────────────────┘
```

## Exercise 1: Install ArgoCD

### Step 1: Create ArgoCD Namespace

> **What:** Create ArgoCD Namespace.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Create dedicated namespace
kubectl create namespace argocd

# Label namespace
kubectl label namespace argocd \
  app.kubernetes.io/name=argocd \
  app.kubernetes.io/managed-by=manual
```

### Step 2: Install ArgoCD Core Components

> **What:** Install ArgoCD Core Components.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Install using official manifests
kubectl apply -n argocd -f \
  https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Wait for ArgoCD components to be ready
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/name=argocd-server \
  -n argocd \
  --timeout=300s

# Verify all pods are running
kubectl get pods -n argocd
```

**Expected output:**
```
NAME                                  READY   STATUS    RESTARTS   AGE
argocd-application-controller-0       1/1     Running   0          2m
argocd-applicationset-controller-...  1/1     Running   0          2m
argocd-dex-server-...                 1/1     Running   0          2m
argocd-notifications-controller-...   1/1     Running   0          2m
argocd-redis-...                      1/1     Running   0          2m
argocd-repo-server-...                1/1     Running   0          2m
argocd-server-...                     1/1     Running   0          2m
```

### Step 3: Access ArgoCD UI

> **What:** Access ArgoCD UI.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


**Option 1: Port Forward (Development)**

```bash
# Port forward to ArgoCD server
kubectl port-forward svc/argocd-server -n argocd 8080:443 &

# Get initial admin password
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d)

echo "ArgoCD URL: https://localhost:8080"
echo "Username: admin"
echo "Password: $ARGOCD_PASSWORD"

# Open in browser (accept self-signed cert)
# Login with admin / $ARGOCD_PASSWORD
```

**Option 2: Ingress (Production)**

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: argocd-server-ingress
  namespace: argocd
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/ssl-passthrough: "true"
    nginx.ingress.kubernetes.io/backend-protocol: "HTTPS"
spec:
  ingressClassName: nginx
  rules:
  - host: argocd.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: argocd-server
            port:
              number: 443
  tls:
  - hosts:
    - argocd.example.com
    secretName: argocd-server-tls
EOF
```

## Exercise 2: Configure ArgoCD CLI

### Step 1: Install ArgoCD CLI

> **What:** Install ArgoCD CLI.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# macOS
brew install argocd

# Linux
curl -sSL -o /usr/local/bin/argocd \
  https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
chmod +x /usr/local/bin/argocd

# Verify installation
argocd version
```

### Step 2: Login via CLI

> **What:** Login via CLI.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Login (with port-forward)
argocd login localhost:8080 \
  --username admin \
  --password $ARGOCD_PASSWORD \
  --insecure

# Or with Ingress
argocd login argocd.example.com \
  --username admin \
  --password $ARGOCD_PASSWORD

# Change admin password
argocd account update-password \
  --current-password $ARGOCD_PASSWORD \
  --new-password 'NewSecurePassword123!'

# List clusters
argocd cluster list
```

## Exercise 3: Configure Authentication

### Step 1: Configure SSO with Dex (Optional)

> **What:** Configure SSO with Dex (Optional).
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cm
  namespace: argocd
data:
  # Enable Dex for SSO
  dex.config: |
    connectors:
    - type: github
      id: github
      name: GitHub
      config:
        clientID: \$GITHUB_CLIENT_ID
        clientSecret: \$GITHUB_CLIENT_SECRET
        orgs:
        - name: your-org
  
  # OIDC configuration
  oidc.config: |
    name: Keycloak
    issuer: https://keycloak.example.com/realms/master
    clientID: argocd
    clientSecret: \$OIDC_CLIENT_SECRET
    requestedScopes:
    - openid
    - profile
    - email
    - groups
EOF
```

### Step 2: Configure RBAC

> **What:** Configure RBAC.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-rbac-cm
  namespace: argocd
data:
  # Default policy
  policy.default: role:readonly
  
  # Custom RBAC policies
  policy.csv: |
    # Admins group (full access)
    g, admins, role:admin
    
    # Developers group (can sync applications)
    p, role:developers, applications, sync, */*, allow
    p, role:developers, applications, get, */*, allow
    p, role:developers, applications, override, */*, allow
    g, developers, role:developers
    
    # Read-only group
    p, role:readonly-users, applications, get, */*, allow
    p, role:readonly-users, repositories, get, *, allow
    p, role:readonly-users, clusters, get, *, allow
    g, viewers, role:readonly-users
    
    # Project-specific access
    p, role:team-a, applications, *, team-a/*, allow
    p, role:team-b, applications, *, team-b/*, allow
EOF
```

## Exercise 4: Configure Repository Access

### Step 1: Add Git Repository via HTTPS

> **What:** Add Git Repository via HTTPS.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Add public repository
argocd repo add https://github.com/argoproj/argocd-example-apps.git

# Add private repository with token
argocd repo add https://github.com/yourorg/private-repo.git \
  --username git \
  --password ghp_YourGitHubToken

# Verify repository
argocd repo list
```

### Step 2: Add Git Repository via SSH

> **What:** Add Git Repository via SSH.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Generate SSH key (if needed)
ssh-keygen -t ed25519 -C "argocd@example.com" -f ~/.ssh/argocd_ed25519

# Add SSH repository
argocd repo add git@github.com:yourorg/your-repo.git \
  --ssh-private-key-path ~/.ssh/argocd_ed25519

# Or create secret manually
kubectl create secret generic argocd-repo-creds \
  --from-file=sshPrivateKey=~/.ssh/argocd_ed25519 \
  -n argocd

# Label secret for ArgoCD
kubectl label secret argocd-repo-creds \
  argocd.argoproj.io/secret-type=repo-creds \
  -n argocd
```

### Step 3: Add Helm Repository

> **What:** Add Helm Repository.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Add Helm repository
argocd repo add https://charts.bitnami.com/bitnami \
  --type helm \
  --name bitnami

# With authentication
argocd repo add https://charts.example.com \
  --type helm \
  --name private-helm \
  --username user \
  --password pass
```

## Exercise 5: Create ArgoCD Project

### Step 1: Create Development Project

> **What:** Create Development Project.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: development
  namespace: argocd
spec:
  description: Development applications
  
  # Source repositories
  sourceRepos:
  - 'https://github.com/yourorg/*'
  - 'https://charts.bitnami.com/bitnami'
  
  # Destination clusters and namespaces
  destinations:
  - namespace: 'dev-*'
    server: 'https://kubernetes.default.svc'
  - namespace: development
    server: 'https://kubernetes.default.svc'
  
  # Allowed Kubernetes resources
  clusterResourceWhitelist:
  - group: ''
    kind: Namespace
  - group: 'rbac.authorization.k8s.io'
    kind: ClusterRole
  - group: 'rbac.authorization.k8s.io'
    kind: ClusterRoleBinding
  
  namespaceResourceWhitelist:
  - group: '*'
    kind: '*'
  
  # Sync policies
  syncWindows:
  - kind: allow
    schedule: '0 9-17 * * 1-5'  # Business hours, weekdays
    duration: 8h
    applications:
    - '*'
EOF
```

### Step 2: Create Production Project with Restrictions

> **What:** Create Production Project with Restrictions.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: production
  namespace: argocd
spec:
  description: Production applications with strict controls
  
  sourceRepos:
  - 'https://github.com/yourorg/production-apps'
  
  destinations:
  - namespace: 'prod-*'
    server: 'https://kubernetes.default.svc'
  - namespace: production
    server: 'https://kubernetes.default.svc'
  
  # Deny certain resources
  clusterResourceBlacklist:
  - group: ''
    kind: ResourceQuota
  - group: ''
    kind: LimitRange
  
  # Orphaned resources
  orphanedResources:
    warn: true
  
  # Signature verification
  signatureKeys:
  - keyID: 4AEE18F83AFDEB23
  
  # Sync windows (maintenance windows only)
  syncWindows:
  - kind: deny
    schedule: '0 * * * 1-5'  # Deny weekdays
    duration: 24h
  - kind: allow
    schedule: '0 2-4 * * 0'  # Allow Sunday 2-4 AM
    duration: 2h
    manualSync: true
EOF
```

## Exercise 6: Create ArgoCD Applications

### Step 1: Create Application via CLI

> **What:** Create Application via CLI.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Create guestbook application
argocd app create guestbook \
  --project default \
  --repo https://github.com/argoproj/argocd-example-apps.git \
  --path guestbook \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace default \
  --sync-policy automated \
  --auto-prune \
  --self-heal

# Check application status
argocd app get guestbook

# Sync application
argocd app sync guestbook

# Watch sync progress
argocd app wait guestbook --sync
```

### Step 2: Create Application via Manifest

> **What:** Create Application via Manifest.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: nginx-app
  namespace: argocd
spec:
  project: development
  
  source:
    repoURL: https://github.com/yourorg/k8s-configs.git
    targetRevision: main
    path: apps/nginx
  
  destination:
    server: https://kubernetes.default.svc
    namespace: development
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
      allowEmpty: false
    syncOptions:
    - CreateNamespace=true
    - PrunePropagationPolicy=foreground
    - PruneLast=true
    
    retry:
      limit: 5
      backoff:
        duration: 5s
        factor: 2
        maxDuration: 3m
EOF
```

### Step 3: Create Helm Application

> **What:** Create Helm Application.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: postgresql
  namespace: argocd
spec:
  project: development
  
  source:
    chart: postgresql
    repoURL: https://charts.bitnami.com/bitnami
    targetRevision: 12.12.0
    helm:
      releaseName: postgres-db
      values: |
        auth:
          postgresPassword: "changeme"
          database: "appdb"
        primary:
          persistence:
            enabled: true
            size: 10Gi
        readReplicas:
          replicaCount: 2
  
  destination:
    server: https://kubernetes.default.svc
    namespace: databases
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
EOF
```

### Step 4: Create Kustomize Application

> **What:** Create Kustomize Application.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: kustomize-app
  namespace: argocd
spec:
  project: development
  
  source:
    repoURL: https://github.com/yourorg/k8s-configs.git
    targetRevision: main
    path: overlays/staging
    kustomize:
      namePrefix: staging-
      commonLabels:
        environment: staging
      images:
      - nginx:1.21=nginx:1.22
  
  destination:
    server: https://kubernetes.default.svc
    namespace: staging
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
EOF
```

## Exercise 7: Configure Sync Policies

### Step 1: Automated Sync with Prune and Self-Heal

> **What:** Automated Sync with Prune and Self-Heal.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
# Update existing application
argocd app set guestbook \
  --sync-policy automated \
  --auto-prune \
  --self-heal

# Or via manifest
kubectl patch application guestbook -n argocd --type merge -p '
{
  "spec": {
    "syncPolicy": {
      "automated": {
        "prune": true,
        "selfHeal": true,
        "allowEmpty": false
      }
    }
  }
}'
```

### Step 2: Manual Sync with Approval

> **What:** Manual Sync with Approval.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: critical-app
  namespace: argocd
spec:
  project: production
  
  source:
    repoURL: https://github.com/yourorg/production-apps.git
    targetRevision: release
    path: critical-service
  
  destination:
    server: https://kubernetes.default.svc
    namespace: production
  
  # No automated sync - manual only
  syncPolicy:
    syncOptions:
    - CreateNamespace=true
    - ApplyOutOfSyncOnly=true
    - RespectIgnoreDifferences=true
    
    retry:
      limit: 2
      backoff:
        duration: 5s
        maxDuration: 1m
EOF
```

### Step 3: Selective Sync

> **What:** Selective Sync.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: selective-sync-app
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/apps.git
    targetRevision: HEAD
    path: my-app
  
  destination:
    server: https://kubernetes.default.svc
    namespace: default
  
  # Ignore differences
  ignoreDifferences:
  - group: apps
    kind: Deployment
    jsonPointers:
    - /spec/replicas
  - group: apps
    kind: StatefulSet
    jqPathExpressions:
    - .spec.volumeClaimTemplates[] | select(.metadata.name == "data")
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
EOF
```

## Exercise 8: Health Checks and Resource Customization

### Step 1: Custom Health Check

> **What:** Custom Health Check.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cm
  namespace: argocd
data:
  # Custom health check for CRD
  resource.customizations.health.example.com_MyResource: |
    hs = {}
    if obj.status ~= nil then
      if obj.status.conditions ~= nil then
        for i, condition in ipairs(obj.status.conditions) do
          if condition.type == "Ready" and condition.status == "False" then
            hs.status = "Degraded"
            hs.message = condition.message
            return hs
          end
          if condition.type == "Ready" and condition.status == "True" then
            hs.status = "Healthy"
            hs.message = condition.message
            return hs
          end
        end
      end
    end
    hs.status = "Progressing"
    hs.message = "Waiting for status"
    return hs
EOF
```

### Step 2: Resource Actions

> **What:** Resource Actions.
> **Why:** This brings up the ArgoCD control plane before you define applications and projects.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cm
  namespace: argocd
data:
  # Custom actions for Deployments
  resource.customizations.actions.apps_Deployment: |
    discovery.lua: |
      actions = {}
      actions["restart"] = {}
      return actions
    
    definitions:
    - name: restart
      action.lua: |
        obj.spec.template.metadata.annotations["kubectl.kubernetes.io/restartedAt"] = os.date("!%Y-%m-%dT%TZ")
        return obj
EOF
```

## Validation

### Verify Installation

```bash
# Check ArgoCD version
argocd version

# List all applications
argocd app list

# Check application health
argocd app get guestbook

# View application tree
argocd app get guestbook --show-operation

# Check sync status
argocd app wait guestbook --health

# View application logs
argocd app logs guestbook --tail 50
```

### Test GitOps Workflow

```bash
# 1. Make change in Git repository
echo "Test change" >> README.md
git add README.md
git commit -m "Test GitOps sync"
git push

# 2. Watch ArgoCD detect and sync
argocd app wait guestbook --sync

# 3. Verify deployment
kubectl get pods -n default | grep guestbook

# 4. Test self-heal
kubectl scale deployment guestbook-ui -n default --replicas=5

# 5. Watch ArgoCD revert to desired state (3 replicas)
watch -n 2 'kubectl get deployment guestbook-ui -n default'
```

## Troubleshooting

### Common Issues

**Issue: Application stuck in "OutOfSync"**
```bash
# Check sync status
argocd app get <app-name> --refresh

# Force hard refresh
argocd app get <app-name> --hard-refresh

# Manual sync
argocd app sync <app-name> --force

# Check for ignored differences
argocd app diff <app-name>
```

**Issue: Repository connection failed**
```bash
# Test repository connection
argocd repo get <repo-url>

# Re-add repository
argocd repo rm <repo-url>
argocd repo add <repo-url> --username <user> --password <token>

# Check repo-server logs
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-repo-server
```

**Issue: Application health check failing**
```bash
# View health status details
argocd app get <app-name> -o yaml | grep -A 20 health

# Check resource status in cluster
kubectl get <resource> -n <namespace>

# View application events
kubectl describe application <app-name> -n argocd
```

## Key Learnings

1. **GitOps principles** - Git as single source of truth
2. **Declarative configuration** - Everything in version control
3. **Automated sync** - Self-healing and pruning
4. **RBAC** - Fine-grained access control
5. **Multi-tenancy** - Projects for isolation
6. **Health checks** - Custom resource health checking
7. **Sync waves** - Ordered deployment with hooks

## References

- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [ArgoCD Best Practices](https://argo-cd.readthedocs.io/en/stable/user-guide/best_practices/)
- [GitOps Principles](https://opengitops.dev/)
