# Module 01: Kubernetes Foundation

## Overview

This module establishes the foundational knowledge and skills required to work with Kubernetes in an enterprise environment. You'll learn core Kubernetes concepts, resource management, and Role-Based Access Control (RBAC) that form the basis for all subsequent modules.

## Learning Objectives

By the end of this module, you will be able to:

- Understand Kubernetes architecture and core components
- Deploy and manage basic Kubernetes resources
- Implement Resource Quotas and Limit Ranges for governance
- Configure RBAC policies for secure access control
- Set up a local Kubernetes development environment
- Use kubectl effectively for cluster management

## Prerequisites

- Basic understanding of containers and Docker
- Familiarity with YAML syntax
- Command-line proficiency
- Installed tools: `kubectl`, `docker`, `kind` or `minikube`

## Module Content

### 1. Kubernetes Architecture

**Control Plane Components:**
- **API Server**: Central management point for all cluster operations
- **etcd**: Distributed key-value store for cluster state
- **Scheduler**: Assigns pods to nodes based on resource requirements
- **Controller Manager**: Runs controller processes (deployments, replicasets, etc.)
- **Cloud Controller Manager**: Integrates with cloud provider APIs

**Node Components:**
- **kubelet**: Ensures containers are running in pods
- **kube-proxy**: Maintains network rules for pod communication
- **Container Runtime**: Runs containers (containerd, CRI-O, etc.)

### 2. Core Kubernetes Resources

#### Namespaces
Logical isolation of resources within a cluster.

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: development
  labels:
    environment: dev
```

**Use Cases:**
- Separating environments (dev, staging, prod)
- Multi-tenancy
- Resource isolation and quotas

#### Pods
The smallest deployable unit in Kubernetes.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: nginx-pod
spec:
  containers:
  - name: nginx
    image: nginx:1.25
    ports:
    - containerPort: 80
```

**Best Practices:**
- Don't deploy pods directly; use Deployments or StatefulSets
- Define resource requests and limits
- Use readiness and liveness probes
- Follow the single-responsibility principle

#### Deployments
Declarative updates for Pods and ReplicaSets.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
spec:
  replicas: 3
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:1.25
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
```

**Key Features:**
- Rolling updates with zero downtime
- Rollback capability
- Scaling (manual and automatic via HPA)
- Self-healing

#### Services
Expose applications running in pods.

**Service Types:**
- **ClusterIP**: Internal cluster communication (default)
- **NodePort**: Exposes service on each node's IP at a static port
- **LoadBalancer**: Provisions external load balancer (cloud providers)
- **ExternalName**: Maps service to DNS name

```yaml
apiVersion: v1
kind: Service
metadata:
  name: nginx-service
spec:
  selector:
    app: nginx
  ports:
  - protocol: TCP
    port: 80
    targetPort: 80
  type: ClusterIP
```

#### ConfigMaps and Secrets
Decouple configuration from container images.

**ConfigMap** (non-sensitive data):
```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  database_url: "postgresql://db:5432/myapp"
  log_level: "info"
```

**Secret** (sensitive data):
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: app-secrets
type: Opaque
data:
  password: cGFzc3dvcmQxMjM=  # base64 encoded
```

**Usage in Pod:**
```yaml
env:
  - name: DATABASE_URL
    valueFrom:
      configMapKeyRef:
        name: app-config
        key: database_url
  - name: DB_PASSWORD
    valueFrom:
      secretKeyRef:
        name: app-secrets
        key: password
```

### 3. Resource Management

#### Resource Requests and Limits

**Requests**: Guaranteed resources for a container
**Limits**: Maximum resources a container can use

```yaml
resources:
  requests:
    cpu: 100m        # 0.1 CPU core
    memory: 128Mi
  limits:
    cpu: 500m        # 0.5 CPU core
    memory: 512Mi
```

**Best Practices:**
- Always set requests for predictable scheduling
- Set limits to prevent resource exhaustion
- Requests ≤ Limits
- Monitor actual usage to tune values

#### Resource Quotas
Limit aggregate resource consumption per namespace.

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: development
spec:
  hard:
    requests.cpu: "10"
    requests.memory: 20Gi
    limits.cpu: "20"
    limits.memory: 40Gi
    persistentvolumeclaims: "10"
    services.loadbalancers: "2"
