# Lab 04: Automated Rollbacks and Progressive Delivery

## Lab Overview

Implement automated rollback strategies and progressive delivery techniques with ArgoCD. Learn how to use Argo Rollouts for canary deployments, blue-green deployments, and automated rollback based on metrics.

## Lab Objectives

- Install and configure Argo Rollouts
- Implement blue-green deployments
- Configure canary deployments with traffic shaping
- Set up analysis templates for metric-based decisions
- Implement automated rollbacks
- Integrate with Prometheus for metric analysis
- Use experiments for A/B testing

## Duration

120-150 minutes

## Prerequisites

- Completed previous GitOps labs
- Prometheus installed in cluster
- Ingress controller configured
- Understanding of deployment strategies

## Lab Architecture

```
┌───────────────────────────────────────────────────────┐
│         Progressive Delivery Architecture             │
└───────────────────────────────────────────────────────┘

Traditional Deployment:
Old Version ──────▶ New Version (immediate, risky)

Blue-Green Deployment:
┌──────────┐      ┌──────────┐
│  Blue    │      │  Green   │
│ (Active) │─────▶│  (New)   │──▶ Switch traffic
└──────────┘      └──────────┘

Canary Deployment:
┌──────────────────────────────────────┐
│  Stable (90%)    Canary (10%)        │
│     ────────────▶                    │
│     Gradually increase canary %      │
│     Monitor metrics                  │
│     Auto-rollback if issues          │
└──────────────────────────────────────┘

Components:
┌─────────────────┐    ┌──────────────────┐
│ Argo Rollouts   │───▶│  Traffic Router  │
│  Controller     │    │  (Ingress/SMI)   │
└────────┬────────┘    └──────────────────┘
         │
         ▼
┌─────────────────┐    ┌──────────────────┐
│ Analysis Run    │───▶│   Prometheus     │
│  (Metrics)      │    │   (Metrics)      │
└─────────────────┘    └──────────────────┘
```

## Exercise 1: Install Argo Rollouts

### Step 1: Deploy Argo Rollouts Controller

> **What:** Deploy Argo Rollouts Controller.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# Create namespace
kubectl create namespace argo-rollouts

# Install Argo Rollouts
kubectl apply -n argo-rollouts -f \
  https://github.com/argoproj/argo-rollouts/releases/latest/download/install.yaml

# Wait for controller
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/name=argo-rollouts \
  -n argo-rollouts \
  --timeout=300s

# Verify installation
kubectl get pods -n argo-rollouts
```

### Step 2: Install Argo Rollouts CLI

> **What:** Install Argo Rollouts CLI.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# macOS
brew install argoproj/tap/kubectl-argo-rollouts

# Linux
curl -LO https://github.com/argoproj/argo-rollouts/releases/latest/download/kubectl-argo-rollouts-linux-amd64
chmod +x kubectl-argo-rollouts-linux-amd64
sudo mv kubectl-argo-rollouts-linux-amd64 /usr/local/bin/kubectl-argo-rollouts

# Verify
kubectl argo rollouts version
```

### Step 3: Install Argo Rollouts Dashboard (Optional)

> **What:** Install Argo Rollouts Dashboard (Optional).
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# Port-forward to dashboard
kubectl argo rollouts dashboard &

# Access at http://localhost:3100
```

## Exercise 2: Blue-Green Deployment

### Step 1: Create Blue-Green Rollout

> **What:** Create Blue-Green Rollout.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
mkdir -p ~/gitops-rollouts/blue-green
cd ~/gitops-rollouts

cat <<EOF > blue-green/namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
  name: rollouts-demo
EOF

cat <<EOF > blue-green/rollout.yaml
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata:
  name: bluegreen-demo
  namespace: rollouts-demo
spec:
  replicas: 3
  revisionHistoryLimit: 2
  
  selector:
    matchLabels:
      app: bluegreen-demo
  
  template:
    metadata:
      labels:
        app: bluegreen-demo
    spec:
      containers:
      - name: app
        image: argoproj/rollouts-demo:blue
        ports:
        - containerPort: 8080
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
  
  strategy:
    blueGreen:
      # Service for active (blue) version
      activeService: bluegreen-active
      # Service for preview (green) version
      previewService: bluegreen-preview
      # Auto-promote after 30 seconds
      autoPromotionEnabled: false
      # Auto-promote time (when enabled)
      autoPromotionSeconds: 30
      # Scale down old RS after promotion
      scaleDownDelaySeconds: 30
      # Pre-promotion analysis
      prePromotionAnalysis:
        templates:
        - templateName: success-rate
        args:
        - name: service-name
          value: bluegreen-preview
EOF

# Active service (production traffic)
cat <<EOF > blue-green/service-active.yaml
apiVersion: v1
kind: Service
metadata:
  name: bluegreen-active
  namespace: rollouts-demo
spec:
  type: ClusterIP
  ports:
  - port: 80
    targetPort: 8080
  selector:
    app: bluegreen-demo
EOF

# Preview service (test traffic)
cat <<EOF > blue-green/service-preview.yaml
apiVersion: v1
kind: Service
metadata:
  name: bluegreen-preview
  namespace: rollouts-demo
spec:
  type: ClusterIP
  ports:
  - port: 80
    targetPort: 8080
  selector:
    app: bluegreen-demo
EOF

# Ingress
cat <<EOF > blue-green/ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: bluegreen-demo
  namespace: rollouts-demo
spec:
  ingressClassName: nginx
  rules:
  - host: bluegreen.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: bluegreen-active
            port:
              number: 80
  # Preview environment
  - host: bluegreen-preview.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: bluegreen-preview
            port:
              number: 80
EOF

kubectl apply -f blue-green/
```

