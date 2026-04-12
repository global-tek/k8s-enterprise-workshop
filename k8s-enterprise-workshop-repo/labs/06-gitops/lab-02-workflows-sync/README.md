# Lab 02: GitOps Workflows and Application Sync

## Lab Overview

Implement comprehensive GitOps workflows with ArgoCD, including sync strategies, sync waves, hooks, and resource management. Learn how to orchestrate complex multi-resource deployments with dependencies.

## Lab Objectives

- Master sync strategies and sync options
- Implement sync waves for ordered deployment
- Use pre-sync and post-sync hooks
- Handle resource pruning and orphaned resources
- Implement deployment patterns (blue-green, canary)
- Configure sync notifications and alerts
- Debug synchronization issues

## Duration

120-150 minutes

## Prerequisites

- Completed Lab 01: ArgoCD Installation
- ArgoCD CLI installed and configured
- Git repository with write access
- Understanding of Kubernetes resources

## Lab Architecture

```
┌──────────────────────────────────────────────────────┐
│            GitOps Sync Workflow                      │
└──────────────────────────────────────────────────────┘

1. Git Push                    2. Detect Change
┌─────────────┐              ┌──────────────────┐
│   Git Repo  │─────────────▶│  ArgoCD Repo     │
│   (Source)  │  Poll/Webhook│  Server          │
└─────────────┘              └────────┬─────────┘
                                      │
                                      ▼
3. Generate Manifests        ┌──────────────────┐
   (Helm/Kustomize/Plain)    │  Manifest        │
                             │  Generation      │
                             └────────┬─────────┘
                                      │
                                      ▼
4. Compare State             ┌──────────────────┐
                             │  Compare         │
                             │  Desired vs Live │
                             └────────┬─────────┘
                                      │
                                      ▼
5. Sync Resources            ┌──────────────────┐
   (with hooks & waves)      │  Application     │
                             │  Controller      │
                             └────────┬─────────┘
                                      │
        ┌─────────────────────────────┼──────────────┐
        ▼                             ▼              ▼
┌──────────────┐           ┌──────────────┐ ┌──────────────┐
│  Pre-Sync    │           │  Sync Phase  │ │  Post-Sync   │
│  Hooks       │──────────▶│  (Waves)     │─▶│  Hooks       │
│  - DB Backup │           │  Wave 0,1,2..│ │  - Tests     │
│  - Migrations│           │              │ │  - Notify    │
└──────────────┘           └──────────────┘ └──────────────┘
```

## Exercise 1: Sync Strategies

### Step 1: Prepare Sample Application Repository

> **What:** Prepare Sample Application Repository.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Create Git repository structure
mkdir -p ~/gitops-demo/apps/demo-app
cd ~/gitops-demo

git init
git remote add origin https://github.com/yourorg/gitops-demo.git

# Create base application manifests
cat <<EOF > apps/demo-app/namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: demo
EOF

cat <<EOF > apps/demo-app/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: demo
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web-app
  template:
    metadata:
      labels:
        app: web-app
        version: v1
    spec:
      containers:
      - name: nginx
        image: nginx:1.21
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
EOF

cat <<EOF > apps/demo-app/service.yaml
apiVersion: v1
kind: Service
metadata:
  name: web-app
  namespace: demo
spec:
  type: ClusterIP
  ports:
  - port: 80
    targetPort: 80
  selector:
    app: web-app
EOF

# Commit and push
git add .
git commit -m "Initial application manifests"
git push -u origin main
```

### Step 2: Create Application with Auto-Sync

> **What:** Create Application with Auto-Sync.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: demo-app-auto-sync
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/gitops-demo.git
    targetRevision: main
    path: apps/demo-app
  
  destination:
    server: https://kubernetes.default.svc
    namespace: demo
  
  syncPolicy:
    automated:
      prune: true        # Delete resources not in Git
      selfHeal: true     # Revert manual changes
      allowEmpty: false  # Prevent deleting all resources
    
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

# Watch sync
argocd app wait demo-app-auto-sync --sync --health
```

