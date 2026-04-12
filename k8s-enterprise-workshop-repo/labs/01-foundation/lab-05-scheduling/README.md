# Lab 05: Advanced Scheduling

## Objective
Master advanced pod scheduling techniques including node affinity, taints, tolerations, pod affinity/anti-affinity, and priority classes.

## Duration
60-75 minutes

## Prerequisites
- Completed Labs 01-04
- kubectl configured with cluster admin access
- Understanding of Kubernetes scheduler basics
- Multi-node cluster (minimum 3 worker nodes)

## Learning Outcomes
- Use node selectors for basic node selection
- Configure node affinity (required and preferred)
- Apply taints and tolerations
- Implement pod affinity and anti-affinity
- Create and use priority classes
- Understand topology spread constraints
- Debug scheduling issues

## Scheduling Architecture

```
┌──────────────────────────────────────────────────┐
│              Kubernetes Scheduler                │
│                                                  │
│  1. Filtering  → 2. Scoring → 3. Binding        │
│    (Predicates)   (Priorities)   (Assignment)   │
└────────────┬─────────────────────────────────────┘
             │
     ┌───────▼────────┐
     │  Node Selection│
     │   Strategy     │
     └───────┬────────┘
             │
   ┌─────────┴─────────────────┐
   │                           │
┌──▼────────┐          ┌───────▼──────┐
│ Affinity  │          │   Taints/    │
│ Rules     │          │  Tolerations │
└───────────┘          └──────────────┘
```

## Step-by-Step Instructions

### Step 1: Label Nodes

> **What:** Label Nodes.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Label nodes to enable node selection.

```bash
# View current nodes
kubectl get nodes

# Label nodes with different characteristics
kubectl label nodes enterprise-ha-worker node-type=compute
kubectl label nodes enterprise-ha-worker2 node-type=memory-optimized
kubectl label nodes enterprise-ha-worker3 node-type=storage

# Add zone labels (simulating multi-AZ)
kubectl label nodes enterprise-ha-worker topology.kubernetes.io/zone=us-east-1a
kubectl label nodes enterprise-ha-worker2 topology.kubernetes.io/zone=us-east-1b
kubectl label nodes enterprise-ha-worker3 topology.kubernetes.io/zone=us-east-1c

# Add additional labels
kubectl label nodes enterprise-ha-worker disktype=ssd
kubectl label nodes enterprise-ha-worker2 disktype=nvme
kubectl label nodes enterprise-ha-worker3 disktype=hdd

# View labels
kubectl get nodes --show-labels
```

### Step 2: NodeSelector (Simple Node Selection)

> **What:** NodeSelector (Simple Node Selection).
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Deploy pods to specific nodes using nodeSelector.

```yaml
# pod-nodeselector.yaml
apiVersion: v1
kind: Pod
metadata:
  name: pod-on-ssd
  namespace: default
spec:
  nodeSelector:
    disktype: ssd
  containers:
  - name: nginx
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
```

```bash
kubectl apply -f pod-nodeselector.yaml

# Verify pod placement
kubectl get pod pod-on-ssd -o wide

# Should be on enterprise-ha-worker (labeled disktype=ssd)
```

### Step 3: Node Affinity (Advanced Node Selection)

> **What:** Node Affinity (Advanced Node Selection).
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Node affinity provides more expressive node selection.

**Required Node Affinity (hard constraint):**
```yaml
# pod-node-affinity-required.yaml
apiVersion: v1
kind: Pod
metadata:
  name: pod-required-affinity
spec:
  affinity:
    nodeAffinity:
      requiredDuringSchedulingIgnoredDuringExecution:
        nodeSelectorTerms:
        - matchExpressions:
          - key: node-type
            operator: In
            values:
            - compute
            - memory-optimized
          - key: disktype
            operator: NotIn
            values:
            - hdd
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
```

**Preferred Node Affinity (soft constraint):**
```yaml
# pod-node-affinity-preferred.yaml
apiVersion: v1
kind: Pod
metadata:
  name: pod-preferred-affinity
spec:
  affinity:
    nodeAffinity:
      preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 80
        preference:
          matchExpressions:
          - key: disktype
            operator: In
            values:
            - nvme
      - weight: 20
        preference:
          matchExpressions:
          - key: node-type
            operator: In
            values:
            - memory-optimized
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
```

```bash
kubectl apply -f pod-node-affinity-required.yaml
kubectl apply -f pod-node-affinity-preferred.yaml

# Check placement
kubectl get pods -o wide
```