### Step 2: Update and Test Blue-Green Deployment

> **What:** Update and Test Blue-Green Deployment.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# Check current version
kubectl argo rollouts get rollout bluegreen-demo -n rollouts-demo

# Update to green version
kubectl argo rollouts set image bluegreen-demo \
  app=argoproj/rollouts-demo:green \
  -n rollouts-demo

# Watch rollout
kubectl argo rollouts get rollout bluegreen-demo -n rollouts-demo --watch

# Test preview environment
curl http://bluegreen-preview.example.com

# Promote to active (manual)
kubectl argo rollouts promote bluegreen-demo -n rollouts-demo

# Or abort rollout
kubectl argo rollouts abort bluegreen-demo -n rollouts-demo
```

## Exercise 3: Canary Deployment with Traffic Shaping

### Step 1: Create Canary Rollout with NGINX Ingress

> **What:** Create Canary Rollout with NGINX Ingress.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
mkdir -p ~/gitops-rollouts/canary
cd ~/gitops-rollouts

cat <<EOF > canary/rollout.yaml
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata:
  name: canary-demo
  namespace: rollouts-demo
spec:
  replicas: 5
  revisionHistoryLimit: 2
  
  selector:
    matchLabels:
      app: canary-demo
  
  template:
    metadata:
      labels:
        app: canary-demo
    spec:
      containers:
      - name: app
        image: argoproj/rollouts-demo:blue
        ports:
        - containerPort: 8080
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
  
  strategy:
    canary:
      # Traffic routing via NGINX Ingress
      trafficRouting:
        nginx:
          stableIngress: canary-demo
      
      # Canary steps
      steps:
      # Step 1: 10% traffic
      - setWeight: 10
      - pause: {duration: 1m}
      
      # Step 2: 20% traffic with analysis
      - setWeight: 20
      - pause: {duration: 1m}
      - analysis:
          templates:
          - templateName: success-rate
          args:
          - name: service-name
            value: canary-demo
      
      # Step 3: 40% traffic
      - setWeight: 40
      - pause: {duration: 2m}
      
      # Step 4: 60% traffic
      - setWeight: 60
      - pause: {duration: 2m}
      
      # Step 5: 80% traffic with final analysis
      - setWeight: 80
      - pause: {duration: 1m}
      - analysis:
          templates:
          - templateName: success-rate
          - templateName: latency
      
      # Step 6: 100% traffic (full rollout)
      - setWeight: 100
      - pause: {duration: 30s}
EOF

cat <<EOF > canary/service.yaml
apiVersion: v1
kind: Service
metadata:
  name: canary-demo
  namespace: rollouts-demo
spec:
  type: ClusterIP
  ports:
  - port: 80
    targetPort: 8080
  selector:
    app: canary-demo
EOF

cat <<EOF > canary/ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: canary-demo
  namespace: rollouts-demo
spec:
  ingressClassName: nginx
  rules:
  - host: canary.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: canary-demo
            port:
              number: 80
EOF

kubectl apply -f canary/
```

### Step 2: Create Analysis Templates

> **What:** Create Analysis Templates.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
cat <<EOF > canary/analysis-templates.yaml
# Success rate analysis
apiVersion: argoproj.io/v1alpha1
kind: AnalysisTemplate
metadata:
  name: success-rate
  namespace: rollouts-demo
