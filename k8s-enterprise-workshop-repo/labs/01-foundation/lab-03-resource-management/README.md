# Lab 03: Resource Management

## Objective
Configure Resource Quotas and Limit Ranges to manage cluster resource allocation and prevent resource exhaustion.

## Duration
45-60 minutes

## Prerequisites
- Completed Lab 01 and Lab 02
- kubectl configured with cluster access
- Understanding of CPU and memory units in Kubernetes

## Learning Outcomes
- Create and apply Resource Quotas
- Configure Limit Ranges for containers
- Understand resource requests vs limits
- Test resource constraints
- Monitor resource usage with metrics-server
- Handle resource quota violations

## Architecture

```
┌──────────────────────────────────────────────────┐
│         Namespace: resource-demo                 │
│                                                  │
│  ┌────────────────────────────────────────────┐ │
│  │        ResourceQuota                       │ │
│  │  - CPU: 2 cores (requests/limits)          │ │
│  │  - Memory: 4Gi (requests/limits)           │ │
│  │  - Pods: 10                                │ │
│  │  - Services: 5                             │ │
│  └────────────────────────────────────────────┘ │
│                                                  │
│  ┌────────────────────────────────────────────┐ │
│  │        LimitRange                          │ │
│  │  - Default CPU: 100m-500m                  │ │
│  │  - Default Memory: 128Mi-512Mi             │ │
│  │  - Max CPU per container: 1 core           │ │
│  │  - Max Memory per container: 1Gi           │ │
│  └────────────────────────────────────────────┘ │
│                                                  │
│         Deployments constrained by above         │
│                                                  │
└──────────────────────────────────────────────────┘
```

## Understanding Resource Units

**CPU:**
- `1` = 1 CPU core (1 vCPU, 1 hyperthread)
- `100m` = 100 millicores = 0.1 CPU
- `500m` = 0.5 CPU

**Memory:**
- `128Mi` = 128 Mebibytes (1Mi = 1024 KiB)
- `1Gi` = 1 Gibibyte (1Gi = 1024 MiB)
- Can also use `M` (Megabytes) and `G` (Gigabytes)

## Step-by-Step Instructions

### Step 1: Create Test Namespace

> **What:** Create Test Namespace.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


```bash
# Create namespace
kubectl create namespace resource-demo

# Set as current namespace
kubectl config set-context --current --namespace=resource-demo
```

### Step 2: Create ResourceQuota

> **What:** Create ResourceQuota.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


ResourceQuota limits aggregate resource consumption per namespace.

```yaml
# resource-quota.yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: resource-demo
spec:
  hard:
    # Compute resources
    requests.cpu: "2"
    requests.memory: 4Gi
    limits.cpu: "4"
    limits.memory: 8Gi
    
    # Object counts
    pods: "10"
    services: "5"
    configmaps: "10"
    persistentvolumeclaims: "4"
    secrets: "10"
    
    # Storage
    requests.storage: "50Gi"
```

```bash
kubectl apply -f resource-quota.yaml

# View quota
kubectl get resourcequota -n resource-demo
kubectl describe resourcequota compute-quota -n resource-demo
```

Expected output:
```
Name:                   compute-quota
Namespace:              resource-demo
Resource                Used  Hard
--------                ----  ----
configmaps              0     10
limits.cpu              0     4
limits.memory           0     8Gi
persistentvolumeclaims  0     4
pods                    0     10
requests.cpu            0     2
requests.memory         0     4Gi
requests.storage        0     50Gi
secrets                 1     10
services                0     5
```

### Step 3: Create LimitRange

> **What:** Create LimitRange.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


LimitRange sets default requests/limits and enforces min/max constraints.

```yaml
# limit-range.yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: resource-limits
  namespace: resource-demo
spec:
  limits:
  # Container limits
  - type: Container
    max:
      cpu: "1"
      memory: 1Gi
    min:
      cpu: 50m
      memory: 64Mi
    default:
      cpu: 500m
      memory: 512Mi
    defaultRequest:
      cpu: 100m
      memory: 128Mi
    maxLimitRequestRatio:
      cpu: 4
      memory: 4
  
  # Pod limits (sum of all containers)
  - type: Pod
    max:
      cpu: "2"
      memory: 2Gi
  
  # PersistentVolumeClaim limits
  - type: PersistentVolumeClaim
    max:
      storage: 10Gi
    min:
      storage: 1Gi
```

```bash
kubectl apply -f limit-range.yaml

# View limit range
kubectl get limitrange -n resource-demo
kubectl describe limitrange resource-limits -n resource-demo
```

### Step 4: Deploy Application Without Resource Specs

> **What:** Deploy Application Without Resource Specs.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