### Step 3: Test Self-Healing

> **What:** Test Self-Healing.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Make manual change (should be reverted)
kubectl scale deployment web-app -n demo --replicas=10

# Watch ArgoCD revert to 3 replicas
watch -n 2 'kubectl get deployment web-app -n demo'

# Check sync status
argocd app get demo-app-auto-sync
```

### Step 4: Test Pruning

> **What:** Test Pruning.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Add new resource to Git
cat <<EOF > apps/demo-app/configmap.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
  namespace: demo
data:
  environment: production
  log_level: info
EOF

git add apps/demo-app/configmap.yaml
git commit -m "Add ConfigMap"
git push

# Wait for sync
argocd app wait demo-app-auto-sync --sync

# Verify ConfigMap created
kubectl get configmap app-config -n demo

# Remove ConfigMap from Git
git rm apps/demo-app/configmap.yaml
git commit -m "Remove ConfigMap"
git push

# Wait for sync (should prune ConfigMap)
argocd app wait demo-app-auto-sync --sync

# Verify ConfigMap deleted
kubectl get configmap app-config -n demo
# Error: configmaps "app-config" not found
```

## Exercise 2: Sync Waves and Resource Ordering

### Step 1: Create Multi-Tier Application with Dependencies

> **What:** Create Multi-Tier Application with Dependencies.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Database (Wave 0 - deploys first)
cat <<EOF > apps/demo-app/database.yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgres
  namespace: demo
  annotations:
    argocd.argoproj.io/sync-wave: "0"
spec:
  serviceName: postgres
  replicas: 1
  selector:
    matchLabels:
      app: postgres
  template:
    metadata:
      labels:
        app: postgres
    spec:
      containers:
      - name: postgres
        image: postgres:14
        env:
        - name: POSTGRES_DB
          value: appdb
        - name: POSTGRES_PASSWORD
          value: changeme
        ports:
        - containerPort: 5432
        volumeMounts:
        - name: data
          mountPath: /var/lib/postgresql/data
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 10Gi
---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: demo
  annotations:
    argocd.argoproj.io/sync-wave: "0"
spec:
  ports:
  - port: 5432
    targetPort: 5432
  selector:
    app: postgres
  clusterIP: None
EOF

# Backend API (Wave 1 - after database)
cat <<EOF > apps/demo-app/backend.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend-api
  namespace: demo
  annotations:
    argocd.argoproj.io/sync-wave: "1"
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
      initContainers:
      - name: wait-for-db
        image: busybox:1.35
        command:
        - sh
        - -c
        - |
          until nc -z postgres.demo.svc.cluster.local 5432; do
            echo "Waiting for database..."
            sleep 2
          done
      containers:
      - name: api
        image: your-backend-api:v1
        env:
        - name: DATABASE_URL
          value: "postgres://postgres:changeme@postgres:5432/appdb"
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: backend-api
  namespace: demo
  annotations:
    argocd.argoproj.io/sync-wave: "1"
spec:
  ports:
  - port: 8080
    targetPort: 8080
  selector:
    app: backend-api
EOF

# Frontend (Wave 2 - after backend)
cat <<EOF > apps/demo-app/frontend.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: demo
  annotations:
    argocd.argoproj.io/sync-wave: "2"
spec:
  replicas: 3
  selector:
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
    spec:
      containers:
      - name: web
        image: your-frontend:v1
        env:
        - name: API_URL
          value: "http://backend-api:8080"
        ports:
        - containerPort: 3000
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  namespace: demo
  annotations:
    argocd.argoproj.io/sync-wave: "2"
spec:
  type: LoadBalancer
  ports:
  - port: 80
    targetPort: 3000
  selector:
    app: frontend
EOF

