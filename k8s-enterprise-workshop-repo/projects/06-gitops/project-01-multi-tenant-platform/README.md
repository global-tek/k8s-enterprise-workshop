# Project 01: Multi-Tenant GitOps Platform

## Project Overview

Build a production-ready multi-tenant GitOps platform using ArgoCD with complete isolation, self-service capabilities, RBAC, resource quotas, and automated onboarding. This project demonstrates enterprise-scale GitOps deployment patterns for multiple teams and applications.

## Project Objectives

- Implement multi-tenant ArgoCD architecture
- Configure tenant isolation with projects and namespaces
- Set up self-service application deployment
- Implement automated tenant onboarding
- Configure resource quotas and limits per tenant
- Set up centralized monitoring and audit logging
- Implement cost allocation and chargeback
- Configure disaster recovery for GitOps state

## Technologies Used

- **ArgoCD 2.9**: GitOps continuous delivery
- **Kubernetes 1.28+**: Container orchestration
- **OPA Gatekeeper**: Policy enforcement
- **Keycloak**: Identity and access management
- **Prometheus/Grafana**: Monitoring and metrics
- **Velero**: Backup and restore
- **Kyverno**: Policy engine (alternative to OPA)

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│         Multi-Tenant GitOps Platform Architecture          │
└────────────────────────────────────────────────────────────┘

Identity & Access:
┌──────────────────────────────────────────────────────┐
│  Keycloak (SSO)                                      │
│  - Team A (developers, qa, ops)                      │
│  - Team B (developers, qa, ops)                      │
│  - Platform Team (admins)                            │
└─────────────────┬────────────────────────────────────┘
                  │
                  ▼
┌──────────────────────────────────────────────────────┐
│  ArgoCD Multi-Tenant                                 │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐    │
│  │  Project   │  │  Project   │  │  Project   │    │
│  │  Team-A    │  │  Team-B    │  │  Platform  │    │
│  └─────┬──────┘  └─────┬──────┘  └─────┬──────┘    │
└────────┼────────────────┼────────────────┼───────────┘
         │                │                │
         ▼                ▼                ▼
┌────────────────┐ ┌────────────────┐ ┌────────────────┐
│ Team A Cluster │ │ Team B Cluster │ │ Shared Cluster │
│ Namespaces:    │ │ Namespaces:    │ │ Namespaces:    │
│ - team-a-dev   │ │ - team-b-dev   │ │ - monitoring   │
│ - team-a-stage │ │ - team-b-stage │ │ - logging      │
│ - team-a-prod  │ │ - team-b-prod  │ │ - backup       │
└────────────────┘ └────────────────┘ └────────────────┘

Governance Layer:
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│ OPA/Kyverno  │  │ Resource     │  │   Audit      │
│ Policies     │  │ Quotas       │  │   Logging    │
└──────────────┘  └──────────────┘  └──────────────┘
```

## Duration

10-12 hours

## Project Structure

```
projects/06-gitops/project-01-multi-tenant-platform/
├── README.md
├── platform/
│   ├── argocd/
│   │   ├── installation.yaml
│   │   ├── ha-config.yaml
│   │   └── monitoring.yaml
│   ├── keycloak/
│   │   ├── deployment.yaml
│   │   ├── realm-config.json
│   │   └── client-config.json
│   ├── policies/
│   │   ├── opa-policies.rego
│   │   └── kyverno-policies.yaml
│   └── monitoring/
│       ├── prometheus-rules.yaml
│       └── grafana-dashboards.json
├── tenants/
│   ├── tenant-onboarding.yaml
│   ├── team-a/
│   │   ├── project.yaml
│   │   ├── appproject.yaml
│   │   ├── namespaces.yaml
│   │   ├── quotas.yaml
│   │   └── apps/
│   ├── team-b/
│   │   └── ...
│   └── templates/
│       ├── project-template.yaml
│       └── app-template.yaml
├── automation/
│   ├── onboarding-workflow.yaml
│   ├── tenant-provisioner/
│   │   └── provisioner.sh
│   └── ci-cd-integration/
│       └── github-actions.yaml
└── docs/
    ├── tenant-guide.md
    ├── platform-operations.md
    └── troubleshooting.md