Now that LimitRange is configured, containers without explicit resources get defaults.

```yaml
# app-no-resources.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-no-resources
  namespace: resource-demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: app-no-resources
  template:
    metadata:
      labels:
        app: app-no-resources
    spec:
      containers:
      - name: nginx
        image: nginx:alpine
        ports:
        - containerPort: 80
        # No resources specified - will get defaults from LimitRange
```

```bash
kubectl apply -f app-no-resources.yaml

# Check applied resources (should have defaults from LimitRange)
kubectl get deployment app-no-resources -n resource-demo -o yaml | grep -A 10 resources

# Check quota usage
kubectl describe resourcequota compute-quota -n resource-demo
```

### Step 5: Deploy Application With Explicit Resources

> **What:** Deploy Application With Explicit Resources.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


```yaml
# app-with-resources.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-with-resources
  namespace: resource-demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: app-with-resources
  template:
    metadata:
      labels:
        app: app-with-resources
    spec:
      containers:
      - name: app
        image: nginx:alpine
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: 200m
            memory: 256Mi
          limits:
            cpu: 500m
            memory: 512Mi
```

```bash
kubectl apply -f app-with-resources.yaml

# Check quota usage (should increase)
kubectl describe resourcequota compute-quota -n resource-demo
```

### Step 6: Test Resource Quota Limits

> **What:** Test Resource Quota Limits.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


Try to exceed the quota limits.

```yaml
# app-exceed-quota.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-exceed-quota
  namespace: resource-demo
spec:
  replicas: 5  # This will likely exceed quota
  selector:
    matchLabels:
      app: app-exceed-quota
  template:
    metadata:
      labels:
        app: app-exceed-quota
    spec:
      containers:
      - name: app
        image: nginx:alpine
        resources:
          requests:
            cpu: 500m
            memory: 1Gi
          limits:
            cpu: 1
            memory: 2Gi
```

```bash
kubectl apply -f app-exceed-quota.yaml

# Check deployment status (may show insufficient quota errors)
kubectl describe deployment app-exceed-quota -n resource-demo

# Check events
kubectl get events -n resource-demo --sort-by='.lastTimestamp' | grep quota

# Check ReplicaSet
kubectl get rs -n resource-demo
kubectl describe rs -n resource-demo | grep -A 5 Error
```

### Step 7: Test LimitRange Constraints

> **What:** Test LimitRange Constraints.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


Try to create a pod that violates LimitRange constraints.

**Pod exceeding max CPU:**
```yaml
# pod-exceed-limits.yaml
apiVersion: v1
kind: Pod
metadata:
  name: pod-exceed-limits
  namespace: resource-demo
spec:
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 2  # Exceeds LimitRange max of 1 CPU
        memory: 512Mi
      limits:
        cpu: 2
        memory: 512Mi
```

```bash
kubectl apply -f pod-exceed-limits.yaml
# Should fail with error like: "cpu max limit is 1"

# Check the error
kubectl get events -n resource-demo --sort-by='.lastTimestamp' | tail -5
```

**Pod with excessive limit/request ratio:**
```yaml
# pod-bad-ratio.yaml
apiVersion: v1
kind: Pod
metadata:
  name: pod-bad-ratio
  namespace: resource-demo
spec:
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 500m  # Ratio of 5:1 exceeds maxLimitRequestRatio of 4
        memory: 512Mi
```

```bash
kubectl apply -f pod-bad-ratio.yaml
# Should fail with ratio violation
```

### Step 8: Monitor Resource Usage

> **What:** Monitor Resource Usage.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


```bash
# View current resource usage
kubectl top nodes
kubectl top pods -n resource-demo

# View quota usage
kubectl get resourcequota -n resource-demo -o yaml

# Calculate percentage used
kubectl describe resourcequota compute-quota -n resource-demo
```

### Step 9: Create Scoped ResourceQuota

> **What:** Create Scoped ResourceQuota.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


Create quotas for different priority classes.

```yaml
# priority-class.yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: high-priority
value: 1000
globalDefault: false
description: "High priority workloads"
---
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: low-priority
value: 100
globalDefault: false
description: "Low priority workloads"
```

```bash
kubectl apply -f priority-class.yaml

# Create scoped quota
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: high-priority-quota
  namespace: resource-demo
spec:
  hard:
    requests.cpu: "1"
    requests.memory: 2Gi
  scopeSelector:
    matchExpressions:
    - operator: In
      scopeName: PriorityClass
      values: ["high-priority"]
EOF
```

**Deploy high-priority pod:**
```yaml
# high-priority-pod.yaml
apiVersion: v1
kind: Pod
metadata:
  name: high-priority-pod
  namespace: resource-demo
spec:
  priorityClassName: high-priority
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 200m
        memory: 256Mi
      limits:
        cpu: 500m
        memory: 512Mi
```