spec:
  args:
  - name: service-name
  - name: prometheus-url
    value: http://prometheus.monitoring.svc.cluster.local:9090
  
  metrics:
  - name: success-rate
    interval: 30s
    successCondition: result >= 0.95
    failureCondition: result < 0.90
    failureLimit: 3
    provider:
      prometheus:
        address: "{{args.prometheus-url}}"
        query: |
          sum(rate(
            http_requests_total{
              service="{{args.service-name}}",
              status=~"2.."
            }[1m]
          )) /
          sum(rate(
            http_requests_total{
              service="{{args.service-name}}"
            }[1m]
          ))
---
# Latency analysis
apiVersion: argoproj.io/v1alpha1
kind: AnalysisTemplate
metadata:
  name: latency
  namespace: rollouts-demo
spec:
  args:
  - name: prometheus-url
    value: http://prometheus.monitoring.svc.cluster.local:9090
  
  metrics:
  - name: p95-latency
    interval: 30s
    successCondition: result < 500
    failureCondition: result >= 1000
    failureLimit: 2
    provider:
      prometheus:
        address: "{{args.prometheus-url}}"
        query: |
          histogram_quantile(0.95,
            sum(rate(
              http_request_duration_seconds_bucket[1m]
            )) by (le)
          ) * 1000
---
# Error rate analysis
apiVersion: argoproj.io/v1alpha1
kind: AnalysisTemplate
metadata:
  name: error-rate
  namespace: rollouts-demo
spec:
  metrics:
  - name: error-rate
    interval: 30s
    successCondition: result < 0.05
    failureCondition: result >= 0.10
    failureLimit: 3
    provider:
      prometheus:
        address: http://prometheus.monitoring.svc.cluster.local:9090
        query: |
          sum(rate(
            http_requests_total{
              status=~"5.."
            }[1m]
          )) /
          sum(rate(
            http_requests_total[1m]
          ))
EOF

kubectl apply -f canary/analysis-templates.yaml
```

### Step 3: Trigger Canary Deployment

> **What:** Trigger Canary Deployment.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# Update image to trigger canary
kubectl argo rollouts set image canary-demo \
  app=argoproj/rollouts-demo:yellow \
  -n rollouts-demo

# Watch canary progression
kubectl argo rollouts get rollout canary-demo -n rollouts-demo --watch

# View analysis results
kubectl get analysisrun -n rollouts-demo

# View detailed analysis
kubectl describe analysisrun <analysisrun-name> -n rollouts-demo

# Manually promote canary (skip pauses)
kubectl argo rollouts promote canary-demo -n rollouts-demo

# Abort canary (rollback)
kubectl argo rollouts abort canary-demo -n rollouts-demo
```

## Exercise 4: Automated Rollback Based on Metrics

### Step 1: Create Rollout with Background Analysis

> **What:** Create Rollout with Background Analysis.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
cat <<EOF > canary/rollout-auto-rollback.yaml
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata:
  name: auto-rollback-demo
  namespace: rollouts-demo
spec:
  replicas: 5
  selector:
    matchLabels:
      app: auto-rollback-demo
  
  template:
    metadata:
      labels:
        app: auto-rollback-demo
    spec:
      containers:
      - name: app
        image: argoproj/rollouts-demo:blue
        ports:
        - containerPort: 8080
  
  strategy:
    canary:
      # Continuous analysis during rollout
      analysis:
        templates:
        - templateName: success-rate
        - templateName: error-rate
        args:
        - name: service-name
          value: auto-rollback-demo
        startingStep: 1  # Start analysis from step 1
      
      steps:
      - setWeight: 10
      - pause: {duration: 2m}
      
      - setWeight: 25
      - pause: {duration: 3m}
      
      - setWeight: 50
      - pause: {duration: 5m}
      
      - setWeight: 75
      - pause: {duration: 5m}
      
      # Analysis runs continuously
      # If metrics fail, auto-rollback occurs
EOF

kubectl apply -f canary/rollout-auto-rollback.yaml
```

### Step 2: Simulate Failed Deployment

> **What:** Simulate Failed Deployment.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# Deploy version with high error rate
kubectl argo rollouts set image auto-rollback-demo \
  app=argoproj/rollouts-demo:bad \
  -n rollouts-demo

# Watch automated rollback when analysis fails
kubectl argo rollouts get rollout auto-rollback-demo -n rollouts-demo --watch

# View failed analysis
kubectl get analysisrun -n rollouts-demo | grep auto-rollback
kubectl describe analysisrun <failed-analysisrun-name> -n rollouts-demo
```

## Exercise 5: A/B Testing with Experiments

### Step 1: Create Experiment