```

## Implementation Steps

### Phase 1: Platform Foundation (3 hours)

#### Step 1: Deploy High-Availability ArgoCD

```bash
# Create ArgoCD namespace with labels
kubectl create namespace argocd
kubectl label namespace argocd \
  platform=gitops \
  tier=platform \
  cost-center=platform-team

# Install ArgoCD in HA mode
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: ArgoCD
metadata:
  name: argocd-platform
  namespace: argocd
spec:
  # High Availability Configuration
  controller:
    replicas: 3
    resources:
      limits:
        cpu: 2000m
        memory: 4Gi
      requests:
        cpu: 1000m
        memory: 2Gi
    sharding:
      enabled: true
      replicas: 3
  
  server:
    replicas: 3
    resources:
      limits:
        cpu: 500m
        memory: 512Mi
      requests:
        cpu: 250m
        memory: 256Mi
    autoscale:
      enabled: true
      minReplicas: 3
      maxReplicas: 10
    ingress:
      enabled: true
      ingressClassName: nginx
      annotations:
        cert-manager.io/cluster-issuer: letsencrypt-prod
        nginx.ingress.kubernetes.io/ssl-passthrough: "true"
        nginx.ingress.kubernetes.io/backend-protocol: "HTTPS"
      hosts:
      - argocd.platform.example.com
      tls:
      - secretName: argocd-server-tls
        hosts:
        - argocd.platform.example.com
  
  repo:
    replicas: 3
    resources:
      limits:
        cpu: 1000m
        memory: 2Gi
      requests:
        cpu: 500m
        memory: 1Gi
  
  redis:
    resources:
      limits:
        cpu: 500m
        memory: 512Mi
      requests:
        cpu: 250m
        memory: 256Mi
  
  applicationSet:
    replicas: 2
    resources:
      limits:
        cpu: 500m
        memory: 512Mi
  
  # SSO Configuration
  sso:
    provider: keycloak
    keycloak:
      url: https://keycloak.platform.example.com/realms/argocd
      clientId: argocd
  
  # RBAC Configuration
  rbac:
    defaultPolicy: 'role:readonly'
    policy: |
      # Platform Team - Full Access
      p, role:platform-admin, *, *, */*, allow
      g, platform-team, role:platform-admin
      
      # Tenant Admins - Project Scope
      p, role:tenant-admin, applications, *, {{.Project}}/*, allow
      p, role:tenant-admin, repositories, get, *, allow
      p, role:tenant-admin, projects, get, {{.Project}}, allow
      
      # Tenant Developers - Limited Access
      p, role:tenant-developer, applications, get, {{.Project}}/*, allow
      p, role:tenant-developer, applications, sync, {{.Project}}/*, allow
  
  # Monitoring
  prometheus:
    enabled: true
    ingress:
      enabled: true
      hosts:
      - argocd-metrics.platform.example.com
  
  # Resource tracking
  resourceTrackingMethod: annotation+label
  resourceExclusions: |
    - apiGroups:
      - cilium.io
      kinds:
      - CiliumIdentity
      clusters:
      - "*"
EOF
```

#### Step 2: Deploy Keycloak for SSO

```bash
# Create Keycloak namespace
kubectl create namespace keycloak

# Deploy Keycloak with PostgreSQL
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: keycloak-db-secret
  namespace: keycloak
type: Opaque
stringData:
  POSTGRES_DB: keycloak
  POSTGRES_USER: keycloak
  POSTGRES_PASSWORD: "changeme-use-vault"
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgresql
  namespace: keycloak
spec:
  serviceName: postgresql
  replicas: 1
  selector:
    matchLabels:
      app: postgresql
  template:
    metadata:
      labels:
        app: postgresql
    spec:
      containers:
      - name: postgresql
        image: postgres:15
        envFrom:
        - secretRef:
            name: keycloak-db-secret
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
          storage: 20Gi
---
apiVersion: v1
kind: Service
metadata:
  name: postgresql
  namespace: keycloak
spec:
  ports:
  - port: 5432
  selector:
    app: postgresql
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: keycloak
  namespace: keycloak
spec:
  replicas: 2
  selector:
    matchLabels:
      app: keycloak
  template:
    metadata:
      labels:
        app: keycloak
    spec:
      containers:
      - name: keycloak
        image: quay.io/keycloak/keycloak:23.0
        args: ["start", "--hostname-strict=false"]
        env:
        - name: KC_DB
          value: postgres
        - name: KC_DB_URL
          value: jdbc:postgresql://postgresql:5432/keycloak
        - name: KC_DB_USERNAME
          valueFrom:
            secretKeyRef:
              name: keycloak-db-secret
              key: POSTGRES_USER
        - name: KC_DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: keycloak-db-secret
              key: POSTGRES_PASSWORD
        - name: KC_PROXY
          value: edge
        - name: KEYCLOAK_ADMIN
          value: admin
        - name: KEYCLOAK_ADMIN_PASSWORD
          valueFrom:
            secretKeyRef:
              name: keycloak-admin-secret
              key: password
        ports:
        - name: http
          containerPort: 8080
        readinessProbe:
          httpGet:
            path: /realms/master
            port: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: keycloak
  namespace: keycloak
spec:
  ports:
  - port: 8080
    targetPort: 8080
  selector:
    app: keycloak
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: keycloak
  namespace: keycloak
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  ingressClassName: nginx
  rules:
  - host: keycloak.platform.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: keycloak
            port:
              number: 8080
  tls:
  - secretName: keycloak-tls
    hosts:
    - keycloak.platform.example.com
EOF

# Wait for Keycloak
kubectl wait --for=condition=ready pod -l app=keycloak -n keycloak --timeout=300s
```

#### Step 3: Configure Keycloak Realm and Clients

```bash
# Access Keycloak admin console and configure:
# 1. Create realm: "argocd"
# 2. Create client: "argocd"
#    - Client Protocol: openid-connect
#    - Access Type: confidential
#    - Valid Redirect URIs: https://argocd.platform.example.com/*
#    - Base URL: https://argocd.platform.example.com
# 3. Create groups: platform-team, team-a-admins, team-a-developers, team-b-admins, team-b-developers
# 4. Create users and assign to groups
# 5. Enable group membership in ID token

# Configure ArgoCD OIDC
kubectl patch configmap argocd-cm -n argocd --type merge -p '
{
  "data": {
    "oidc.config": "name: Keycloak\nissuer: https://keycloak.platform.example.com/realms/argocd\nclientID: argocd\nclientSecret: $oidc.keycloak.clientSecret\nrequestedScopes:\n- openid\n- profile\n- email\n- groups\n"
  }
}'

kubectl create secret generic argocd-secret -n argocd \
  --from-literal=oidc.keycloak.clientSecret='YOUR_CLIENT_SECRET' \
  --dry-run=client -o yaml | kubectl apply -f -
```

### Phase 2: Tenant Onboarding Automation (2 hours)

#### Step 4: Create Tenant Onboarding Template

```bash
cat <<'EOF' > tenant-onboarding.sh
#!/bin/bash

set -euo pipefail

TENANT_NAME=$1
TENANT_ADMIN_GROUP=$2
TENANT_DEV_GROUP=$3

if [ -z "$TENANT_NAME" ] || [ -z "$TENANT_ADMIN_GROUP" ]; then
  echo "Usage: $0 <tenant-name> <admin-group> <dev-group>"
  exit 1
fi

echo "Onboarding tenant: $TENANT_NAME"

# 1. Create AppProject
cat <<YAML | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: AppProject
metadata:
  name: ${TENANT_NAME}
  namespace: argocd
  labels:
    tenant: ${TENANT_NAME}
spec:
  description: "GitOps project for ${TENANT_NAME}"
  
  sourceRepos:
  - 'https://github.com/${TENANT_NAME}/*'
  - 'https://charts.bitnami.com/bitnami'
  
  destinations:
  - namespace: '${TENANT_NAME}-*'
    server: 'https://kubernetes.default.svc'
  
  clusterResourceWhitelist:
  - group: ''
    kind: Namespace
  
  namespaceResourceWhitelist:
  - group: '*'
    kind: '*'
  
  orphanedResources:
    warn: true
  
  roles:
  - name: admin
    description: Admin role for ${TENANT_NAME}
    policies:
    - p, proj:${TENANT_NAME}:admin, applications, *, ${TENANT_NAME}/*, allow
    groups:
    - ${TENANT_ADMIN_GROUP}
  
  - name: developer
    description: Developer role for ${TENANT_NAME}
    policies:
    - p, proj:${TENANT_NAME}:developer, applications, get, ${TENANT_NAME}/*, allow
    - p, proj:${TENANT_NAME}:developer, applications, sync, ${TENANT_NAME}/*, allow
    groups:
    - ${TENANT_DEV_GROUP}
YAML

# 2. Create Namespaces
for env in dev staging production; do
  cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: ${TENANT_NAME}-${env}
  labels:
    tenant: ${TENANT_NAME}
    environment: ${env}
    managed-by: argocd
YAML
done

# 3. Create ResourceQuotas
for env in dev staging production; do
  if [ "$env" = "dev" ]; then
    CPU_LIMIT="10"
    MEM_LIMIT="20Gi"
    POD_LIMIT="50"
  elif [ "$env" = "staging" ]; then
    CPU_LIMIT="20"
    MEM_LIMIT="40Gi"
    POD_LIMIT="100"
  else
    CPU_LIMIT="50"
    MEM_LIMIT="100Gi"
    POD_LIMIT="200"
  fi
  
  cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: ${TENANT_NAME}-quota
  namespace: ${TENANT_NAME}-${env}
spec:
  hard:
    requests.cpu: "${CPU_LIMIT}"
    requests.memory: "${MEM_LIMIT}"
    limits.cpu: "$(echo "$CPU_LIMIT * 2" | bc)"
    limits.memory: "$(echo "$MEM_LIMIT" | sed 's/Gi/*2Gi/')"
    pods: "${POD_LIMIT}"
    services: "20"
    persistentvolumeclaims: "10"
YAML
done

# 4. Create LimitRanges
for env in dev staging production; do
  cat <<YAML | kubectl apply -f -
apiVersion: v1
kind: LimitRange
metadata:
  name: ${TENANT_NAME}-limits
  namespace: ${TENANT_NAME}-${env}
spec:
  limits:
  - max:
      cpu: "4"
      memory: "8Gi"
    min:
      cpu: "10m"
      memory: "16Mi"
    default:
      cpu: "500m"
      memory: "512Mi"
    defaultRequest:
      cpu: "100m"
      memory: "128Mi"
    type: Container
  - max:
      cpu: "8"
      memory: "16Gi"
    type: Pod
YAML
done

# 5. Create NetworkPolicies
for env in dev staging production; do
  cat <<YAML | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: ${TENANT_NAME}-isolation
  namespace: ${TENANT_NAME}-${env}
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          tenant: ${TENANT_NAME}
    - namespaceSelector:
        matchLabels:
          tier: platform
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          tenant: ${TENANT_NAME}
    - namespaceSelector:
        matchLabels:
          tier: platform
  - to:
    - namespaceSelector: {}
      podSelector:
        matchLabels:
          k8s-app: kube-dns
    ports:
    - protocol: UDP
      port: 53
YAML
done

echo "✓ Tenant ${TENANT_NAME} onboarded successfully!"
echo ""
echo "Next steps:"
echo "1. Add repository credentials to ArgoCD"
echo "2. Create first Application in ArgoCD UI or CLI"
echo "3. Share access with tenant admin group: ${TENANT_ADMIN_GROUP}"
EOF

chmod +x tenant-onboarding.sh
```

#### Step 5: Onboard First Tenants

```bash
# Onboard Team A
./tenant-onboarding.sh team-a team-a-admins team-a-developers

# Onboard Team B
./tenant-onboarding.sh team-b team-b-admins team-b-developers

# Verify projects created
kubectl get appproject -n argocd

# Verify namespaces created
kubectl get namespaces -l managed-by=argocd
```

### Phase 3: Policy Enforcement (2 hours)

#### Step 6: Deploy OPA Gatekeeper Policies

```bash
# Install Gatekeeper
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/master/deploy/gatekeeper.yaml

# Create constraint templates
cat <<EOF | kubectl apply -f -
# Require resource limits
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8srequiredresources
spec:
  crd:
    spec:
      names:
        kind: K8sRequiredResources
  targets:
  - target: admission.k8s.gatekeeper.sh
    rego: |
      package k8srequiredresources
      
      violation[{"msg": msg}] {
        container := input.review.object.spec.template.spec.containers[_]
        not container.resources.limits
        msg := sprintf("Container %v must have resource limits", [container.name])
      }
      
      violation[{"msg": msg}] {
        container := input.review.object.spec.template.spec.containers[_]
        not container.resources.requests
        msg := sprintf("Container %v must have resource requests", [container.name])
      }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredResources
metadata:
  name: must-have-resources
spec:
  enforcementAction: deny
  match:
    kinds:
    - apiGroups: ["apps"]
      kinds: ["Deployment", "StatefulSet"]
    namespaceSelector:
      matchExpressions:
      - key: managed-by
        operator: In
        values: ["argocd"]
---
# Require labels
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8srequiredlabels
spec:
  crd:
    spec:
      names:
        kind: K8sRequiredLabels
      validation:
        openAPIV3Schema:
          type: object
          properties:
            labels:
              type: array
              items:
                type: string
  targets:
  - target: admission.k8s.gatekeeper.sh
    rego: |
      package k8srequiredlabels
      
      violation[{"msg": msg}] {
        provided := {label | input.review.object.metadata.labels[label]}
        required := {label | label := input.parameters.labels[_]}
        missing := required - provided
        count(missing) > 0
        msg := sprintf("Missing required labels: %v", [missing])
      }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: must-have-labels
spec:
  match:
    kinds:
    - apiGroups: ["apps"]
      kinds: ["Deployment", "StatefulSet"]
    namespaceSelector:
      matchExpressions:
      - key: managed-by
        operator: In
        values: ["argocd"]
  parameters:
    labels:
    - app
    - environment
    - tenant
EOF
```

### Phase 4: Monitoring and Observability (2 hours)

#### Step 7: Configure Prometheus Monitoring

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: argocd-metrics
  namespace: argocd
spec:
  selector:
    matchLabels:
      app.kubernetes.io/name: argocd-metrics
  endpoints:
  - port: metrics
---
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: argocd-platform-alerts
  namespace: argocd
spec:
  groups:
  - name: argocd.platform
    interval: 30s
    rules:
    # Application health
    - alert: ArgoCDAppUnhealthy
      expr: |
        argocd_app_info{health_status!="Healthy"} == 1
      for: 15m
      labels:
        severity: warning
      annotations:
        summary: "ArgoCD application unhealthy"
        description: "Application {{ $labels.name }} in project {{ $labels.project }} is {{ $labels.health_status }}"
    
    # Sync failures
    - alert: ArgoCDSyncFailures
      expr: |
        rate(argocd_app_sync_total{phase="Failed"}[10m]) > 0.1
      for: 10m
      labels:
        severity: warning
      annotations:
        summary: "High rate of ArgoCD sync failures"
    
    # API server errors
    - alert: ArgoCDServerErrors
      expr: |
        rate(argocd_server_api_request_total{code=~"5.."}[5m]) > 0.05
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "ArgoCD API server errors"
    
    # Quota violations per tenant
    - alert: TenantQuotaExceeded
      expr: |
        kube_resourcequota{type="used"} / kube_resourcequota{type="hard"} > 0.9
      for: 15m
      labels:
        severity: warning
      annotations:
        summary: "Tenant approaching resource quota"
        description: "Namespace {{ $labels.namespace }} at {{ $value }}% of quota"
EOF
```

#### Step 8: Create Grafana Dashboards

```bash
cat <<'EOF' > argocd-platform-dashboard.json
{
  "dashboard": {
    "title": "ArgoCD Multi-Tenant Platform",
    "panels": [
      {
        "title": "Applications by Tenant",
        "targets": [
          {
            "expr": "count(argocd_app_info) by (project)"
          }
        ]
      },
      {
        "title": "Sync Success Rate",
        "targets": [
          {
            "expr": "rate(argocd_app_sync_total{phase=\"Succeeded\"}[5m]) / rate(argocd_app_sync_total[5m])"
          }
        ]
      },
      {
        "title": "Resource Quota Usage by Tenant",
        "targets": [
          {
            "expr": "kube_resourcequota{type=\"used\"} / kube_resourcequota{type=\"hard\"}"
          }
        ]
      },
      {
        "title": "Cost by Tenant (CPU)",
        "targets": [
          {
            "expr": "sum(rate(container_cpu_usage_seconds_total[5m])) by (namespace) * 730 * 0.0416"
          }
        ]
      }
    ]
  }
}
EOF

kubectl create configmap argocd-platform-dashboard \
  --from-file=argocd-platform-dashboard.json \
  -n monitoring
```

### Phase 5: Self-Service Portal (2 hours)

#### Step 9: Create ApplicationSet for Template-Based Deployment

```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: ApplicationSet
metadata:
  name: tenant-apps
  namespace: argocd
spec:
  generators:
  # Git generator - discover apps from tenant repos
  - git:
      repoURL: https://github.com/platform/tenant-apps.git
      revision: HEAD
      directories:
      - path: tenants/*/apps/*
  
  template:
    metadata:
      name: '{{path[1]}}-{{path.basename}}'
      labels:
        tenant: '{{path[1]}}'
    spec:
      project: '{{path[1]}}'
      source:
        repoURL: https://github.com/platform/tenant-apps.git
        targetRevision: HEAD
        path: '{{path}}'
      destination:
        server: https://kubernetes.default.svc
        namespace: '{{path[1]}}-{{path[3]}}'
      syncPolicy:
        automated:
          prune: true
          selfHeal: true
        syncOptions:
        - CreateNamespace=true
EOF
```

### Phase 6: Disaster Recovery (1 hour)

#### Step 10: Configure Velero Backup

```bash
# Install Velero
velero install \
  --provider aws \
  --plugins velero/velero-plugin-for-aws:v1.8.0 \
  --bucket argocd-backups \
  --secret-file ./credentials-velero \
  --use-volume-snapshots=false \
  --backup-location-config region=us-east-1

# Create scheduled backup for ArgoCD
cat <<EOF | kubectl apply -f -
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: argocd-backup
  namespace: velero
spec:
  schedule: "0 2 * * *"  # Daily at 2 AM
  template:
    includedNamespaces:
    - argocd
    includedResources:
    - applications
    - appprojects
    - secrets
    - configmaps
    labelSelector:
      matchLabels:
        backup: required
    ttl: 720h0m0s  # 30 days retention
EOF
```

## Validation

### Platform Health Check

```bash
# Check ArgoCD components
kubectl get pods -n argocd

# Check all tenant projects
kubectl get appproject -n argocd

# Check all tenant namespaces
kubectl get namespaces -l managed-by=argocd

# Check resource quotas
kubectl get resourcequota --all-namespaces

# Verify policies
kubectl get constraints

# Check application health
argocd app list --output wide
```

### Multi-Tenancy Tests

```bash
# Test 1: Tenant isolation
# Team A should not access Team B resources
argocd login --username team-a-user
argocd app list --project team-b  # Should fail

# Test 2: Resource quota enforcement
kubectl run test --image=nginx -n team-a-dev \
  --requests=cpu=100,memory=100Gi  # Should fail (exceeds quota)

# Test 3: Policy enforcement
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: test-no-limits
  namespace: team-a-dev
spec:
  replicas: 1
  selector:
    matchLabels:
      app: test
  template:
    metadata:
      labels:
        app: test
    spec:
      containers:
      - name: app
        image: nginx
        # No resource limits - should be denied
EOF
```

## Key Learnings

1. **Multi-tenancy** - Project-based isolation with RBAC
2. **Automation** - Self-service tenant onboarding
3. **Governance** - Policy enforcement with OPA
4. **Monitoring** - Per-tenant metrics and cost tracking
5. **SSO integration** - Keycloak for centralized auth
6. **Resource management** - Quotas and limits per tenant
7. **Disaster recovery** - Automated backup and restore

## References

- [ArgoCD Multi-Tenancy](https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/#projects)
- [Kubernetes Multi-Tenancy](https://kubernetes.io/docs/concepts/security/multi-tenancy/)
- [OPA Gatekeeper](https://open-policy-agent.github.io/gatekeeper/)