```

**Enforces:**
- Total CPU/memory requests and limits
- Number of objects (pods, services, PVCs, etc.)
- Storage capacity

#### Limit Ranges
Set default and constrain resource requests/limits.

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: limit-range
  namespace: development
spec:
  limits:
  - max:
      cpu: "2"
      memory: "4Gi"
    min:
      cpu: "100m"
      memory: "128Mi"
    default:
      cpu: "500m"
      memory: "512Mi"
    defaultRequest:
      cpu: "200m"
      memory: "256Mi"
    type: Container
```

### 4. Role-Based Access Control (RBAC)

RBAC restricts access to Kubernetes resources based on roles.

#### Core RBAC Resources

**Role**: Grants permissions within a namespace
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  namespace: development
  name: pod-reader
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list", "watch"]
```

**ClusterRole**: Grants permissions cluster-wide
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: secret-reader
rules:
- apiGroups: [""]
  resources: ["secrets"]
  verbs: ["get", "list"]
```

**RoleBinding**: Binds Role to subjects (users, groups, service accounts)
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods
  namespace: development
subjects:
- kind: User
  name: jane
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: pod-reader
  apiGroup: rbac.authorization.k8s.io
```

**ClusterRoleBinding**: Binds ClusterRole cluster-wide
```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: read-secrets-global
subjects:
- kind: Group
  name: security-team
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: secret-reader
  apiGroup: rbac.authorization.k8s.io
```

#### Service Accounts
Identity for processes running in pods.

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app-service-account
  namespace: development
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: app-sa-binding
  namespace: development
subjects:
- kind: ServiceAccount
  name: app-service-account
  namespace: development
roleRef:
  kind: Role
  name: pod-reader
  apiGroup: rbac.authorization.k8s.io
```

**Using in Pod:**
```yaml
spec:
  serviceAccountName: app-service-account
  containers:
  - name: app
    image: myapp:1.0
```

#### RBAC Best Practices

1. **Principle of Least Privilege**: Grant minimum necessary permissions
2. **Use Service Accounts**: Don't use default service account
3. **Namespace Isolation**: Use Roles over ClusterRoles when possible
4. **Audit Regularly**: Review and update RBAC policies
5. **Test Permissions**: Use `kubectl auth can-i`

```bash
# Check if you can create deployments
kubectl auth can-i create deployments

# Check as another user
kubectl auth can-i list secrets --as=jane --namespace=development

# Check for service account
kubectl auth can-i get pods --as=system:serviceaccount:development:app-sa
```

### 5. Horizontal Pod Autoscaler (HPA)

Automatically scales pods based on metrics.

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: nginx-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: nginx-deployment
  minReplicas: 2
  maxReplicas: 10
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
```

**Requirements:**
- Metrics Server must be installed
- Pods must have resource requests defined

### 6. Labels and Selectors

Labels organize and select Kubernetes objects.

```yaml
metadata:
  labels:
    app: frontend
    environment: production
    version: v1.2.3
    tier: web
```

**Selector Types:**
```bash
# Equality-based
kubectl get pods -l app=frontend
kubectl get pods -l environment!=development

# Set-based
kubectl get pods -l 'environment in (production, staging)'
kubectl get pods -l 'tier notin (cache, queue)'
kubectl get pods -l 'version'  # Has label 'version'
```

**Best Practices:**
- Use consistent labeling scheme
- Include: app, environment, version, component/tier
- Use labels for service selectors, network policies, RBAC

### 7. Health Checks

#### Liveness Probe
Determines if container is alive; restarts if fails.

```yaml
livenessProbe:
  httpGet:
    path: /healthz
    port: 8080
  initialDelaySeconds: 30
  periodSeconds: 10
  timeoutSeconds: 5
  failureThreshold: 3
```

#### Readiness Probe
Determines if container is ready to serve traffic.

```yaml
readinessProbe:
  httpGet:
    path: /ready
    port: 8080
  initialDelaySeconds: 5
  periodSeconds: 5
  timeoutSeconds: 3
  failureThreshold: 3
```

#### Startup Probe
For slow-starting containers.

```yaml
startupProbe:
  httpGet:
    path: /startup
    port: 8080
  initialDelaySeconds: 0
  periodSeconds: 10
  failureThreshold: 30  # 5 minutes max
