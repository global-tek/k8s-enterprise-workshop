# Lab 04: RBAC Configuration

## Objective
Implement Role-Based Access Control (RBAC) to secure cluster access with least privilege principles.

## Duration
60-75 minutes

## Prerequisites
- Completed Labs 01-03
- kubectl configured with cluster admin access
- Understanding of Kubernetes authentication and authorization
- Basic knowledge of certificates and kubeconfig files

## Learning Outcomes
- Understand RBAC components (Roles, ClusterRoles, RoleBindings, ClusterRoleBindings)
- Create ServiceAccounts for applications
- Configure user access with certificates
- Implement least privilege access patterns
- Test and validate permissions
- Audit RBAC configurations

## RBAC Architecture

```
┌─────────────────────────────────────────────────────────┐
│                   API Server                            │
│            (Authentication → Authorization)             │
└────────────┬────────────────────────────┬───────────────┘
             │                            │
   ┌─────────▼─────────┐        ┌────────▼────────┐
   │   ClusterRole     │        │      Role       │
   │  (cluster-wide)   │        │  (namespaced)   │
   └─────────┬─────────┘        └────────┬────────┘
             │                            │
   ┌─────────▼──────────┐       ┌────────▼─────────┐
   │ ClusterRoleBinding │       │   RoleBinding    │
   │  (binds to users)  │       │ (binds to users) │
   └─────────┬──────────┘       └────────┬─────────┘
             │                            │
             └────────────┬───────────────┘
                          │
                ┌─────────▼─────────┐
                │  User/Group/SA    │
                └───────────────────┘
```

## Step-by-Step Instructions

### Step 1: Create Test Namespace

> **What:** Create Test Namespace.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


```bash
# Create namespace for RBAC demo
kubectl create namespace rbac-demo

# Create another namespace for cross-namespace testing
kubectl create namespace rbac-test
```

### Step 2: Create ServiceAccount

> **What:** Create ServiceAccount.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


ServiceAccounts provide identities for pods.

```yaml
# serviceaccount.yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app-service-account
  namespace: rbac-demo
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: read-only-sa
  namespace: rbac-demo
```

```bash
kubectl apply -f serviceaccount.yaml

# View service account
kubectl get sa -n rbac-demo
kubectl describe sa app-service-account -n rbac-demo

# Service account automatically creates a secret with token
kubectl get secrets -n rbac-demo
```

### Step 3: Create Role (Namespace-Scoped)

> **What:** Create Role (Namespace-Scoped).
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


Roles grant permissions within a specific namespace.

```yaml
# role-pod-reader.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader
  namespace: rbac-demo
rules:
- apiGroups: [""]
  resources: ["pods", "pods/log"]
  verbs: ["get", "list", "watch"]
- apiGroups: [""]
  resources: ["pods/status"]
  verbs: ["get"]
```

```yaml
# role-pod-manager.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-manager
  namespace: rbac-demo
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: [""]
  resources: ["pods/log"]
  verbs: ["get", "list"]
- apiGroups: ["apps"]
  resources: ["deployments"]
  verbs: ["get", "list", "watch", "create", "update", "patch"]
```

```bash
kubectl apply -f role-pod-reader.yaml
kubectl apply -f role-pod-manager.yaml

# View roles
kubectl get roles -n rbac-demo
kubectl describe role pod-reader -n rbac-demo
```

### Step 4: Create RoleBinding

> **What:** Create RoleBinding.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


RoleBindings bind Roles to subjects (users, groups, or service accounts).

```yaml
# rolebinding-read-only.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods-binding
  namespace: rbac-demo
subjects:
- kind: ServiceAccount
  name: read-only-sa
  namespace: rbac-demo
roleRef:
  kind: Role
  name: pod-reader
  apiGroup: rbac.authorization.k8s.io
```

```yaml
# rolebinding-app-manager.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: manage-pods-binding
  namespace: rbac-demo
subjects:
- kind: ServiceAccount
  name: app-service-account
  namespace: rbac-demo
roleRef:
  kind: Role
  name: pod-manager
  apiGroup: rbac.authorization.k8s.io
```

```bash
kubectl apply -f rolebinding-read-only.yaml
kubectl apply -f rolebinding-app-manager.yaml

# View role bindings
kubectl get rolebindings -n rbac-demo
kubectl describe rolebinding read-pods-binding -n rbac-demo
```

