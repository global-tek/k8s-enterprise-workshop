# Module 01: Foundation

## Overview

This module establishes the foundation for enterprise Kubernetes deployments. You'll learn cluster architecture, high availability configurations, storage management, and resource governance.

## Learning Objectives

By the end of this module, you will:
- Understand Kubernetes architecture and components
- Deploy highly available multi-node clusters
- Configure advanced scheduling with taints, tolerations, and affinity
- Implement persistent storage with CSI drivers
- Manage resource quotas and limit ranges
- Configure RBAC for secure access control
- Understand etcd architecture and operations
- Implement namespace isolation patterns

## Topics Covered

### 1. Kubernetes Architecture Deep Dive
- **Control Plane Components**
  - API Server: Authentication, authorization, admission control
  - etcd: Distributed consensus and data storage
  - Scheduler: Pod placement decisions
  - Controller Manager: Reconciliation loops
  
- **Worker Node Components**
  - Kubelet: Pod lifecycle management
  - Container Runtime: CRI, containerd, CRI-O
  - Kube-proxy: Service networking

- **Add-ons and Extensions**
  - CoreDNS for service discovery
  - CNI plugins for networking
  - CSI drivers for storage

### 2. High Availability Configurations

#### HA Control Plane
- Multiple API servers behind load balancer
- etcd cluster (3 or 5 nodes for production)
- Stacked vs. external etcd topology
- Control plane upgrade strategies

#### Worker Node HA
- Node redundancy patterns
- Pod disruption budgets
- Cluster autoscaling
- Node maintenance procedures

### 3. Cluster Deployment Options

#### KinD (Kubernetes in Docker)
**Pros**: Fast, reproducible, ideal for CI/CD and local dev
**Cons**: Not for production, resource constraints
**Use Cases**: Development, testing, learning

```yaml
# kind-ha-cluster.yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
- role: control-plane
- role: control-plane
- role: worker
- role: worker
- role: worker
```

#### kubeadm
**Pros**: Production-ready, flexible, official tool
**Cons**: Manual setup, infrastructure required
**Use Cases**: On-premises, bare metal, custom configurations

#### Managed Kubernetes (EKS/GKE/AKS)
**Pros**: Managed control plane, automated updates, integrations
**Cons**: Vendor lock-in, cost, less control
**Use Cases**: Cloud deployments, rapid deployment

### 4. Advanced Scheduling

#### Node Selectors
Simple key-value matching for pod placement:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: gpu-pod
spec:
  nodeSelector:
    gpu: "true"
  containers:
  - name: app
    image: myapp:latest
```

#### Node Affinity
More expressive node selection:
```yaml
affinity:
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/arch
          operator: In
          values:
          - amd64
          - arm64
    preferredDuringSchedulingIgnoredDuringExecution:
    - weight: 1
      preference:
        matchExpressions:
        - key: disk-type
          operator: In
          values:
          - ssd
```

#### Pod Affinity/Anti-Affinity
Control pod co-location:
```yaml
# Anti-affinity: spread replicas across nodes
affinity:
  podAntiAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
    - labelSelector:
        matchExpressions:
        - key: app
          operator: In
          values:
          - web
      topologyKey: kubernetes.io/hostname
```

#### Taints and Tolerations
Dedicated nodes for specific workloads:
```bash
# Taint a node
kubectl taint nodes node1 key=value:NoSchedule

# Pod tolerates the taint
tolerations:
- key: "key"
  operator: "Equal"
  value: "value"
  effect: "NoSchedule"
```

### 5. Storage Management

#### Persistent Volumes (PV) and Claims (PVC)
```yaml
# PersistentVolumeClaim
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: app-data
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 10Gi
  storageClassName: fast-ssd
```

#### Storage Classes
Dynamic provisioning configuration:
```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast-ssd
provisioner: kubernetes.io/aws-ebs
parameters:
  type: gp3
  iops: "3000"
  throughput: "125"
reclaimPolicy: Retain
allowVolumeExpansion: true
volumeBindingMode: WaitForFirstConsumer
```

#### CSI Drivers
- Local Path Provisioner (development)
- NFS CSI Driver
- Rook-Ceph (distributed storage)
- Cloud provider CSI (EBS, GCE PD, Azure Disk)

### 6. Resource Management

#### Resource Requests and Limits
```yaml
resources:
  requests:
    memory: "64Mi"
    cpu: "250m"
  limits:
    memory: "128Mi"
    cpu: "500m"