```bash
kubectl apply -f high-priority-pod.yaml

# Check scoped quota
kubectl describe resourcequota high-priority-quota -n resource-demo
```

### Step 10: Resource Cleanup Strategies

> **What:** Resource Cleanup Strategies.
> **Why:** This sets namespace-level resource guardrails before you deploy workloads that need quotas and defaults.


**List all resources in namespace:**
```bash
kubectl get all -n resource-demo
kubectl api-resources --verbs=list --namespaced -o name | \
  xargs -n 1 kubectl get --show-kind --ignore-not-found -n resource-demo
```

**Delete resources to free quota:**
```bash
# Delete specific deployment
kubectl delete deployment app-exceed-quota -n resource-demo

# Check quota after deletion
kubectl describe resourcequota compute-quota -n resource-demo
```

## Validation

Verify the following:

- [ ] ResourceQuota `compute-quota` is created and active
- [ ] LimitRange `resource-limits` is configured
- [ ] Deployments without resources get defaults from LimitRange
- [ ] Quota shows correct usage (used/hard)
- [ ] Attempting to exceed quota fails gracefully
- [ ] Pods violating LimitRange constraints are rejected
- [ ] `kubectl top` shows resource usage
- [ ] Scoped quota works for priority classes

## Cleanup

```bash
# Delete namespace (removes all resources)
kubectl delete namespace resource-demo

# Reset context namespace
kubectl config set-context --current --namespace=default
```

## Troubleshooting

### Issue: Pods not starting due to quota
```bash
# Check quota status
kubectl describe resourcequota -n resource-demo

# Check events
kubectl get events -n resource-demo --sort-by='.lastTimestamp'

# List current usage
kubectl get pods -n resource-demo -o custom-columns=\
NAME:.metadata.name,\
CPU_REQ:.spec.containers[*].resources.requests.cpu,\
MEM_REQ:.spec.containers[*].resources.requests.memory
```

### Issue: Quota not updating after deletion
```bash
# Quotas update asynchronously; wait a moment
sleep 5
kubectl describe resourcequota -n resource-demo

# Force refresh by retrieving quota
kubectl get resourcequota -n resource-demo -o yaml
```

### Issue: Unexpected default resources
```bash
# Check LimitRange
kubectl describe limitrange resource-limits -n resource-demo

# Verify pod resources after creation
kubectl get pod <pod-name> -n resource-demo -o yaml | grep -A 10 resources
```

## Best Practices

1. **Always set resource requests** for predictable scheduling
2. **Set limits** to prevent resource monopolization
3. **Use LimitRange** to enforce defaults and constraints
4. **Monitor quota usage** to prevent deployment failures
5. **Set realistic quotas** based on actual workload requirements
6. **Use separate namespaces** for different teams/environments
7. **Implement resource budgets** per team or project
8. **Monitor with Prometheus** for trend analysis

## Key Takeaways

1. **Requests** are used for scheduling; **limits** prevent overconsumption
2. **ResourceQuota** limits total resources in a namespace
3. **LimitRange** sets defaults and constrains individual resources
4. **Quotas are enforced** at admission time (pod creation)
5. **LimitRange defaults** apply when resources are not specified
6. **Scoped quotas** enable fine-grained resource management
7. **Monitoring is essential** to tune quotas appropriately

## Resource Sizing Guidelines

| Workload Type | CPU Request | CPU Limit | Memory Request | Memory Limit |
|---------------|-------------|-----------|----------------|--------------|
| Small web app | 100m        | 500m      | 128Mi          | 512Mi        |
| API server    | 200m        | 1000m     | 256Mi          | 1Gi          |
| Background job| 100m        | 2000m     | 512Mi          | 2Gi          |
| Database      | 500m        | 2000m     | 1Gi            | 4Gi          |
| Cache (Redis) | 100m        | 500m      | 256Mi          | 1Gi          |

## Additional Challenges

1. **Create tiered namespaces**: dev (small quota), staging (medium), prod (large)
2. **Implement resource reservation**: Reserve 20% of quota for critical workloads
3. **Set up alerts**: Alert when quota usage exceeds 80%
4. **Calculate pod density**: Determine max pods per node given resource constraints
5. **Test OOM scenarios**: Create pod that exceeds memory limits

## Next Lab

Proceed to **[Lab 04: RBAC Configuration](../lab-04-rbac)** to learn about Role-Based Access Control.

---

**Questions?** Review the [module documentation](../../docs/01-foundation/README.md) or consult the [troubleshooting guide](../../docs/TROUBLESHOOTING.md).