### Step 5: Create ClusterRole (Cluster-Wide)

> **What:** Create ClusterRole (Cluster-Wide).
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


ClusterRoles grant permissions across all namespaces.

```yaml
# clusterrole-node-reader.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: node-reader
rules:
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["get", "list", "watch"]
- apiGroups: [""]
  resources: ["nodes/status"]
  verbs: ["get"]
```

```yaml
# clusterrole-namespace-admin.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: namespace-admin
rules:
- apiGroups: [""]
  resources: ["namespaces"]
  verbs: ["get", "list", "watch", "create", "delete"]
- apiGroups: [""]
  resources: ["resourcequotas", "limitranges"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
```

```bash
kubectl apply -f clusterrole-node-reader.yaml
kubectl apply -f clusterrole-namespace-admin.yaml

# View cluster roles (including built-in ones)
kubectl get clusterroles | grep -E '(node-reader|namespace-admin|admin|edit|view)'
```

**Important Built-in ClusterRoles:**
- `cluster-admin`: Full cluster access
- `admin`: Full access within namespace
- `edit`: Read/write access (no RBAC changes)
- `view`: Read-only access

### Step 6: Create ClusterRoleBinding

> **What:** Create ClusterRoleBinding.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


ClusterRoleBindings bind ClusterRoles to subjects cluster-wide.

```yaml
# clusterrolebinding-node-reader.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: read-nodes-global
subjects:
- kind: ServiceAccount
  name: app-service-account
  namespace: rbac-demo
roleRef:
  kind: ClusterRole
  name: node-reader
  apiGroup: rbac.authorization.k8s.io
```

```bash
kubectl apply -f clusterrolebinding-node-reader.yaml

# View cluster role bindings
kubectl get clusterrolebindings | grep read-nodes-global
kubectl describe clusterrolebinding read-nodes-global
```

### Step 7: Test Permissions with kubectl auth

> **What:** Test Permissions with kubectl auth.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


```bash
# Check if service account can list pods in rbac-demo namespace
kubectl auth can-i list pods \
  --as=system:serviceaccount:rbac-demo:read-only-sa \
  -n rbac-demo
# Output: yes

# Check if service account can delete pods (should be no)
kubectl auth can-i delete pods \
  --as=system:serviceaccount:rbac-demo:read-only-sa \
  -n rbac-demo
# Output: no

# Check if app-service-account can create deployments
kubectl auth can-i create deployments \
  --as=system:serviceaccount:rbac-demo:app-service-account \
  -n rbac-demo
# Output: yes

# Check if service account can access different namespace (should be no)
kubectl auth can-i list pods \
  --as=system:serviceaccount:rbac-demo:read-only-sa \
  -n rbac-test
# Output: no

# Check cluster-level permissions
kubectl auth can-i list nodes \
  --as=system:serviceaccount:rbac-demo:app-service-account
# Output: yes (due to ClusterRoleBinding)
```

### Step 8: Create User Certificate (Simulated User)

> **What:** Create User Certificate (Simulated User).
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


Create a user named "developer" with certificate-based auth.

```bash
# Create private key
openssl genrsa -out developer.key 2048

# Create certificate signing request
openssl req -new -key developer.key -out developer.csr -subj "/CN=developer/O=dev-team"

# Create CertificateSigningRequest in Kubernetes
cat <<EOF | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: developer-csr
spec:
  request: $(cat developer.csr | base64 | tr -d '\n')
  signerName: kubernetes.io/kube-apiserver-client
  usages:
  - client auth
EOF

# Approve the CSR (as cluster admin)
kubectl certificate approve developer-csr

# Get the signed certificate
kubectl get csr developer-csr -o jsonpath='{.status.certificate}' | base64 -d > developer.crt

# Create kubeconfig for developer
kubectl config set-credentials developer \
  --client-certificate=developer.crt \
  --client-key=developer.key \
  --embed-certs=true

# Add context for developer
kubectl config set-context developer-context \
  --cluster=kind-enterprise-ha \
  --user=developer \
  --namespace=rbac-demo
```

### Step 9: Grant Permissions to Developer User

> **What:** Grant Permissions to Developer User.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


