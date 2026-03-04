# Project 01: Multi-Tenant Kubernetes Platform

## Project Overview

Build a production-grade, secure multi-tenant Kubernetes platform with namespace isolation, resource governance, RBAC, and automated provisioning. This project integrates all concepts from Module 01 into a realistic enterprise scenario.

## Business Scenario

Your organization needs a shared Kubernetes platform for multiple development teams. Each team requires:
- Isolated namespaces with resource quotas
- Role-based access control (developers, viewers, admins)
- Automatic resource limit enforcement
- Network isolation between tenants
- Centralized monitoring and logging
- Self-service tenant provisioning

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│              Multi-Tenant Kubernetes Cluster                │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │   Tenant A   │  │   Tenant B   │  │   Tenant C   │     │
│  ├──────────────┤  ├──────────────┤  ├──────────────┤     │
│  │ Namespace:   │  │ Namespace:   │  │ Namespace:   │     │
│  │  - dev-a     │  │  - dev-b     │  │  - dev-c     │     │
│  │  - staging-a │  │  - staging-b │  │  - staging-c │     │
│  │  - prod-a    │  │  - prod-b    │  │  - prod-c    │     │
│  │              │  │              │  │              │     │
│  │ Resources:   │  │ Resources:   │  │ Resources:   │     │
│  │  - Quotas    │  │  - Quotas    │  │  - Quotas    │     │
│  │  - Limits    │  │  - Limits    │  │  - Limits    │     │
│  │  - RBAC      │  │  - RBAC      │  │  - RBAC      │     │
│  │              │  │              │  │              │     │
│  │ Storage:     │  │ Storage:     │  │ Storage:     │     │
│  │  - PVC quota │  │  - PVC quota │  │  - PVC quota │     │
│  └──────────────┘  └──────────────┘  └──────────────┘     │
│                                                             │
│  ┌─────────────────────────────────────────────────────┐   │
│  │           Shared Platform Services                  │   │
│  │  - Monitoring (Prometheus)                          │   │
│  │  - Logging (Fluent-bit)                             │   │
│  │  - Ingress Controller                               │   │
│  │  - Cert Manager                                     │   │
│  └─────────────────────────────────────────────────────┘   │
│                                                             │
│  ┌─────────────────────────────────────────────────────┐   │
│  │               Platform Admins                       │   │
│  │  - Cluster-wide monitoring                          │   │
│  │  - Tenant provisioning                              │   │
│  │  - Policy enforcement                               │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

## Project Requirements

### Functional Requirements

1. **Tenant Isolation**
   - Each tenant gets 3 namespaces (dev, staging, prod)
   - Network policies prevent cross-tenant communication
   - Resource quotas prevent resource exhaustion

2. **Role-Based Access**
   - Tenant Admin: Full access within tenant namespaces
   - Developer: Deploy and manage apps in dev/staging
   - Viewer: Read-only access to all tenant namespaces

3. **Resource Governance**
   - CPU and memory quotas per environment
   - PersistentVolume quotas
   - Pod and service limits
   - Automatic limit injection via LimitRange

4. **Self-Service Provisioning**
   - Script to create new tenants
   - Automatic RBAC and quota setup
   - Documentation generation

5. **Monitoring and Observability**
   - Resource usage dashboards per tenant
   - Quota utilization alerts
   - Audit logging for tenant actions

### Non-Functional Requirements

1. **Security**: Least-privilege access, network isolation
2. **Scalability**: Support for 10+ tenants
3. **Usability**: Simple onboarding for new teams
4. **Maintainability**: Infrastructure as code, documented

## Deliverables

1. **Cluster Setup**
   - HA cluster configuration
   - Base platform services deployed

2. **Tenant Provisioning Scripts**
   - `create-tenant.sh` - Automated tenant setup
   - `delete-tenant.sh` - Safe tenant removal
   - `list-tenants.sh` - Tenant inventory

3. **Configuration Templates**
   - Namespace configs
   - ResourceQuota templates
   - LimitRange templates
   - RBAC role templates
   - NetworkPolicy templates

4. **Documentation**
   - Platform administrator guide
   - Tenant onboarding guide
   - Troubleshooting guide
   - Architecture decision records

5. **Validation Tests**
   - Tenant isolation tests
   - RBAC verification
   - Resource limit enforcement
   - Network policy validation

## Implementation Guide

### Phase 1: Cluster Setup (1-2 hours)

#### 1.1 Create HA Cluster

