# Module 08: Advanced Topics

## Overview

Explore advanced Kubernetes patterns including multi-tenancy, virtual clusters, operators, and platform engineering.

## Learning Objectives

- Deploy virtual clusters with vCluster
- Build custom operators with Operator SDK
- Implement advanced multi-tenancy
- Configure Cluster API for infrastructure
- Deploy Crossplane for infrastructure as code
- Understand platform engineering patterns

## Topics Covered

### 1. vCluster - Virtual Clusters

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: tenant-vcluster
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: vc-tenant
  namespace: tenant-vcluster
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: vc-tenant
  namespace: tenant-vcluster
subjects:
- kind: ServiceAccount
  name: vc-tenant
  namespace: tenant-vcluster
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
```

### 2. Custom Operators

```go
// Custom Resource Definition
type MyApp struct {
    metav1.TypeMeta   `json:",inline"`
    metav1.ObjectMeta `json:"metadata,omitempty"`
    Spec   MyAppSpec   `json:"spec,omitempty"`
    Status MyAppStatus `json:"status,omitempty"`
}

type MyAppSpec struct {
    Replicas int32  `json:"replicas"`
    Version  string `json:"version"`
}
```

### 3. Crossplane

```yaml
apiVersion: database.aws.crossplane.io/v1beta1
kind: RDSInstance
metadata:
  name: production-db
spec:
  forProvider:
    region: us-east-1
    dbInstanceClass: db.t3.micro
    masterUsername: admin
    engine: postgres
    engineVersion: "13.7"
    skipFinalSnapshotBeforeDeletion: true
  writeConnectionSecretToRef:
    namespace: production
    name: db-conn
```

## Labs

1. **[Lab 01: vCluster](../../labs/08-advanced-topics/lab-01-vcluster)** - Virtual clusters
2. **[Lab 02: Custom Operator](../../labs/08-advanced-topics/lab-02-operator)** - Build operator
3. **[Lab 03: Cluster API](../../labs/08-advanced-topics/lab-03-cluster-api)** - Cluster lifecycle
4. **[Lab 04: Crossplane](../../labs/08-advanced-topics/lab-04-crossplane)** - Infrastructure as code
5. **[Lab 05: Platform Engineering](../../labs/08-advanced-topics/lab-05-platform)** - Self-service platform

## Projects

1. **[Self-Service Platform](../../projects/08-advanced-topics/project-01-platform)** - Complete platform
2. **[Custom Operator](../../projects/08-advanced-topics/project-02-operator)** - Production operator
3. **[Platform Engineering](../../projects/08-advanced-topics/project-03-engineering)** - Enterprise platform

## Capstone Project

**Build a Complete Enterprise Platform** integrating all modules:
- HA multi-cluster architecture
- Zero-trust networking
- Comprehensive security
- Full observability
- Service mesh
- GitOps deployment
- Automated DR
- Self-service capabilities

---

**Congratulations on completing the Enterprise Kubernetes Workshop!**