# Commit changes
git add .
git commit -m "Add multi-tier application with sync waves"
git push
```

### Step 2: Monitor Sync Wave Deployment

> **What:** Monitor Sync Wave Deployment.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Watch deployment order
argocd app sync demo-app-auto-sync --async
argocd app wait demo-app-auto-sync --sync

# View sync phases
argocd app get demo-app-auto-sync --show-operation

# Expected order:
# Wave 0: postgres StatefulSet, postgres Service
# Wave 1: backend-api Deployment, backend-api Service
# Wave 2: frontend Deployment, frontend Service
```

## Exercise 3: Sync Hooks (Pre-Sync, Sync, Post-Sync)

### Step 1: Create Database Migration Hook (Pre-Sync)

> **What:** Create Database Migration Hook (Pre-Sync).
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
cat <<EOF > apps/demo-app/hooks/db-migration.yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: db-migration
  namespace: demo
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
    argocd.argoproj.io/sync-wave: "-1"
spec:
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: migrate
        image: migrate/migrate:v4.15.2
        command:
        - migrate
        - -path=/migrations
        - -database=postgres://postgres:changeme@postgres:5432/appdb?sslmode=disable
        - up
        volumeMounts:
        - name: migrations
          mountPath: /migrations
      volumes:
      - name: migrations
        configMap:
          name: db-migrations
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: db-migrations
  namespace: demo