```bash
# Use the cluster from Lab 01 or create a new one
cat > multitenant-cluster.yaml <<EOF
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: multitenant
nodes:
- role: control-plane
- role: control-plane
- role: control-plane
- role: worker
- role: worker
- role: worker
networking:
  podSubnet: "10.244.0.0/16"
  serviceSubnet: "10.96.0.0/12"
EOF

kind create cluster --config multitenant-cluster.yaml
```

#### 1.2 Install Base Components

```bash
# Install CNI (Calico for network policies)
kubectl apply -f https://docs.projectcalico.org/manifests/calico.yaml

# Wait for Calico to be ready
kubectl wait --for=condition=ready pod -l k8s-app=calico-node -n kube-system --timeout=300s

# Install metrics-server
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl patch deployment metrics-server -n kube-system --type='json' \
  -p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--kubelet-insecure-tls"}]'
```

### Phase 2: Create Tenant Templates (2-3 hours)

#### 2.1 Namespace Template

Create `templates/namespace.yaml`:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: ${TENANT_NAME}-${ENVIRONMENT}
  labels:
    tenant: ${TENANT_NAME}
    environment: ${ENVIRONMENT}
    managed-by: platform-team
  annotations:
    tenant-owner: "${TENANT_OWNER_EMAIL}"
    created-at: "${TIMESTAMP}"
```

#### 2.2 ResourceQuota Template

Create `templates/quota.yaml`:

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: ${TENANT_NAME}-${ENVIRONMENT}-quota
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
spec:
  hard:
    # Compute resources
    requests.cpu: "${CPU_REQUEST}"
    requests.memory: "${MEMORY_REQUEST}"
    limits.cpu: "${CPU_LIMIT}"
    limits.memory: "${MEMORY_LIMIT}"
    
    # Storage
    persistentvolumeclaims: "${PVC_COUNT}"
    requests.storage: "${STORAGE_LIMIT}"
    
    # Object counts
    pods: "${POD_LIMIT}"
    services: "${SERVICE_LIMIT}"
    services.loadbalancers: "${LB_LIMIT}"
    services.nodeports: "${NODEPORT_LIMIT}"
    configmaps: "${CONFIGMAP_LIMIT}"
    secrets: "${SECRET_LIMIT}"
    
    # Specific storage classes
    ${STORAGE_CLASS}.storageclass.storage.k8s.io/requests.storage: "${STORAGE_LIMIT}"
```

#### 2.3 LimitRange Template

Create `templates/limitrange.yaml`:

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: ${TENANT_NAME}-${ENVIRONMENT}-limits
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
spec:
  limits:
  # Container limits
  - type: Container
    max:
      cpu: "${CONTAINER_MAX_CPU}"
      memory: "${CONTAINER_MAX_MEMORY}"
    min:
      cpu: "${CONTAINER_MIN_CPU}"
      memory: "${CONTAINER_MIN_MEMORY}"
    default:
      cpu: "${CONTAINER_DEFAULT_CPU}"
      memory: "${CONTAINER_DEFAULT_MEMORY}"
    defaultRequest:
      cpu: "${CONTAINER_DEFAULT_REQUEST_CPU}"
      memory: "${CONTAINER_DEFAULT_REQUEST_MEMORY}"
    maxLimitRequestRatio:
      cpu: "${CPU_RATIO}"
      memory: "${MEMORY_RATIO}"
  
  # Pod limits
  - type: Pod
    max:
      cpu: "${POD_MAX_CPU}"
      memory: "${POD_MAX_MEMORY}"
      
  # PVC limits
  - type: PersistentVolumeClaim
    max:
      storage: "${PVC_MAX_SIZE}"
    min:
      storage: "${PVC_MIN_SIZE}"
```

#### 2.4 NetworkPolicy Template

Create `templates/networkpolicy.yaml`:

```yaml
# Default deny all ingress
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: deny-all-ingress
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
# Allow ingress within namespace
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-same-namespace
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          tenant: ${TENANT_NAME}
          environment: ${ENVIRONMENT}
---
# Allow ingress from ingress controller
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-ingress-controller
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
spec:
  podSelector:
    matchLabels:
      app.kubernetes.io/accepts-ingress: "true"
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
---
# Allow egress to DNS
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns-egress
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          name: kube-system
    ports:
    - protocol: UDP
      port: 53
  - to:
    - podSelector: {}
  - to:
    - namespaceSelector: {}