**Node Affinity Operators:**
- `In`: Label value must be in the list
- `NotIn`: Label value must not be in the list
- `Exists`: Label must exist (value doesn't matter)
- `DoesNotExist`: Label must not exist
- `Gt`: Label value greater than (numeric)
- `Lt`: Label value less than (numeric)

### Step 4: Taints and Tolerations

> **What:** Taints and Tolerations.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Taints repel pods; tolerations allow pods to be scheduled on tainted nodes.

**Apply taints to nodes:**
```bash
# NoSchedule: Don't schedule new pods without toleration
kubectl taint nodes enterprise-ha-worker dedicated=gpu:NoSchedule

# NoExecute: Evict existing pods without toleration
kubectl taint nodes enterprise-ha-worker2 maintenance=true:NoExecute

# PreferNoSchedule: Avoid scheduling but not strict
kubectl taint nodes enterprise-ha-worker3 experimental=true:PreferNoSchedule

# View taints
kubectl describe nodes | grep -i taint
```

**Pod with tolerations:**
```yaml
# pod-with-tolerations.yaml
apiVersion: v1
kind: Pod
metadata:
  name: gpu-pod
spec:
  tolerations:
  - key: "dedicated"
    operator: "Equal"
    value: "gpu"
    effect: "NoSchedule"
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
```

**Tolerate any value:**
```yaml
# pod-tolerate-any.yaml
apiVersion: v1
kind: Pod
metadata:
  name: maintenance-pod
spec:
  tolerations:
  - key: "maintenance"
    operator: "Exists"  # Tolerates any value
    effect: "NoExecute"
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
```

```bash
kubectl apply -f pod-with-tolerations.yaml
kubectl apply -f pod-tolerate-any.yaml

# Verify pods scheduled on tainted nodes
kubectl get pods -o wide

# Remove taints (for cleanup)
kubectl taint nodes enterprise-ha-worker dedicated:NoSchedule-
kubectl taint nodes enterprise-ha-worker2 maintenance:NoExecute-
kubectl taint nodes enterprise-ha-worker3 experimental:PreferNoSchedule-
```

### Step 5: Pod Affinity

> **What:** Pod Affinity.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Pod affinity schedules pods together on the same node/zone.

**Co-locate with other pods:**
```yaml
# deployment-cache.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: redis-cache
spec:
  replicas: 2
  selector:
    matchLabels:
      app: redis
  template:
    metadata:
      labels:
        app: redis
        tier: cache
    spec:
      containers:
      - name: redis
        image: redis:7-alpine
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
---
# Web app with pod affinity to redis
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
        tier: frontend
    spec:
      affinity:
        podAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - redis
            topologyKey: kubernetes.io/hostname
      containers:
      - name: nginx
        image: nginx:alpine
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
```

```bash
kubectl apply -f deployment-cache.yaml

# Check pod placement (web pods should be on same nodes as redis)
kubectl get pods -o wide -l 'app in (redis,web)'
```

### Step 6: Pod Anti-Affinity

> **What:** Pod Anti-Affinity.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Pod anti-affinity spreads pods across nodes/zones.

**Spread pods across nodes:**
```yaml
# deployment-high-availability.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ha-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: ha-app
  template:
    metadata:
      labels:
        app: ha-app
    spec:
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - ha-app
            topologyKey: kubernetes.io/hostname
      containers:
      - name: app
        image: nginx:alpine
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
```

**Preferred anti-affinity (soft spread):**
```yaml
# deployment-soft-spread.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: soft-spread-app
spec:
  replicas: 5
  selector:
    matchLabels:
      app: soft-spread
  template:
    metadata:
      labels:
        app: soft-spread
    spec:
      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 100
            podAffinityTerm:
              labelSelector:
                matchExpressions:
                - key: app
                  operator: In
                  values:
                  - soft-spread
              topologyKey: kubernetes.io/hostname
      containers:
      - name: app
        image: nginx:alpine
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
```

```bash
kubectl apply -f deployment-high-availability.yaml
kubectl apply -f deployment-soft-spread.yaml

# Verify spreading
kubectl get pods -o wide -l app=ha-app
kubectl get pods -o wide -l app=soft-spread
```

### Step 7: Topology Spread Constraints

> **What:** Topology Spread Constraints.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


More fine-grained control over pod distribution.

```yaml
# deployment-topology-spread.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: topology-spread-demo
spec:
  replicas: 6
  selector:
    matchLabels:
      app: spread-demo
  template:
    metadata:
      labels:
        app: spread-demo
    spec:
      topologySpreadConstraints:
      - maxSkew: 1
        topologyKey: topology.kubernetes.io/zone
        whenUnsatisfiable: DoNotSchedule
        labelSelector:
          matchLabels:
            app: spread-demo
      - maxSkew: 2
        topologyKey: kubernetes.io/hostname
        whenUnsatisfiable: ScheduleAnyway
        labelSelector:
          matchLabels:
            app: spread-demo
      containers:
      - name: app
        image: nginx:alpine
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
```

```bash
kubectl apply -f deployment-topology-spread.yaml

# Check distribution
kubectl get pods -l app=spread-demo -o wide

# Count pods per node
kubectl get pods -l app=spread-demo -o wide | awk '{print $7}' | sort | uniq -c
```

**Topology Spread Parameters:**
- `maxSkew`: Maximum difference in pod count between topology domains
- `topologyKey`: Label key defining topology domain
- `whenUnsatisfiable`: `DoNotSchedule` (hard) or `ScheduleAnyway` (soft)

### Step 8: Priority Classes

> **What:** Priority Classes.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Priority classes determine pod scheduling order.

```yaml
# priority-classes.yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: critical-priority
value: 1000000
globalDefault: false
description: "Critical system workloads"
---
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: high-priority
value: 10000
globalDefault: false
description: "High priority business workloads"
---
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: low-priority
value: 100
globalDefault: false
description: "Low priority batch jobs"
preemptionPolicy: Never  # Don't preempt other pods
```

```bash
kubectl apply -f priority-classes.yaml

# View priority classes
kubectl get priorityclasses
```

**Deploy pods with different priorities:**
```yaml
# pods-with-priority.yaml
apiVersion: v1
kind: Pod
metadata:
  name: critical-pod
spec:
  priorityClassName: critical-priority
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: low-priority-pod
spec:
  priorityClassName: low-priority
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
```

```bash
kubectl apply -f pods-with-priority.yaml

# Check priority
kubectl get pods -o custom-columns=\
NAME:.metadata.name,\
PRIORITY:.spec.priorityClassName,\
PRIORITY_VALUE:.spec.priority
```

**Test preemption:**
```bash
# Fill up cluster with low-priority pods
kubectl create deployment low-pri-load --image=nginx:alpine --replicas=20
kubectl patch deployment low-pri-load -p \
  '{"spec":{"template":{"spec":{"priorityClassName":"low-priority"}}}}'

# Wait for scheduling
kubectl wait --for=condition=ready pod -l app=low-pri-load --timeout=120s

# Create high-priority pod (may preempt low-priority pods)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: high-priority-pod
spec:
  priorityClassName: high-priority
  containers:
  - name: app
    image: nginx:alpine
    resources:
      requests:
        cpu: 500m
        memory: 512Mi
EOF

# Check if low-priority pods were evicted
kubectl get events --sort-by='.lastTimestamp' | grep -i preempt
```

### Step 9: Debugging Scheduling Issues

> **What:** Debugging Scheduling Issues.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


**Check why a pod is not scheduled:**
```bash
# Create a pod that cannot be scheduled
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: unschedulable-pod
spec:
  nodeSelector:
    nonexistent-label: "true"
  containers:
  - name: app
    image: nginx:alpine
EOF

# Check pod status
kubectl get pod unschedulable-pod
# Status: Pending

# Describe pod to see events
kubectl describe pod unschedulable-pod

# Look for scheduling failures
kubectl get events --field-selector involvedObject.name=unschedulable-pod

# Delete test pod
kubectl delete pod unschedulable-pod
```

**View scheduler logs:**
```bash
# Find scheduler pod
kubectl get pods -n kube-system -l component=kube-scheduler

# View logs
kubectl logs -n kube-system kube-scheduler-<node-name> --tail=50
```

### Step 10: Combined Scheduling Strategies

> **What:** Combined Scheduling Strategies.
> **Why:** This prepares node labels and scheduler constraints so placement decisions can be tested intentionally.


Deploy a production-like application with multiple constraints.

```yaml
# production-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: production-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: prod-app
      tier: backend
  template:
    metadata:
      labels:
        app: prod-app
        tier: backend
    spec:
      # Priority
      priorityClassName: high-priority
      
      # Topology spread
      topologySpreadConstraints:
      - maxSkew: 1
        topologyKey: topology.kubernetes.io/zone
        whenUnsatisfiable: DoNotSchedule
        labelSelector:
          matchLabels:
            app: prod-app
      
      # Node affinity
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
            - matchExpressions:
              - key: node-type
                operator: In
                values:
                - compute
                - memory-optimized
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 50
            preference:
              matchExpressions:
              - key: disktype
                operator: In
                values:
                - ssd
                - nvme
        
        # Pod anti-affinity (spread across nodes)
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchExpressions:
              - key: app
                operator: In
                values:
                - prod-app
            topologyKey: kubernetes.io/hostname
      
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
kubectl apply -f production-deployment.yaml

# Verify scheduling meets all constraints
kubectl get pods -l app=prod-app -o wide
```

## Validation

Verify the following:

- [ ] NodeSelector schedules pods on correct nodes
- [ ] Node affinity (required) enforces hard constraints
- [ ] Node affinity (preferred) influences scheduling
- [ ] Taints prevent pod scheduling
- [ ] Tolerations allow scheduling on tainted nodes
- [ ] Pod affinity co-locates related pods
- [ ] Pod anti-affinity spreads pods across nodes
- [ ] Topology spread distributes pods evenly
- [ ] Priority classes affect scheduling order
- [ ] High-priority pods can preempt low-priority pods

## Cleanup

```bash
# Delete deployments
kubectl delete deployment redis-cache web-app ha-app soft-spread-app \
  topology-spread-demo low-pri-load production-app

# Delete pods
kubectl delete pod pod-on-ssd pod-required-affinity pod-preferred-affinity \
  gpu-pod maintenance-pod critical-pod low-priority-pod high-priority-pod

# Delete priority classes
kubectl delete priorityclass critical-priority high-priority low-priority

# Remove node labels
kubectl label nodes enterprise-ha-worker node-type- disktype- topology.kubernetes.io/zone-
kubectl label nodes enterprise-ha-worker2 node-type- disktype- topology.kubernetes.io/zone-
kubectl label nodes enterprise-ha-worker3 node-type- disktype- topology.kubernetes.io/zone-
```

## Troubleshooting

### Issue: Pod stuck in Pending
```bash
# Describe pod
kubectl describe pod <pod-name>

# Check events
kubectl get events --sort-by='.lastTimestamp'

# Verify node labels
kubectl get nodes --show-labels

# Check resource availability
kubectl describe nodes | grep -A 5 "Allocated resources"
```

### Issue: Pod not respecting affinity
```bash
# Verify affinity configuration
kubectl get pod <pod-name> -o yaml | grep -A 20 affinity

# Check matching pods/nodes
kubectl get nodes -l <label-key>=<label-value>
kubectl get pods -l <label-key>=<label-value> -o wide
```

### Issue: Preemption not working
```bash
# Check priority values
kubectl get priorityclasses

# Verify pod priority
kubectl get pod <pod-name> -o jsonpath='{.spec.priority}'

# Check preemption events
kubectl get events | grep -i preempt
```

## Best Practices

1. **Start simple**: Use nodeSelector before moving to node affinity
2. **Prefer soft constraints**: Use preferred over required when possible
3. **Combine strategies**: Use multiple scheduling features together
4. **Test thoroughly**: Verify scheduling in test environments first
5. **Monitor**: Track scheduling latency and failures
6. **Document constraints**: Clearly document why scheduling rules exist
7. **Use topology spread**: Prefer over anti-affinity for even distribution
8. **Reserve priorities**: Don't overuse high priorities

## Key Takeaways

1. **NodeSelector** is simplest, node affinity is more flexible
2. **Taints** repel pods, **tolerations** allow scheduling
3. **Pod affinity** co-locates, **anti-affinity** spreads
4. **Topology spread** provides fine-grained distribution control
5. **Priority classes** enable QoS and preemption
6. **Constraints are evaluated** during scheduling, not rescheduling
7. **Multiple constraints** are AND'ed together

## Scheduling Decision Flow

```
1. Filter Nodes
   ├─ Node Selector
   ├─ Node Affinity (required)
   ├─ Taints/Tolerations
   ├─ Pod Affinity (required)
   └─ Resource Availability

2. Score Nodes
   ├─ Node Affinity (preferred)
   ├─ Pod Affinity (preferred)
   ├─ Topology Spread
   └─ Resource Balance

3. Select Best Node
   └─ Highest Score

4. Bind Pod to Node
```

## Additional Challenges

1. **Multi-region simulation**: Label nodes as different regions and distribute globally
2. **GPU scheduling**: Simulate GPU nodes with taints and schedule ML workloads
3. **Maintenance windows**: Use taints to drain nodes for maintenance
4. **Custom scheduler**: Deploy a second scheduler with different policies
5. **Descheduler**: Install and configure descheduler for rebalancing

## Next Steps

Congratulations! You've completed Module 01: Foundation. You should now:

1. Review the [Module 01 Documentation](../../docs/01-foundation/README.md)
2. Proceed to **[Module 02: Networking](../../labs/02-networking)** to learn about CNI, Ingress, and Network Policies

---

**Questions?** Review the [module documentation](../../docs/01-foundation/README.md) or consult the [troubleshooting guide](../../docs/TROUBLESHOOTING.md).