```

**Probe Types:**
- HTTP GET
- TCP Socket
- Exec (command)

## Hands-On Labs

### Lab 1: High Availability Cluster Setup
See `labs/01-foundation/lab-01-cluster-setup/`

**Objectives:**
- Deploy HA Kubernetes cluster with KinD
- Configure multi-control-plane setup
- Verify cluster health and redundancy
- Test failover scenarios

### Lab 2: Deploy Sample Application
See `labs/01-foundation/lab-02-deploy-app/`

**Objectives:**
- Create namespace
- Deploy application with ConfigMap and Secret
- Expose via Service
- Configure HPA

### Lab 3: Resource Management
See `labs/01-foundation/lab-03-resource-management/`

**Objectives:**
- Apply Resource Quotas
- Configure Limit Ranges
- Test resource constraints
- Monitor resource usage

### Lab 4: RBAC Configuration
See `labs/01-foundation/lab-04-rbac/`

**Objectives:**
- Create Roles and RoleBindings
- Create Service Account
- Test permissions
- Implement least privilege

### Lab 5: Advanced Scheduling
See `labs/01-foundation/lab-05-scheduling/`

**Objectives:**
- Configure node affinity and node selectors
- Apply taints and tolerations
- Implement pod affinity and anti-affinity
- Use topology spread constraints
- Create priority classes

## Quick Reference

### Essential kubectl Commands

```bash
# Cluster info
kubectl cluster-info
kubectl get nodes
kubectl top nodes

# Namespace operations
kubectl create namespace dev
kubectl get namespaces
kubectl config set-context --current --namespace=dev

# Resource management
kubectl get all -n <namespace>
kubectl describe pod <pod-name>
kubectl logs <pod-name> -f
kubectl exec -it <pod-name> -- /bin/bash

# Apply configurations
kubectl apply -f manifest.yaml
kubectl delete -f manifest.yaml
kubectl diff -f manifest.yaml

# Scaling
kubectl scale deployment nginx --replicas=5
kubectl autoscale deployment nginx --min=2 --max=10 --cpu-percent=70

# Rolling updates
kubectl set image deployment/nginx nginx=nginx:1.26
kubectl rollout status deployment/nginx
kubectl rollout undo deployment/nginx

# Debug
kubectl get events --sort-by='.lastTimestamp'
kubectl describe node <node-name>
kubectl port-forward pod/<pod-name> 8080:80
```

## Best Practices Summary

1. **Resource Management**
   - Always set resource requests and limits
   - Use ResourceQuotas for namespace governance
   - Monitor actual usage and adjust

2. **Security**
   - Implement RBAC with least privilege
   - Use ServiceAccounts for pod identity
   - Never use default service account in production
   - Rotate credentials regularly

3. **Reliability**
   - Use health checks (liveness, readiness, startup)
   - Configure HPA for scalability
   - Set appropriate replica counts
   - Use anti-affinity for high availability

4. **Configuration**
   - Use ConfigMaps for configuration
   - Use Secrets for sensitive data
   - Never hardcode configuration in images
   - Use environment-specific namespaces

5. **Observability**
   - Use consistent labels
   - Add meaningful annotations
   - Implement logging and monitoring
   - Use descriptive names

## Common Issues and Solutions

### Issue: Pod stuck in Pending state
**Causes:**
- Insufficient resources
- No nodes match selector
- PVC not bound

**Solutions:**
```bash
kubectl describe pod <pod-name>  # Check events
kubectl get nodes -o wide
kubectl get pvc
```

### Issue: ImagePullBackOff
**Causes:**
- Invalid image name/tag
- Authentication required
- Image doesn't exist

**Solutions:**
```bash
kubectl describe pod <pod-name>
# Check imagePullSecrets if private registry
```

### Issue: CrashLoopBackOff
**Causes:**
- Application error
- Missing configuration
- Failed health checks

**Solutions:**
```bash
kubectl logs <pod-name> --previous
kubectl describe pod <pod-name>
# Check liveness probe configuration
```

### Issue: Service not accessible
**Causes:**
- Wrong selector
- Port mismatch
- Network policy blocking

**Solutions:**
```bash
kubectl get endpoints <service-name>
kubectl describe service <service-name>
# Verify selector matches pod labels
```

## Additional Resources

- [Official Kubernetes Documentation](https://kubernetes.io/docs/)
- [Kubernetes API Reference](https://kubernetes.io/docs/reference/kubernetes-api/)
- [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)
- [Kubernetes Best Practices](https://kubernetes.io/docs/concepts/configuration/overview/)

## Next Steps

After completing this module, proceed to:
- **Module 02: Networking** - Learn about Services, Ingress, and Network Policies
- **Module 03: Security** - Deep dive into Pod Security, Vault integration
- **Module 04: Observability** - Implement monitoring and logging

## Workshop Resources

- Sample manifests: `resources/01-foundation/`
- Automation scripts: `scripts/01-foundation/`
- Hands-on labs: `labs/01-foundation/`
- Projects: `projects/01-foundation/`