```

#### 2.5 RBAC Templates

Create `templates/rbac-admin.yaml`:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: ${TENANT_NAME}-admin
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
rules:
- apiGroups: ["*"]
  resources: ["*"]
  verbs: ["*"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: ${TENANT_NAME}-admin-binding
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
subjects:
- kind: Group
  name: ${TENANT_NAME}-admins
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: ${TENANT_NAME}-admin
  apiGroup: rbac.authorization.k8s.io
```

Create `templates/rbac-developer.yaml`:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: ${TENANT_NAME}-developer
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
rules:
- apiGroups: ["", "apps", "batch", "extensions"]
  resources: ["pods", "deployments", "replicasets", "statefulsets", "daemonsets", "jobs", "cronjobs", "services", "configmaps", "secrets"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: [""]
  resources: ["pods/log", "pods/exec"]
  verbs: ["get", "list", "create"]
- apiGroups: [""]
  resources: ["persistentvolumeclaims"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
- apiGroups: ["networking.k8s.io"]
  resources: ["ingresses"]
  verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: ${TENANT_NAME}-developer-binding
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
subjects:
- kind: Group
  name: ${TENANT_NAME}-developers
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: ${TENANT_NAME}-developer
  apiGroup: rbac.authorization.k8s.io
```

Create `templates/rbac-viewer.yaml`:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: ${TENANT_NAME}-viewer
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
rules:
- apiGroups: ["*"]
  resources: ["*"]
  verbs: ["get", "list", "watch"]
- apiGroups: [""]
  resources: ["pods/log"]
  verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: ${TENANT_NAME}-viewer-binding
  namespace: ${TENANT_NAME}-${ENVIRONMENT}
subjects:
- kind: Group
  name: ${TENANT_NAME}-viewers
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: ${TENANT_NAME}-viewer
  apiGroup: rbac.authorization.k8s.io
```

### Phase 3: Tenant Provisioning Script (2-3 hours)

Create `scripts/create-tenant.sh`:

```bash
#!/bin/bash

set -euo pipefail

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="${SCRIPT_DIR}/../templates"
CONFIG_FILE="${SCRIPT_DIR}/../config/tenants.yaml"

# Default resource values
declare -A ENV_CONFIGS
ENV_CONFIGS[dev_cpu_request]="4"
ENV_CONFIGS[dev_cpu_limit]="8"
ENV_CONFIGS[dev_memory_request]="8Gi"
ENV_CONFIGS[dev_memory_limit]="16Gi"
ENV_CONFIGS[dev_storage_limit]="50Gi"
ENV_CONFIGS[dev_pvc_count]="10"
ENV_CONFIGS[dev_pod_limit]="50"

ENV_CONFIGS[staging_cpu_request]="8"
ENV_CONFIGS[staging_cpu_limit]="16"
ENV_CONFIGS[staging_memory_request]="16Gi"
ENV_CONFIGS[staging_memory_limit]="32Gi"
ENV_CONFIGS[staging_storage_limit]="100Gi"
ENV_CONFIGS[staging_pvc_count]="20"
ENV_CONFIGS[staging_pod_limit]="100"

ENV_CONFIGS[prod_cpu_request]="16"
ENV_CONFIGS[prod_cpu_limit]="32"
ENV_CONFIGS[prod_memory_request]="32Gi"
ENV_CONFIGS[prod_memory_limit]="64Gi"
ENV_CONFIGS[prod_storage_limit]="500Gi"
ENV_CONFIGS[prod_pvc_count]="50"
ENV_CONFIGS[prod_pod_limit]="200"

# Functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

usage() {
    cat <<EOF
Usage: $0 -t TENANT_NAME -o OWNER_EMAIL [-e ENVIRONMENTS]

Create a new tenant in the multi-tenant Kubernetes platform.

Options:
    -t TENANT_NAME      Name of the tenant (lowercase, alphanumeric with hyphens)
    -o OWNER_EMAIL      Email of the tenant owner
    -e ENVIRONMENTS     Comma-separated list of environments (default: dev,staging,prod)
    -h                  Show this help message

Example:
    $0 -t team-alpha -o alpha@example.com
    $0 -t team-beta -o beta@example.com -e dev,prod
EOF
    exit 1
}

validate_tenant_name() {
    if [[ ! $1 =~ ^[a-z0-9]([-a-z0-9]*[a-z0-9])?$ ]]; then
        log_error "Invalid tenant name. Must be lowercase alphanumeric with hyphens."
        exit 1
    fi
}

check_tenant_exists() {
    if kubectl get namespace "$1-dev" &>/dev/null; then
        log_error "Tenant $1 already exists!"
        exit 1
    fi
}

apply_template() {
    local template=$1
    local output=$2
    
    # Perform variable substitution
    envsubst < "$template" > "$output"
    
    # Apply to cluster
    kubectl apply -f "$output"
}

create_namespace() {
    local tenant=$1
    local env=$2
    local owner=$3
    
    log_info "Creating namespace ${tenant}-${env}"
    
    export TENANT_NAME=$tenant
    export ENVIRONMENT=$env
    export TENANT_OWNER_EMAIL=$owner
    export TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    
    apply_template "${TEMPLATE_DIR}/namespace.yaml" "/tmp/${tenant}-${env}-ns.yaml"
    rm -f "/tmp/${tenant}-${env}-ns.yaml"
}

create_quota() {
    local tenant=$1
    local env=$2
    
    log_info "Creating resource quota for ${tenant}-${env}"
    
    export TENANT_NAME=$tenant
    export ENVIRONMENT=$env
    export CPU_REQUEST="${ENV_CONFIGS[${env}_cpu_request]}"
    export CPU_LIMIT="${ENV_CONFIGS[${env}_cpu_limit]}"
    export MEMORY_REQUEST="${ENV_CONFIGS[${env}_memory_request]}"
    export MEMORY_LIMIT="${ENV_CONFIGS[${env}_memory_limit]}"
    export STORAGE_LIMIT="${ENV_CONFIGS[${env}_storage_limit]}"
    export PVC_COUNT="${ENV_CONFIGS[${env}_pvc_count]}"
    export POD_LIMIT="${ENV_CONFIGS[${env}_pod_limit]}"
    export SERVICE_LIMIT="20"
    export LB_LIMIT="0"
    export NODEPORT_LIMIT="0"
    export CONFIGMAP_LIMIT="100"
    export SECRET_LIMIT="100"
    export STORAGE_CLASS="standard"
    
    apply_template "${TEMPLATE_DIR}/quota.yaml" "/tmp/${tenant}-${env}-quota.yaml"
    rm -f "/tmp/${tenant}-${env}-quota.yaml"
}

create_limitrange() {
    local tenant=$1
    local env=$2
    
    log_info "Creating limit range for ${tenant}-${env}"
    
    export TENANT_NAME=$tenant
    export ENVIRONMENT=$env
    export CONTAINER_MAX_CPU="2"
    export CONTAINER_MAX_MEMORY="4Gi"
    export CONTAINER_MIN_CPU="10m"
    export CONTAINER_MIN_MEMORY="16Mi"
    export CONTAINER_DEFAULT_CPU="500m"
    export CONTAINER_DEFAULT_MEMORY="512Mi"
    export CONTAINER_DEFAULT_REQUEST_CPU="100m"
    export CONTAINER_DEFAULT_REQUEST_MEMORY="128Mi"
    export CPU_RATIO="10"
    export MEMORY_RATIO="10"
    export POD_MAX_CPU="4"
    export POD_MAX_MEMORY="8Gi"
    export PVC_MAX_SIZE="100Gi"
    export PVC_MIN_SIZE="1Gi"
    
    apply_template "${TEMPLATE_DIR}/limitrange.yaml" "/tmp/${tenant}-${env}-limitrange.yaml"
    rm -f "/tmp/${tenant}-${env}-limitrange.yaml"
}

create_networkpolicy() {
    local tenant=$1
    local env=$2
    
    log_info "Creating network policies for ${tenant}-${env}"
    
    export TENANT_NAME=$tenant
    export ENVIRONMENT=$env
    
    apply_template "${TEMPLATE_DIR}/networkpolicy.yaml" "/tmp/${tenant}-${env}-netpol.yaml"
    rm -f "/tmp/${tenant}-${env}-netpol.yaml"
}

create_rbac() {
    local tenant=$1
    local env=$2
    
    log_info "Creating RBAC for ${tenant}-${env}"
    
    export TENANT_NAME=$tenant
    export ENVIRONMENT=$env
    
    for role in admin developer viewer; do
        apply_template "${TEMPLATE_DIR}/rbac-${role}.yaml" "/tmp/${tenant}-${env}-rbac-${role}.yaml"
        rm -f "/tmp/${tenant}-${env}-rbac-${role}.yaml"
    done
}

generate_kubeconfig() {
    local tenant=$1
    
    log_info "Generating kubeconfig instructions for ${tenant}"
    
    cat > "${SCRIPT_DIR}/../docs/tenants/${tenant}-onboarding.md" <<EOF
# ${tenant} Tenant Onboarding

## Access Information

Your tenant has been provisioned with the following namespaces:
$(for env in $(echo $ENVIRONMENTS | tr ',' ' '); do echo "- ${tenant}-${env}"; done)

## Accessing Your Namespaces

### For Admins (${tenant}-admins group)
Full access to all tenant namespaces.

### For Developers (${tenant}-developers group)
Deploy and manage applications in dev/staging namespaces.

### For Viewers (${tenant}-viewers group)
Read-only access to all tenant namespaces.

## Resource Quotas

$(for env in $(echo $ENVIRONMENTS | tr ',' ' '); do
cat <<QUOTAEOF
### ${env} Environment
- CPU Request: ${ENV_CONFIGS[${env}_cpu_request]}
- CPU Limit: ${ENV_CONFIGS[${env}_cpu_limit]}
- Memory Request: ${ENV_CONFIGS[${env}_memory_request]}
- Memory Limit: ${ENV_CONFIGS[${env}_memory_limit]}
- Storage: ${ENV_CONFIGS[${env}_storage_limit]}
- Maximum Pods: ${ENV_CONFIGS[${env}_pod_limit]}

QUOTAEOF
done)

## Getting Started

1. Verify your access:
   \`\`\`bash
   kubectl auth can-i --list --namespace=${tenant}-dev
   \`\`\`

2. Deploy your first application:
   \`\`\`bash
   kubectl create deployment nginx --image=nginx -n ${tenant}-dev
   kubectl expose deployment nginx --port=80 -n ${tenant}-dev
   \`\`\`

3. Check resource usage:
   \`\`\`bash
   kubectl describe quota -n ${tenant}-dev
   \`\`\`

## Support

For questions or issues, contact the platform team.
EOF

    log_info "Onboarding guide created: docs/tenants/${tenant}-onboarding.md"
}

# Main script
main() {
    local TENANT_NAME=""
    local OWNER_EMAIL=""
    local ENVIRONMENTS="dev,staging,prod"
    
    while getopts "t:o:e:h" opt; do
        case $opt in
            t) TENANT_NAME=$OPTARG ;;
            o) OWNER_EMAIL=$OPTARG ;;
            e) ENVIRONMENTS=$OPTARG ;;
            h) usage ;;
            *) usage ;;
        esac
    done
    
    if [[ -z "$TENANT_NAME" ]] || [[ -z "$OWNER_EMAIL" ]]; then
        log_error "Tenant name and owner email are required"
        usage
    fi
    
    validate_tenant_name "$TENANT_NAME"
    check_tenant_exists "$TENANT_NAME"
    
    # Create docs directory if needed
    mkdir -p "${SCRIPT_DIR}/../docs/tenants"
    
    log_info "Creating tenant: $TENANT_NAME"
    log_info "Owner: $OWNER_EMAIL"
    log_info "Environments: $ENVIRONMENTS"
    
    for env in $(echo $ENVIRONMENTS | tr ',' ' '); do
        create_namespace "$TENANT_NAME" "$env" "$OWNER_EMAIL"
        create_quota "$TENANT_NAME" "$env"
        create_limitrange "$TENANT_NAME" "$env"
        create_networkpolicy "$TENANT_NAME" "$env"
        create_rbac "$TENANT_NAME" "$env"
    done
    
    generate_kubeconfig "$TENANT_NAME"
    
    log_info "Tenant $TENANT_NAME created successfully!"
    log_info "Next steps:"
    echo "  1. Review the onboarding guide: docs/tenants/${TENANT_NAME}-onboarding.md"
    echo "  2. Add users to appropriate groups (${TENANT_NAME}-admins, ${TENANT_NAME}-developers, ${TENANT_NAME}-viewers)"
    echo "  3. Share the onboarding guide with the tenant owner"
}

main "$@"
```

Make the script executable:

```bash
chmod +x scripts/create-tenant.sh
```

### Phase 4: Testing and Validation (2-3 hours)

#### 4.1 Create Test Tenants

```bash
# Create first tenant
./scripts/create-tenant.sh -t team-alpha -o alpha@example.com

# Create second tenant with only dev and prod
./scripts/create-tenant.sh -t team-beta -o beta@example.com -e dev,prod

# List all namespaces
kubectl get namespaces --show-labels
```

#### 4.2 Test Tenant Isolation

Create `tests/test-isolation.sh`:

```bash
#!/bin/bash

echo "Testing tenant isolation..."

# Test 1: Deploy app in team-alpha-dev
kubectl create deployment nginx --image=nginx -n team-alpha-dev
kubectl expose deployment nginx --port=80 -n team-alpha-dev

# Test 2: Try to access from team-beta-dev (should fail)
kubectl run test-pod --image=curlimages/curl -n team-beta-dev --rm -it --restart=Never \
  -- curl -m 5 nginx.team-alpha-dev.svc.cluster.local || echo "✓ Cross-tenant access blocked (expected)"

# Test 3: Access within same namespace (should work)
kubectl run test-pod --image=curlimages/curl -n team-alpha-dev --rm -it --restart=Never \
  -- curl -m 5 nginx.team-alpha-dev.svc.cluster.local && echo "✓ Same-namespace access works"

# Cleanup
kubectl delete deployment nginx -n team-alpha-dev
kubectl delete service nginx -n team-alpha-dev
```

#### 4.3 Test Resource Quotas

```bash
# Check quota
kubectl describe quota -n team-alpha-dev

# Try to exceed quota (should fail)
kubectl create deployment resource-hog --image=nginx --replicas=100 -n team-alpha-dev

# Watch quota enforcement
kubectl get events -n team-alpha-dev | grep quota
```

#### 4.4 Test RBAC

```bash
# Test as developer (simulate with impersonation)
kubectl auth can-i create deployments -n team-alpha-dev \
  --as-group=team-alpha-developers

kubectl auth can-i delete nodes \
  --as-group=team-alpha-developers

# Test as viewer
kubectl auth can-i get pods -n team-alpha-dev \
  --as-group=team-alpha-viewers

kubectl auth can-i delete pods -n team-alpha-dev \
  --as-group=team-alpha-viewers
```

## Validation Checklist

- [ ] HA cluster deployed with 3 control planes and 3 workers
- [ ] Calico CNI installed and network policies enforced
- [ ] Tenant provisioning script creates all required resources
- [ ] Resource quotas prevent over-allocation
- [ ] LimitRange injects default resources
- [ ] Network policies block cross-tenant traffic
- [ ] RBAC roles restrict access appropriately
- [ ] Onboarding documentation generated automatically
- [ ] All tests pass

## Success Criteria

Your multi-tenant platform is successful if:

1. **Isolation**: Tenants cannot access each other's resources
2. **Resource Governance**: Quotas prevent resource exhaustion
3. **Security**: RBAC enforces least-privilege access
4. **Usability**: New tenants can be provisioned in < 5 minutes
5. **Documentation**: Clear onboarding process for new tenants

## Extensions and Enhancements

Try these advanced features:

1. **CI/CD Integration**: GitLab/GitHub runner per tenant
2. **Monitoring**: Grafana dashboard per tenant
3. **Backup**: Automated Velero backups per tenant  
4. **Cost Tracking**: Label-based cost allocation
5. **Policy Enforcement**: OPA Gatekeeper policies
6. **Service Mesh**: Istio for advanced traffic management
7. **Secrets Management**: Vault integration per tenant

## Troubleshooting

### Pods not starting due to quota

```bash
kubectl describe quota -n <namespace>
kubectl get events -n <namespace>
```

### Network policy blocking legitimate traffic

```bash
# Temporarily allow all traffic to debug
kubectl delete networkpolicy --all -n <namespace>

# Re-apply after identifying the issue
```

### RBAC denying access

```bash
# Check what user can do
kubectl auth can-i --list --as=<user> -n <namespace>

# Describe role/rolebinding
kubectl describe role,rolebinding -n <namespace>
```

## Project Reflection

After completing this project, consider:

1. How would you handle tenant migration between clusters?
2. What metrics would you track for platform health?
3. How would you implement tenant-level cost management?
4. What failover strategies would you employ?
5. How would you handle compliance and audit requirements?

## Submission

If using this project for assessment:

1. Deploy the complete platform
2. Create 3 test tenants
3. Run all validation tests
4. Document any issues encountered
5. Propose 3 improvements to the design

---

**Congratulations!** You've built an enterprise-grade multi-tenant Kubernetes platform. This serves as a foundation for many production deployments.

**Next**: Proceed to Module 02 to add advanced networking capabilities to your platform.