```yaml
# rolebinding-developer.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: developer-edit
  namespace: rbac-demo
subjects:
- kind: User
  name: developer
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: edit  # Built-in ClusterRole
  apiGroup: rbac.authorization.k8s.io
```

```bash
kubectl apply -f rolebinding-developer.yaml

# Test developer permissions
kubectl auth can-i create pods --as=developer -n rbac-demo
# Output: yes

kubectl auth can-i delete namespaces --as=developer
# Output: no
```

### Step 10: Use ServiceAccount in Pod

> **What:** Use ServiceAccount in Pod.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


Deploy a pod that uses the ServiceAccount.

```yaml
# pod-with-sa.yaml
apiVersion: v1
kind: Pod
metadata:
  name: pod-with-sa
  namespace: rbac-demo
spec:
  serviceAccountName: read-only-sa
  containers:
  - name: kubectl
    image: bitnami/kubectl:latest
    command: ["sleep", "3600"]
```

```bash
kubectl apply -f pod-with-sa.yaml

# Exec into pod and test permissions
kubectl exec -it pod-with-sa -n rbac-demo -- bash

# Inside the pod:
# List pods (should work)
kubectl get pods

# Try to delete pods (should fail)
kubectl delete pod pod-with-sa
# Output: Error from server (Forbidden)

# Try to list nodes (should fail - no ClusterRole bound)
kubectl get nodes
# Output: Error from server (Forbidden)

# Exit pod
exit
```

### Step 11: Aggregate ClusterRoles

> **What:** Aggregate ClusterRoles.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


Create ClusterRoles that aggregate permissions.

```yaml
# clusterrole-aggregated.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitoring-reader
  labels:
    rbac.example.com/aggregate-to-monitoring: "true"
rules:
- apiGroups: [""]
  resources: ["pods", "services", "endpoints"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitoring-metrics
  labels:
    rbac.example.com/aggregate-to-monitoring: "true"
rules:
- apiGroups: ["metrics.k8s.io"]
  resources: ["pods", "nodes"]
  verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitoring-aggregated
aggregationRule:
  clusterRoleSelectors:
  - matchLabels:
      rbac.example.com/aggregate-to-monitoring: "true"
rules: []  # Automatically populated by aggregation
```

```bash
kubectl apply -f clusterrole-aggregated.yaml

# View aggregated rules
kubectl describe clusterrole monitoring-aggregated
```

### Step 12: Audit RBAC Configuration

> **What:** Audit RBAC Configuration.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


```bash
# List all service accounts
kubectl get sa --all-namespaces

# List all roles
kubectl get roles --all-namespaces

# List all role bindings
kubectl get rolebindings --all-namespaces

# List all cluster roles (filter custom)
kubectl get clusterroles | grep -v system

# List all cluster role bindings
kubectl get clusterrolebindings | grep -v system

# Find what a service account can do
kubectl auth can-i --list \
  --as=system:serviceaccount:rbac-demo:app-service-account \
  -n rbac-demo

# Find who can delete pods in a namespace
kubectl get rolebindings,clusterrolebindings \
  --all-namespaces -o json | \
  jq -r '.items[] | select(.roleRef.name=="pod-manager") | .metadata.name'
```

### Step 13: Create Custom Namespace Admin

> **What:** Create Custom Namespace Admin.
> **Why:** This creates the identities and bindings needed to test least-privilege access patterns safely.


Create a user that can admin a specific namespace only.

```yaml
# namespace-admin-binding.yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: dev-admin
  namespace: rbac-demo
subjects:
- kind: User
  name: developer
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: ClusterRole
  name: admin  # Built-in ClusterRole with full namespace control
  apiGroup: rbac.authorization.k8s.io
```

```bash
kubectl apply -f namespace-admin-binding.yaml

# Test developer can now manage RBAC in the namespace
kubectl auth can-i create roles --as=developer -n rbac-demo
# Output: yes

kubectl auth can-i create rolebindings --as=developer -n rbac-demo
# Output: yes

# But cannot access other namespaces
kubectl auth can-i create roles --as=developer -n rbac-test
# Output: no
```

## Validation

Verify the following:

- [ ] ServiceAccounts created in rbac-demo namespace
- [ ] Roles define permissions correctly
- [ ] RoleBindings link roles to service accounts
- [ ] ClusterRoles grant cluster-wide permissions
- [ ] `kubectl auth can-i` shows correct permissions
- [ ] read-only-sa can list pods but cannot delete
- [ ] app-service-account can create deployments
- [ ] Pod using ServiceAccount has correct permissions
- [ ] Developer user can access rbac-demo namespace only

## Cleanup

```bash
# Delete CSR
kubectl delete csr developer-csr

# Delete certificate files
rm developer.key developer.csr developer.crt

# Delete namespaces
kubectl delete namespace rbac-demo rbac-test

# Delete cluster roles and bindings
kubectl delete clusterrole node-reader namespace-admin monitoring-reader monitoring-metrics monitoring-aggregated
kubectl delete clusterrolebinding read-nodes-global

# Remove developer from kubeconfig
kubectl config delete-user developer
kubectl config delete-context developer-context
```

## Troubleshooting

### Issue: Permission denied errors
```bash
# Check if role exists
kubectl get role <role-name> -n <namespace>

# Check if rolebinding exists
kubectl get rolebinding -n <namespace>

# Verify subject in rolebinding
kubectl describe rolebinding <binding-name> -n <namespace>

# Test specific permission
kubectl auth can-i <verb> <resource> --as=<user> -n <namespace>
```

### Issue: ClusterRole not working
```bash
# Verify ClusterRole exists
kubectl get clusterrole <name>

# Check ClusterRoleBinding
kubectl get clusterrolebinding | grep <name>

# Verify subjects
kubectl describe clusterrolebinding <binding-name>
```

### Issue: ServiceAccount token not working
```bash
# Get token
kubectl get secret -n <namespace>
kubectl describe secret <sa-token-secret> -n <namespace>

# In Kubernetes 1.24+, tokens are not auto-created:
kubectl create token <sa-name> -n <namespace>
```

## Best Practices

1. **Least Privilege**: Grant minimum permissions required
2. **Use Built-in Roles**: Leverage `admin`, `edit`, `view` when possible
3. **Namespace Isolation**: Use Roles instead of ClusterRoles when possible
4. **ServiceAccounts for Pods**: Never use default ServiceAccount for apps
5. **Regular Audits**: Review RBAC configurations periodically
6. **Avoid Wildcards**: Be specific with resources and verbs
7. **Document Permissions**: Maintain RBAC documentation
8. **Test Permissions**: Always use `kubectl auth can-i`

## RBAC Verbs Reference

| Verb | Description |
|------|-------------|
| `get` | Get a specific resource |
| `list` | List resources of a type |
| `watch` | Watch for changes to resources |
| `create` | Create new resources |
| `update` | Update existing resources (PUT) |
| `patch` | Patch existing resources (PATCH) |
| `delete` | Delete specific resources |
| `deletecollection` | Delete collections of resources |

## Common RBAC Patterns

**Read-Only Access:**
```yaml
verbs: ["get", "list", "watch"]
```

**Full Access (No Delete):**
```yaml
verbs: ["get", "list", "watch", "create", "update", "patch"]
```

**Full Admin:**
```yaml
verbs: ["*"]
resources: ["*"]
apiGroups: ["*"]
```

## Key Takeaways

1. **RBAC is default** authorization mode in Kubernetes
2. **Roles are namespaced**, ClusterRoles are cluster-wide
3. **RoleBindings can reference ClusterRoles** within a namespace
4. **ServiceAccounts provide pod identity**
5. **Built-in roles** cover common use cases
6. **Aggregation** simplifies complex permission management
7. **Always test** with `kubectl auth can-i`

## Additional Challenges

1. **Create CI/CD ServiceAccount**: Grant permissions for deployments only
2. **Multi-team RBAC**: Create roles for different teams with namespace isolation
3. **Read-only cluster viewer**: Grant cluster-wide read access
4. **Temporary access**: Use token with expiration for external service
5. **RBAC visualizer**: Use tools like `rbac-lookup` or `kubectl-who-can`

## Next Lab

Proceed to **[Lab 05: Advanced Scheduling](../lab-05-scheduling)** to learn about node affinity, taints, and tolerations.

---

**Questions?** Review the [module documentation](../../docs/01-foundation/README.md) or consult the [troubleshooting guide](../../docs/TROUBLESHOOTING.md).
