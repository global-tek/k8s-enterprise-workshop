# Lab 05: GitOps Security and RBAC

## Lab Overview

Implement comprehensive security controls for GitOps workflows with ArgoCD. Learn how to configure role-based access control (RBAC), secure repository access, implement policy enforcement with OPA, and audit GitOps operations.

## Lab Objectives

- Configure ArgoCD RBAC for multi-tenant access
- Implement SSO authentication (OIDC/SAML)
- Secure Git repository credentials
- Integrate OPA for policy enforcement
- Configure admission control for manifests
- Enable audit logging and compliance
- Implement secrets management with Sealed Secrets
- Configure security monitoring and alerting

## Duration

120-150 minutes

## Prerequisites

- Completed previous GitOps labs
- Understanding of Kubernetes RBAC
- Access to identity provider (optional)
- OPA knowledge (helpful)

## Lab Architecture

```
┌────────────────────────────────────────────────────────┐
│            GitOps Security Architecture                │
└────────────────────────────────────────────────────────┘

Authentication Layer:
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│  Local Auth  │    │     SSO      │    │  Service     │
│  (admin)     │    │  (OIDC/SAML) │    │  Accounts    │
└──────┬───────┘    └──────┬───────┘    └──────┬───────┘
       └────────────────────┼────────────────────┘
                            ▼
                   ┌─────────────────┐
                   │  ArgoCD RBAC    │
                   │  - Projects     │
                   │  - Applications │
                   │  - Repositories │
                   └────────┬────────┘
                            │
      ┌─────────────────────┼─────────────────────┐
      ▼                     ▼                     ▼
┌──────────┐        ┌──────────────┐      ┌──────────────┐
│   OPA    │        │   Admission  │      │    Audit     │
│ Policies │        │   Controller │      │    Logs      │
└──────────┘        └──────────────┘      └──────────────┘

Secrets Management:
Git Repo ──▶ Sealed Secrets ──▶ ArgoCD ──▶ Unsealed ──▶ K8s
```

## Exercise 1: Configure Advanced RBAC

### Step 1: Create RBAC Policy with Projects

> **What:** Create RBAC Policy with Projects.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-rbac-cm
  namespace: argocd