data:
  001_initial_schema.up.sql: |
    CREATE TABLE IF NOT EXISTS users (
      id SERIAL PRIMARY KEY,
      username VARCHAR(50) UNIQUE NOT NULL,
      email VARCHAR(100) UNIQUE NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
  
  002_add_products.up.sql: |
    CREATE TABLE IF NOT EXISTS products (
      id SERIAL PRIMARY KEY,
      name VARCHAR(100) NOT NULL,
      price DECIMAL(10,2) NOT NULL,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
EOF
```

### Step 2: Create Smoke Test Hook (Post-Sync)

> **What:** Create Smoke Test Hook (Post-Sync).
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
cat <<EOF > apps/demo-app/hooks/smoke-test.yaml
apiVersion: v1
kind: Pod
metadata:
  name: smoke-test
  namespace: demo
  annotations:
    argocd.argoproj.io/hook: PostSync
    argocd.argoproj.io/hook-delete-policy: HookSucceeded
spec:
  restartPolicy: Never
  containers:
  - name: test
    image: curlimages/curl:7.85.0
    command:
    - sh
    - -c
    - |
      set -e
      echo "Testing frontend..."
      curl -f http://frontend.demo.svc.cluster.local || exit 1
      
      echo "Testing backend API..."
      curl -f http://backend-api.demo.svc.cluster.local:8080/health || exit 1
      
      echo "All smoke tests passed!"
EOF

git add apps/demo-app/hooks/
git commit -m "Add sync hooks for migration and testing"
git push
```

### Step 3: Create Notification Hook (PostSync)

> **What:** Create Notification Hook (PostSync).
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
cat <<EOF > apps/demo-app/hooks/notify.yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: deployment-notification
  namespace: demo
  annotations:
    argocd.argoproj.io/hook: PostSync
    argocd.argoproj.io/hook-delete-policy: HookSucceeded
spec:
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: notify
        image: curlimages/curl:7.85.0
        env:
        - name: SLACK_WEBHOOK
          valueFrom:
            secretKeyRef:
              name: slack-webhook
              key: url
        command:
        - sh
        - -c
        - |
          curl -X POST \$SLACK_WEBHOOK \
            -H 'Content-Type: application/json' \
            -d '{
              "text": "✅ Deployment successful: demo-app",
              "blocks": [
                {
                  "type": "section",
                  "text": {
                    "type": "mrkdwn",
                    "text": "*Deployment Status*\nApplication: demo-app\nStatus: Healthy\nSynced: '$(date)'"
                  }
                }
              ]
            }'
EOF

# Create Slack webhook secret
kubectl create secret generic slack-webhook \
  --from-literal=url='https://hooks.slack.com/services/YOUR/WEBHOOK/URL' \
  -n demo

git add apps/demo-app/hooks/notify.yaml
git commit -m "Add Slack notification hook"
git push
```

## Exercise 4: Selective Sync and Resource Filters

### Step 1: Sync Only Specific Resources

> **What:** Sync Only Specific Resources.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Sync only Deployments
argocd app sync demo-app-auto-sync \
  --resource apps:Deployment:demo:web-app

# Sync multiple specific resources
argocd app sync demo-app-auto-sync \
  --resource apps:Deployment:demo:backend-api \
  --resource v1:Service:demo:backend-api
```

### Step 2: Ignore Specific Fields

> **What:** Ignore Specific Fields.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: demo-app-auto-sync
  namespace: argocd
spec:
  # ... existing spec ...
  
  ignoreDifferences:
  # Ignore replicas field (for HPA)
  - group: apps
    kind: Deployment
    jsonPointers:
    - /spec/replicas
  
  # Ignore image tag (for CI/CD pipelines)
  - group: apps
    kind: Deployment
    jqPathExpressions:
    - .spec.template.spec.containers[].image
  
  # Ignore specific annotations
  - group: "*"
    kind: "*"
    managedFieldsManagers:
    - kube-controller-manager
EOF
```

### Step 3: Exclude Resources from Sync

> **What:** Exclude Resources from Sync.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Add annotation to exclude resource
cat <<EOF >> apps/demo-app/secret.yaml
apiVersion: v1
kind: Secret
metadata:
  name: api-keys
  namespace: demo
  annotations:
    argocd.argoproj.io/compare-options: IgnoreExtraneous
    argocd.argoproj.io/sync-options: Prune=false
type: Opaque
stringData:
  api_key: "secret-value"
EOF
```

## Exercise 5: Advanced Sync Options

### Step 1: Server-Side Apply

> **What:** Server-Side Apply.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: app-with-ssa
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/gitops-demo.git
    targetRevision: main
    path: apps/demo-app
  
  destination:
    server: https://kubernetes.default.svc
    namespace: demo
  
  syncPolicy:
    syncOptions:
    - ServerSideApply=true  # Use server-side apply instead of kubectl apply
    - Validate=true
EOF
```

### Step 2: Replace Resource Strategy

> **What:** Replace Resource Strategy.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# For resources that can't be updated (e.g., Job, some CRDs)
cat <<EOF > apps/demo-app/batch-job.yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: data-import
  namespace: demo
  annotations:
    argocd.argoproj.io/sync-options: Replace=true
spec:
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: import
        image: busybox:1.35
        command: ["sh", "-c", "echo Importing data..."]
EOF
```

### Step 3: Fail on Shared Resource

> **What:** Fail on Shared Resource.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: strict-app
  namespace: argocd
spec:
  # ... existing spec ...
  
  syncPolicy:
    syncOptions:
    - FailOnSharedResource=true  # Fail if resource owned by another app
    - RespectIgnoreDifferences=true
EOF
```

## Exercise 6: Sync Notifications

### Step 1: Configure ArgoCD Notifications

> **What:** Configure ArgoCD Notifications.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Install ArgoCD Notifications
kubectl apply -n argocd -f \
  https://raw.githubusercontent.com/argoproj-labs/argocd-notifications/stable/manifests/install.yaml

# Configure Slack integration
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-notifications-cm
  namespace: argocd
data:
  service.slack: |
    token: \$slack-token
  
  template.app-deployed: |
    message: |
      Application {{.app.metadata.name}} has been deployed.
      Sync Status: {{.app.status.sync.status}}
      Health Status: {{.app.status.health.status}}
    slack:
      attachments: |
        [{
          "title": "{{.app.metadata.name}}",
          "title_link": "{{.context.argocdUrl}}/applications/{{.app.metadata.name}}",
          "color": "#18be52",
          "fields": [{
            "title": "Sync Status",
            "value": "{{.app.status.sync.status}}",
            "short": true
          }, {
            "title": "Repository",
            "value": "{{.app.spec.source.repoURL}}",
            "short": true
          }]
        }]
  
  trigger.on-deployed: |
    - when: app.status.operationState.phase in ['Succeeded']
      send: [app-deployed]
  
  trigger.on-health-degraded: |
    - when: app.status.health.status == 'Degraded'
      send: [app-health-degraded]
---
apiVersion: v1
kind: Secret
metadata:
  name: argocd-notifications-secret
  namespace: argocd
type: Opaque
stringData:
  slack-token: xoxb-your-slack-token
EOF

# Subscribe application to notifications
kubectl patch app demo-app-auto-sync -n argocd --type merge -p '
{
  "metadata": {
    "annotations": {
      "notifications.argoproj.io/subscribe.on-deployed.slack": "engineering-channel",
      "notifications.argoproj.io/subscribe.on-health-degraded.slack": "alerts-channel"
    }
  }
}'
```

## Exercise 7: Troubleshooting Sync Issues

### Step 1: View Detailed Sync Status

> **What:** View Detailed Sync Status.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# Get application details
argocd app get demo-app-auto-sync

# View sync operation details
argocd app get demo-app-auto-sync --show-operation

# View application diff
argocd app diff demo-app-auto-sync

# View sync history
argocd app history demo-app-auto-sync
```

### Step 2: Debug Failed Sync

> **What:** Debug Failed Sync.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# View application events
kubectl describe application demo-app-auto-sync -n argocd

# Check application controller logs
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-application-controller --tail=100

# Check repo-server logs
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-repo-server --tail=100

# Force hard refresh
argocd app get demo-app-auto-sync --hard-refresh

# Terminate running sync operation
argocd app terminate-op demo-app-auto-sync
```

### Step 3: Debug Resource-Specific Issues

> **What:** Debug Resource-Specific Issues.
> **Why:** This sets up the sync lifecycle and repo structure before you test hooks and waves.


```bash
# View specific resource status
argocd app get demo-app-auto-sync \
  --show-operation \
  --resource apps:Deployment:demo:web-app

# Get resource manifest from Git
argocd app manifests demo-app-auto-sync

# Compare live vs desired state
kubectl get deployment web-app -n demo -o yaml > /tmp/live.yaml
argocd app manifests demo-app-auto-sync | \
  grep -A 50 "kind: Deployment" | \
  grep -A 50 "name: web-app" > /tmp/desired.yaml
diff /tmp/live.yaml /tmp/desired.yaml
```

## Validation

### Verify Sync Workflows

```bash
# 1. Push change to Git
echo "  log_level: debug" >> apps/demo-app/configmap.yaml
git add apps/demo-app/configmap.yaml
git commit -m "Update log level"
git push

# 2. Watch auto-sync
argocd app watch demo-app-auto-sync

# 3. Verify hooks executed
kubectl get jobs -n demo
kubectl logs job/db-migration -n demo
kubectl logs job/deployment-notification -n demo

# 4. Check sync waves
argocd app get demo-app-auto-sync --show-operation | grep wave

# 5. Verify final state
argocd app get demo-app-auto-sync
kubectl get all -n demo
```

## Key Learnings

1. **Auto-sync** - Continuous synchronization from Git
2. **Self-healing** - Automatic drift remediation
3. **Pruning** - Remove resources deleted from Git
4. **Sync waves** - Ordered resource deployment
5. **Hooks** - Pre/post deployment automation
6. **Selective sync** - Fine-grained control
7. **Notifications** - Integration with chat platforms

## References

- [ArgoCD Sync Options](https://argo-cd.readthedocs.io/en/stable/user-guide/sync-options/)
- [Sync Waves and Hooks](https://argo-cd.readthedocs.io/en/stable/user-guide/sync-waves/)
- [ArgoCD Notifications](https://argocd-notifications.readthedocs.io/)