> **What:** Create Experiment.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
cat <<EOF > canary/experiment.yaml
apiVersion: argoproj.io/v1alpha1
kind: Experiment
metadata:
  name: experiment-demo
  namespace: rollouts-demo
spec:
  # Duration of experiment
  duration: 10m
  
  # Progressive canary during experiment
  progressDeadlineSeconds: 600
  
  # Templates to test
  templates:
  - name: baseline
    replicas: 3
    selector:
      matchLabels:
        app: experiment
        version: baseline
    template:
      metadata:
        labels:
          app: experiment
          version: baseline
      spec:
        containers:
        - name: app
          image: argoproj/rollouts-demo:blue
          ports:
          - containerPort: 8080
  
  - name: candidate
    replicas: 1
    selector:
      matchLabels:
        app: experiment
        version: candidate
    template:
      metadata:
        labels:
          app: experiment
          version: candidate
      spec:
        containers:
        - name: app
          image: argoproj/rollouts-demo:yellow
          ports:
          - containerPort: 8080
  
  # Analyze both versions
  analyses:
  - name: baseline-analysis
    templateName: success-rate
    args:
    - name: service-name
      value: experiment-baseline
  
  - name: candidate-analysis
    templateName: success-rate
    args:
    - name: service-name
      value: experiment-candidate
EOF

kubectl apply -f canary/experiment.yaml
```

### Step 2: Monitor Experiment

> **What:** Monitor Experiment.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# Watch experiment
kubectl get experiment experiment-demo -n rollouts-demo --watch

# View analysis results
kubectl get analysisrun -n rollouts-demo | grep experiment

# Cleanup experiment
kubectl delete experiment experiment-demo -n rollouts-demo
```

## Exercise 6: ArgoCD Integration

### Step 1: Create ArgoCD Application for Rollouts

> **What:** Create ArgoCD Application for Rollouts.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: rollouts-demo
  namespace: argocd
spec:
  project: default
  
  source:
    repoURL: https://github.com/yourorg/gitops-rollouts.git
    targetRevision: main
    path: canary
  
  destination:
    server: https://kubernetes.default.svc
    namespace: rollouts-demo
  
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
    
    # Don't sync Rollout status (managed by Rollouts controller)
    managedNamespaceMetadata:
      labels:
        argocd.argoproj.io/managed-by: argocd
EOF
```

### Step 2: Configure Rollout Sync Behavior

> **What:** Configure Rollout Sync Behavior.
> **Why:** This adds progressive delivery tooling before you run canary and blue-green updates.


```bash
# Add annotation to prevent ArgoCD from interfering with Rollout
cat <<EOF > canary/rollout.yaml
apiVersion: argoproj.io/v1alpha1
kind: Rollout
metadata:
  name: canary-demo
  namespace: rollouts-demo
  annotations:
    # ArgoCD will respect Rollout controller
    argocd.argoproj.io/compare-options: IgnoreExtraneous
    argocd.argoproj.io/sync-options: Prune=false
spec:
  # ... rest of spec ...
EOF
```

## Validation

### Verify Progressive Delivery

```bash
# List rollouts
kubectl argo rollouts list rollouts -n rollouts-demo

# Get rollout status
kubectl argo rollouts get rollout canary-demo -n rollouts-demo

# View rollout history
kubectl argo rollouts history rollout canary-demo -n rollouts-demo

# View analysis runs
kubectl get analysisruns -n rollouts-demo

# Test traffic distribution
for i in {1..100}; do
  curl -s http://canary.example.com | grep color
done | sort | uniq -c
```

### Troubleshooting

```bash
# View rollout events
kubectl describe rollout canary-demo -n rollouts-demo

# View controller logs
kubectl logs -n argo-rollouts -l app.kubernetes.io/name=argo-rollouts --tail=50

# View analysis run details
kubectl get analysisrun <name> -n rollouts-demo -o yaml

# Restart failed rollout
kubectl argo rollouts restart rollout canary-demo -n rollouts-demo
```

## Key Learnings

1. **Blue-green deployments** - Zero-downtime switch between versions
2. **Canary deployments** - Gradual traffic shifting with validation
3. **Metric-based decisions** - Automated promotion/rollback
4. **Analysis templates** - Reusable metric queries
5. **Experiments** - A/B testing capabilities
6. **Traffic shaping** - Ingress-based traffic splitting
7. **Automated rollback** - Self-healing deployments

## References

- [Argo Rollouts Documentation](https://argoproj.github.io/argo-rollouts/)
- [Progressive Delivery](https://www.weave.works/blog/what-is-progressive-delivery-all-about)
- [Canary Deployments](https://martinfowler.com/bliki/CanaryRelease.html)