```

**Best Practices**:
- Always set requests for scheduling efficiency
- Set limits to prevent resource exhaustion
- Monitor actual usage to right-size
- Use vertical pod autoscaling for automation

#### LimitRange
Enforce resource constraints per namespace:
```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: resource-limits
  namespace: dev
spec:
  limits:
  - max:
      cpu: "2"
      memory: "4Gi"
    min:
      cpu: "100m"
      memory: "64Mi"
    default:
      cpu: "500m"
      memory: "256Mi"
    defaultRequest:
      cpu: "200m"
      memory: "128Mi"
    type: Container
```

#### ResourceQuota
Limit total resource consumption per namespace:
```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: namespace-quota
  namespace: dev
spec:
  hard:
    requests.cpu: "10"
    requests.memory: "20Gi"
    limits.cpu: "20"
    limits.memory: "40Gi"
    persistentvolumeclaims: "10"
    pods: "50"
    services: "20"
```

### 7. RBAC (Role-Based Access Control)

#### Service Accounts
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app-sa
  namespace: production
```

#### Role and RoleBinding (namespace-scoped)
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader
  namespace: dev
rules:
- apiGroups: [""]
  resources: ["pods", "pods/log"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods
  namespace: dev
subjects:
- kind: ServiceAccount
  name: app-sa
  namespace: dev
roleRef:
  kind: Role
  name: pod-reader
  apiGroup: rbac.authorization.k8s.io
```

#### ClusterRole and ClusterRoleBinding (cluster-wide)
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: node-reader
rules:
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["get", "list", "watch"]
```

### 8. etcd Operations

#### Backup
```bash
ETCDCTL_API=3 etcdctl snapshot save snapshot.db \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key
```

#### Restore
```bash
ETCDCTL_API=3 etcdctl snapshot restore snapshot.db \
  --data-dir=/var/lib/etcd-restore
```

#### Health Check
```bash
ETCDCTL_API=3 etcdctl endpoint health \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key
```

## Labs

1. **[Lab 01: HA Cluster Setup](../../labs/01-foundation/lab-01-cluster-setup)** - Deploy a multi-node HA cluster with KinD
2. **[Lab 02: Advanced Scheduling](../../labs/01-foundation/lab-02-scheduling)** - Configure node affinity, taints, and tolerations
3. **[Lab 03: Storage Configuration](../../labs/01-foundation/lab-03-storage)** - Set up persistent storage with CSI
4. **[Lab 04: Resource Management](../../labs/01-foundation/lab-04-resources)** - Implement quotas and limits
5. **[Lab 05: RBAC Configuration](../../labs/01-foundation/lab-05-rbac)** - Configure role-based access control

## Projects

1. **[Multi-Tenant Cluster](../../projects/01-foundation/project-01-multitenant)** - Build a secure multi-tenant cluster with namespace isolation
2. **[HA Cluster with External etcd](../../projects/01-foundation/project-02-ha-etcd)** - Deploy production-grade HA cluster
3. **[Custom Scheduler](../../projects/01-foundation/project-03-scheduler)** - Create a custom scheduler for specialized workloads

## Assessment

Test your knowledge:
- Explain the difference between stacked and external etcd topology
- When would you use taints vs. node affinity?
- How do resource requests affect scheduling?
- What's the difference between Role and ClusterRole?
- Describe a DR strategy for etcd

## Additional Resources

### Official Documentation
- [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/)
- [Scheduling and Eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/)
- [Storage](https://kubernetes.io/docs/concepts/storage/)
- [RBAC](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

### Recommended Reading
- "Managing Kubernetes" by Brendan Burns and Craig Tracey
- CNCF Kubernetes and Cloud Native Associate (KCNA) study guide

### Tools
- [kubectl cheat sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)
- [k9s](https://k9scli.io/) - Terminal UI for Kubernetes
- [Lens](https://k8slens.dev/) - Kubernetes IDE

## Next Steps

Once you've completed this module, proceed to:
- **[Module 02: Networking](../02-networking/README.md)** - Dive into Kubernetes networking, CNI, and service mesh foundations

---

**Need Help?** Check the [troubleshooting guide](../../docs/TROUBLESHOOTING.md) or open an issue.