data:
  # Default policy - deny all
  policy.default: role:none
  
  # Scoped RBAC policies
  policy.csv: |
    # ============================================
    # Admin Role - Full Access
    # ============================================
    p, role:admin, *, *, */*, allow
    g, admin-group, role:admin
    g, admin@example.com, role:admin
    
    # ============================================
    # Platform Team - Infrastructure Management
    # ============================================
    # Can manage all projects and cluster settings
    p, role:platform-team, clusters, *, *, allow
    p, role:platform-team, repositories, *, *, allow
    p, role:platform-team, certificates, *, *, allow
    p, role:platform-team, accounts, *, *, allow
    p, role:platform-team, gpgkeys, *, *, allow
    p, role:platform-team, projects, *, *, allow
    g, platform-team, role:platform-team
    
    # ============================================
    # Development Team - Dev Environment
    # ============================================
    # Full access to development project
    p, role:dev-team, applications, *, development/*, allow
    p, role:dev-team, applications, sync, development/*, allow
    p, role:dev-team, applications, override, development/*, allow
    p, role:dev-team, repositories, get, *, allow
    p, role:dev-team, projects, get, development, allow
    
    # Read-only access to staging
    p, role:dev-team, applications, get, staging/*, allow
    p, role:dev-team, projects, get, staging, allow
    
    g, developers, role:dev-team
    g, dev-team@example.com, role:dev-team
    
    # ============================================
    # QA Team - Staging Environment
    # ============================================
    # Full access to staging project
    p, role:qa-team, applications, *, staging/*, allow
    p, role:qa-team, applications, sync, staging/*, allow
    p, role:qa-team, projects, get, staging, allow
    
    # Read-only access to production
    p, role:qa-team, applications, get, production/*, allow
    p, role:qa-team, projects, get, production, allow
    
    g, qa-team, role:qa-team
    g, qa-team@example.com, role:qa-team
    
    # ============================================
    # Operations Team - Production
    # ============================================
    # Full control over production
    p, role:ops-team, applications, *, production/*, allow
    p, role:ops-team, applications, sync, production/*, allow
    p, role:ops-team, applications, action/*, production/*, allow
    p, role:ops-team, projects, get, production, allow
    
    # Can view other environments
    p, role:ops-team, applications, get, */*, allow
    p, role:ops-team, projects, get, *, allow
    
    # Can manage clusters
    p, role:ops-team, clusters, get, *, allow
    p, role:ops-team, clusters, update, *, allow
    
    g, ops-team, role:ops-team
    g, sre-team@example.com, role:ops-team
    
    # ============================================
    # Security Team - Audit and Policy
    # ============================================
    # Read-only access to everything
    p, role:security-team, applications, get, */*, allow
    p, role:security-team, projects, get, *, allow
    p, role:security-team, repositories, get, *, allow
    p, role:security-team, clusters, get, *, allow
    p, role:security-team, accounts, get, *, allow
    p, role:security-team, certificates, get, *, allow
    
    # Can view logs
    p, role:security-team, logs, get, */*, allow
    
    g, security-team, role:security-team
    g, security@example.com, role:security-team
    
    # ============================================
    # Read-Only Role - Viewers
    # ============================================
    p, role:readonly, applications, get, */*, allow
    p, role:readonly, projects, get, *, allow
    p, role:readonly, repositories, get, *, allow
    p, role:readonly, clusters, get, *, allow
    
    g, viewers, role:readonly
    g, viewer@example.com, role:readonly
    
    # ============================================
    # CI/CD Service Account
    # ============================================
    # Can create and sync applications
    p, role:cicd, applications, create, */*, allow
    p, role:cicd, applications, update, */*, allow
    p, role:cicd, applications, sync, */*, allow
    p, role:cicd, applications, get, */*, allow
    
    g, proj:default:cicd, role:cicd
EOF
```

### Step 2: Test RBAC Policies

> **What:** Test RBAC Policies.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
# Create test user accounts
kubectl create secret generic argocd-local-users -n argocd \
  --from-literal=dev-user.password='$2a$10$...' \
  --from-literal=qa-user.password='$2a$10$...' \
  --from-literal=ops-user.password='$2a$10$...'

# Test dev-user permissions
argocd login argocd.example.com --username dev-user --password devpass

# Should succeed (dev project)
argocd app list --project development

# Should fail (production project)
argocd app list --project production

# Test RBAC can-i
argocd account can-i sync applications 'development/*'
argocd account can-i sync applications 'production/*'
```

## Exercise 2: Configure SSO Authentication

### Step 1: Configure OIDC with Keycloak

> **What:** Configure OIDC with Keycloak.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cm
  namespace: argocd
data:
  # OIDC Configuration
  oidc.config: |
    name: Keycloak
    issuer: https://keycloak.example.com/realms/argocd
    clientID: argocd
    clientSecret: \$oidc.keycloak.clientSecret
    requestedScopes:
    - openid
    - profile
    - email
    - groups
    
    # Optional: Use ID token for user authentication
    requestedIDTokenClaims:
      groups:
        essential: true
    
    # Logout URL
    logoutURL: https://keycloak.example.com/realms/argocd/protocol/openid-connect/logout
---
apiVersion: v1
kind: Secret
metadata:
  name: argocd-secret
  namespace: argocd
type: Opaque
stringData:
  oidc.keycloak.clientSecret: "your-client-secret-here"
EOF

# Restart ArgoCD server
kubectl rollout restart deployment argocd-server -n argocd
```

### Step 2: Configure SAML with Azure AD (Alternative)

> **What:** Configure SAML with Azure AD (Alternative).
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cm
  namespace: argocd
data:
  # SAML Configuration
  dex.config: |
    connectors:
    - type: saml
      id: azure-ad
      name: Azure AD
      config:
        ssoURL: https://login.microsoftonline.com/<tenant-id>/saml2
        entityIssuer: https://argocd.example.com/api/dex/callback
        caData: |
          -----BEGIN CERTIFICATE-----
          <Azure AD certificate>
          -----END CERTIFICATE-----
        redirectURI: https://argocd.example.com/api/dex/callback
        usernameAttr: email
        emailAttr: email
        groupsAttr: groups
EOF
```

## Exercise 3: Secure Repository Access

### Step 1: Configure SSH Key for Private Repositories

> **What:** Configure SSH Key for Private Repositories.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
# Generate deploy key
ssh-keygen -t ed25519 -C "argocd-deploy-key" -f argocd-deploy-key -N ""

# Add public key to GitHub/GitLab as deploy key
cat argocd-deploy-key.pub

# Create secret in ArgoCD
kubectl create secret generic repo-deploy-key \
  --from-file=sshPrivateKey=argocd-deploy-key \
  -n argocd

kubectl label secret repo-deploy-key \
  argocd.argoproj.io/secret-type=repository \
  -n argocd

# Add repository with SSH key
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: private-repo
  namespace: argocd
  labels:
    argocd.argoproj.io/secret-type: repository
type: Opaque
stringData:
  type: git
  url: git@github.com:yourorg/private-repo.git
  sshPrivateKey: |
EOF
cat argocd-deploy-key >> /tmp/repo-secret.yaml
kubectl apply -f /tmp/repo-secret.yaml
```

### Step 2: Configure Git Repository Credentials Template

> **What:** Configure Git Repository Credentials Template.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: github-https-creds
  namespace: argocd
  labels:
    argocd.argoproj.io/secret-type: repo-creds
type: Opaque
stringData:
  type: git
  url: https://github.com/yourorg
  username: git
  password: ghp_YourGitHubPersonalAccessToken
EOF

# Now any repo matching https://github.com/yourorg/* will use these creds
```

## Exercise 4: Integrate OPA for Policy Enforcement

### Step 1: Deploy OPA Gatekeeper

> **What:** Deploy OPA Gatekeeper.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
# Install OPA Gatekeeper
kubectl apply -f \
  https://raw.githubusercontent.com/open-policy-agent/gatekeeper/master/deploy/gatekeeper.yaml

# Wait for Gatekeeper
kubectl wait --for=condition=ready pod \
  -l control-plane=controller-manager \
  -n gatekeeper-system \
  --timeout=300s
```

### Step 2: Create Constraint Templates for ArgoCD

> **What:** Create Constraint Templates for ArgoCD.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
# Require labels
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: argocdapprequiredlabels
spec:
  crd:
    spec:
      names:
        kind: ArgocdAppRequiredLabels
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
      package argocdapprequiredlabels
      
      violation[{"msg": msg, "details": {"missing_labels": missing}}] {
        provided := {label | input.review.object.metadata.labels[label]}
        required := {label | label := input.parameters.labels[_]}
        missing := required - provided
        count(missing) > 0
        msg := sprintf("Application must have labels: %v", [missing])
      }
---
# Apply constraint
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: ArgocdAppRequiredLabels
metadata:
  name: must-have-team-label
spec:
  match:
    kinds:
    - apiGroups: ["argoproj.io"]
      kinds: ["Application"]
  parameters:
    labels:
    - team
    - environment
    - cost-center
EOF
```

### Step 3: Create Policy for Resource Limits

> **What:** Create Policy for Resource Limits.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: argocdresourcelimits
spec:
  crd:
    spec:
      names:
        kind: ArgocdResourceLimits
  targets:
  - target: admission.k8s.gatekeeper.sh
    rego: |
      package argocdresourcelimits
      
      violation[{"msg": msg}] {
        container := input.review.object.spec.template.spec.containers[_]
        not container.resources.limits.cpu
        msg := sprintf("Container %v must have CPU limits", [container.name])
      }
      
      violation[{"msg": msg}] {
        container := input.review.object.spec.template.spec.containers[_]
        not container.resources.limits.memory
        msg := sprintf("Container %v must have memory limits", [container.name])
      }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: ArgocdResourceLimits
metadata:
  name: must-have-limits
spec:
  enforcementAction: deny
  match:
    namespaceSelector:
      matchLabels:
        managed-by: argocd
EOF
```

## Exercise 5: Implement Secrets Management

### Step 1: Install Sealed Secrets

> **What:** Install Sealed Secrets.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
# Install Sealed Secrets controller
kubectl apply -f \
  https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/controller.yaml

# Install kubeseal CLI
wget https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/kubeseal-0.24.0-linux-amd64.tar.gz
tar xfz kubeseal-0.24.0-linux-amd64.tar.gz
sudo install -m 755 kubeseal /usr/local/bin/kubeseal
```

### Step 2: Create Sealed Secrets

> **What:** Create Sealed Secrets.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
# Create regular secret (don't commit this!)
kubectl create secret generic mysecret \
  --from-literal=username=admin \
  --from-literal=password=secret123 \
  --dry-run=client -o yaml > secret.yaml

# Seal the secret
kubeseal -f secret.yaml -w sealed-secret.yaml \
  --controller-name=sealed-secrets-controller \
  --controller-namespace=kube-system

# Commit sealed secret to Git (safe to commit)
cat sealed-secret.yaml
```

```yaml
apiVersion: bitnami.com/v1alpha1
kind: SealedSecret
metadata:
  name: mysecret
  namespace: default
spec:
  encryptedData:
    username: AgBy3i4OJSWK+PiTySYZZA9rO43c...
    password: AgBy3i4OJSWK+PiTySYZZA9rO43c...
  template:
    metadata:
      name: mysecret
      namespace: default
    type: Opaque
```

### Step 3: ArgoCD Application with Sealed Secrets

> **What:** ArgoCD Application with Sealed Secrets.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
mkdir -p ~/gitops-sealed-secrets/base

cat <<EOF > ~/gitops-sealed-secrets/base/sealed-secret.yaml
apiVersion: bitnami.com/v1alpha1
kind: SealedSecret
metadata:
  name: app-credentials
  namespace: production
spec:
  encryptedData:
    database-url: AgBy3i4OJSWK...
    api-key: AgBy3i4OJSWK...
  template:
    type: Opaque
EOF

cat <<EOF > ~/gitops-sealed-secrets/base/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app
  namespace: production
spec:
  replicas: 3
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      containers:
      - name: app
        image: myapp:v1
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: app-credentials
              key: database-url
        - name: API_KEY
          valueFrom:
            secretKeyRef:
              name: app-credentials
              key: api-key
EOF

# Commit and push
cd ~/gitops-sealed-secrets
git add .
git commit -m "Add sealed secrets"
git push
```

## Exercise 6: Enable Audit Logging

### Step 1: Configure ArgoCD Audit Logs

> **What:** Configure ArgoCD Audit Logs.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cmd-params-cm
  namespace: argocd
data:
  # Enable audit logging
  server.enable.audit: "true"
  
  # Log level
  server.log.level: "info"
  server.log.format: "json"
EOF

# Restart server to apply changes
kubectl rollout restart deployment argocd-server -n argocd
```

### Step 2: Configure Application Change Audit

> **What:** Configure Application Change Audit.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cm
  namespace: argocd
data:
  # Application controller webhook
  application.instanceLabelKey: argocd.argoproj.io/instance
  
  # Resource tracking method
  application.resourceTrackingMethod: annotation+label
  
  # Audit settings
  resource.customizations.health.argoproj.io_Application: |
    hs = {}
    hs.status = "Healthy"
    if obj.status ~= nil then
      if obj.status.health ~= nil then
        hs.status = obj.status.health.status
        hs.message = obj.status.health.message
      end
    end
    return hs
EOF
```

### Step 3: Ship Audit Logs to Elasticsearch (Optional)

> **What:** Ship Audit Logs to Elasticsearch (Optional).
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: fluent-bit-config
  namespace: argocd
data:
  fluent-bit.conf: |
    [INPUT]
        Name              tail
        Path              /var/log/containers/argocd-server-*.log
        Parser            docker
        Tag               argocd.audit
        Refresh_Interval  5
    
    [FILTER]
        Name                parser
        Match               argocd.audit
        Key_Name            log
        Parser              json
        Reserve_Data        True
    
    [OUTPUT]
        Name            es
        Match           argocd.audit
        Host            elasticsearch.logging.svc.cluster.local
        Port            9200
        Index           argocd-audit
        Type            _doc
EOF
```

## Exercise 7: Security Monitoring

### Step 1: Create Prometheus Rules for Security Events

> **What:** Create Prometheus Rules for Security Events.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: argocd-security-alerts
  namespace: argocd
spec:
  groups:
  - name: argocd.security
    interval: 30s
    rules:
    # Alert on failed login attempts
    - alert: ArgoCDHighFailedLogins
      expr: |
        rate(argocd_server_login_failures_total[5m]) > 5
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High number of failed ArgoCD login attempts"
        description: "{{ $value }} failed login attempts in the last 5 minutes"
    
    # Alert on unauthorized access attempts
    - alert: ArgoCDUnauthorizedAccess
      expr: |
        rate(argocd_server_api_request_total{code=~"401|403"}[5m]) > 10
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High number of unauthorized ArgoCD API requests"
    
    # Alert on manual application changes
    - alert: ArgoCDManualAppChange
      expr: |
        rate(argocd_app_k8s_request_total{verb=~"update|patch|delete",initiator!="argocd"}[10m]) > 0
      labels:
        severity: info
      annotations:
        summary: "Manual change detected in ArgoCD-managed application"
    
    # Alert on sync failures
    - alert: ArgoCDSyncFailures
      expr: |
        rate(argocd_app_sync_total{phase="Failed"}[10m]) > 0.1
      for: 15m
      labels:
        severity: warning
      annotations:
        summary: "High rate of ArgoCD sync failures"
EOF
```

### Step 2: Configure Falco Rules for ArgoCD

> **What:** Configure Falco Rules for ArgoCD.
> **Why:** This defines access controls and policy boundaries before you delegate GitOps operations.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-rules-argocd
  namespace: falco
data:
  argocd_rules.yaml: |
    - rule: Unauthorized ArgoCD Access
      desc: Detect unauthorized access to ArgoCD server
      condition: >
        k8s.ns.name = "argocd" and
        k8s.pod.name startswith "argocd-server" and
        (evt.type = open or evt.type = openat) and
        fd.name = "/etc/argocd/argocd-cm.yaml" and
        proc.pname != "argocd-server"
      output: >
        Unauthorized access to ArgoCD config
        (user=%user.name proc=%proc.name file=%fd.name)
      priority: WARNING
    
    - rule: ArgoCD Secret Access
      desc: Detect access to ArgoCD secrets
      condition: >
        k8s.ns.name = "argocd" and
        evt.type = open and
        fd.name contains "/etc/argocd/secret"
      output: >
        ArgoCD secret file accessed
        (user=%user.name proc=%proc.name file=%fd.name)
      priority: NOTICE
EOF
```

## Validation

### Verify RBAC Configuration

```bash
# Test RBAC policies
argocd account can-i sync applications 'development/*'
argocd account can-i create projects '*'
argocd account can-i delete applications 'production/*'

# List user permissions
argocd account get-user-info

# View RBAC policy
kubectl get configmap argocd-rbac-cm -n argocd -o yaml
```

### Verify OPA Policies

```bash
# Test constraint
kubectl apply -f - <<EOF
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: test-app
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/test/test.git
    path: .
  destination:
    server: https://kubernetes.default.svc
EOF

# Should fail due to missing labels
```

### Verify Sealed Secrets

```bash
# Check sealed secret controller
kubectl get pods -n kube-system | grep sealed-secrets

# Verify sealed secret decryption
kubectl get sealedsecret app-credentials -n production
kubectl get secret app-credentials -n production -o yaml
```

## Key Learnings

1. **RBAC** - Fine-grained access control per project
2. **SSO** - Centralized authentication with OIDC/SAML
3. **Repository security** - Secure credentials management
4. **Policy enforcement** - OPA for compliance
5 **Secrets management** - Sealed Secrets for Git
6. **Audit logging** - Compliance and forensics
7. **Security monitoring** - Real-time threat detection

## References

- [ArgoCD RBAC](https://argo-cd.readthedocs.io/en/stable/operator-manual/rbac/)
- [ArgoCD SSO](https://argo-cd.readthedocs.io/en/stable/operator-manual/user-management/)
- [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets)
- [OPA Gatekeeper](https://open-policy-agent.github.io/gatekeeper/)
