# Module 03: Kubernetes Security

## Overview

This module covers essential security concepts and practices for Kubernetes in enterprise environments. You'll learn about Pod Security Standards, secrets management with HashiCorp Vault, policy enforcement with OPA Gatekeeper, and security best practices.

## Learning Objectives

By the end of this module, you will be able to:

- Implement Pod Security Standards (PSS) and Pod Security Admission
- Integrate HashiCorp Vault for secrets management
- Deploy and configure OPA Gatekeeper for policy enforcement
- Implement security contexts and runtime security
- Use External Secrets Operator for dynamic secrets
- Apply security best practices across the cluster
- Perform security audits and compliance checks

## Prerequisites

- Completed Module 01 (Foundation) and Module 02 (Networking)
- Understanding of Linux security concepts
- Familiarity with authentication and authorization
- Basic cryptography knowledge (certificates, encryption)

## Module Content

### 1. Kubernetes Security Landscape

**Security Layers:**
1. **Infrastructure Security** - Cloud provider, network, nodes
2. **Cluster Security** - RBAC, admission control, audit logs
3. **Container Security** - Image scanning, security contexts, runtime
4. **Application Security** - Code, dependencies, secrets
5. **Data Security** - Encryption at rest and in transit

**Security Principles:**
- **Defense in Depth** - Multiple security layers
- **Least Privilege** - Minimal necessary permissions
- **Zero Trust** - Never trust, always verify
- **Immutability** - Immutable infrastructure and containers

### 2. Pod Security Standards (PSS)

Pod Security Standards define security policies at three levels.

#### Security Levels

**Privileged** - Unrestricted (no restrictions)
- For system-level workloads
- Not recommended for applications

**Baseline** - Minimally restrictive (prevents known privilege escalations)
- Denies: privileged containers, hostNetwork, hostPID, hostIPC, hostPath
- For non-critical applications

**Restricted** - Heavily restricted (hardens against privilege escalation)
- Everything in Baseline plus:
- Requires: runAsNonRoot, seccomp, drops ALL capabilities
- For security-critical applications

#### Pod Security Admission

Enabled by default in Kubernetes 1.25+.

**Namespace Labels:**
```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: production
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
```

**Modes:**
- `enforce`: Reject non-compliant pods
- `audit`: Log violations (allow pods)
- `warn`: Show warning messages (allow pods)

#### Compliant Pod (Restricted)

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    fsGroup: 2000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: app
    image: myapp:1.0
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      runAsNonRoot: true
      runAsUser: 1000
      capabilities:
        drop:
          - ALL
    resources:
      requests:
        cpu: 100m
        memory: 128Mi
      limits:
        cpu: 200m
        memory: 256Mi
    volumeMounts:
    - name: tmp
      mountPath: /tmp
  volumes:
  - name: tmp
    emptyDir: {}
```

### 3. Security Contexts

Control security settings for pods and containers.

#### Pod-Level Security Context

```yaml
spec:
  securityContext:
    runAsUser: 1000          # User ID
    runAsGroup: 3000         # Primary group ID
    fsGroup: 2000            # Volume ownership group
    runAsNonRoot: true       # Enforce non-root
    fsGroupChangePolicy: OnRootMismatch  # Performance
    seccompProfile:
      type: RuntimeDefault   # Seccomp profile
    supplementalGroups:      # Additional groups
      - 4000
```

#### Container-Level Security Context

```yaml
containers:
- name: app
  securityContext:
    runAsUser: 2000
    runAsGroup: 3000
    runAsNonRoot: true
    readOnlyRootFilesystem: true
    allowPrivilegeEscalation: false
    privileged: false
    capabilities:
      drop:
        - ALL
      add:
        - NET_BIND_SERVICE  # Bind to ports < 1024
    seLinuxOptions:
      level: "s0:c123,c456"
```

#### AppArmor

```yaml
metadata:
  annotations:
    container.apparmor.security.beta.kubernetes.io/app: runtime/default
```

#### Seccomp Profiles

**Default Runtime Profile:**
```yaml
securityContext:
  seccompProfile:
    type: RuntimeDefault
```

**Custom Profile:**
```yaml
securityContext:
  seccompProfile:
    type: Localhost
    localhostProfile: profiles/audit.json
```

### 4. HashiCorp Vault Integration

Vault provides secrets management and dynamic credentials.

#### Installing Vault

```bash
# Add Vault Helm repo
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update

# Install Vault in dev mode
helm install vault hashicorp/vault \
  --namespace vault \
  --create-namespace \
  --set "server.dev.enabled=true"

# Production mode (HA with Raft)
helm install vault hashicorp/vault \
  --namespace vault \
  --create-namespace \
  --set "server.ha.enabled=true" \
  --set "server.ha.raft.enabled=true"
```

#### Kubernetes Authentication

```bash
# Enable Kubernetes auth
kubectl exec -n vault vault-0 -- vault auth enable kubernetes

# Configure Kubernetes auth
kubectl exec -n vault vault-0 -- vault write auth/kubernetes/config \
  kubernetes_host="https://kubernetes.default.svc:443"

# Create policy
kubectl exec -n vault vault-0 -- vault policy write app-policy - <<EOF
path "secret/data/app/*" {
  capabilities = ["read"]
}
EOF

# Create role
kubectl exec -n vault vault-0 -- vault write auth/kubernetes/role/app-role \
  bound_service_account_names=app-sa \
  bound_service_account_namespaces=default \
  policies=app-policy \
  ttl=24h
```

#### Vault Agent Injector

Automatically injects secrets into pods.

**ServiceAccount:**
```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: app-sa
  namespace: default
```

**Pod with Vault Annotations:**
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: vault-example
  annotations:
    vault.hashicorp.com/agent-inject: "true"
    vault.hashicorp.com/role: "app-role"
    vault.hashicorp.com/agent-inject-secret-database: "secret/data/app/database"
    vault.hashicorp.com/agent-inject-template-database: |
      {{- with secret "secret/data/app/database" -}}
      postgresql://{{ .Data.data.username }}:{{ .Data.data.password }}@postgres:5432/myapp
      {{- end }}
spec:
  serviceAccountName: app-sa
  containers:
  - name: app
    image: myapp:1.0
    command: ["/bin/sh"]
    args: ["-c", "cat /vault/secrets/database && sleep 3600"]
```

**Secrets appear at `/vault/secrets/<name>`**

### 5. External Secrets Operator

Syncs secrets from external providers to Kubernetes Secrets.

#### Installation

```bash
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

helm install external-secrets \
  external-secrets/external-secrets \
  --namespace external-secrets-system \
  --create-namespace
```

#### SecretStore (Vault Backend)

```yaml
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-backend
  namespace: default
spec:
  provider:
    vault:
      server: "http://vault.vault:8200"
      path: "secret"
      version: "v2"
      auth:
        kubernetes:
          mountPath: "kubernetes"
          role: "app-role"
          serviceAccountRef:
            name: "app-sa"
```

#### ExternalSecret

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: app-database-secret
  namespace: default
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: database-credentials
    creationPolicy: Owner
  data:
  - secretKey: username
    remoteRef:
      key: app/database
      property: username
  - secretKey: password
    remoteRef:
      key: app/database
      property: password
```

**Result**: Creates Kubernetes Secret `database-credentials`

### 6. OPA Gatekeeper

Policy enforcement using Open Policy Agent.

#### Installation

```bash
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.15.0/deploy/gatekeeper.yaml

# Verify installation
kubectl get pods -n gatekeeper-system
```

#### ConstraintTemplate

Defines policy logic (Rego language).

```yaml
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
        
        violation[{"msg": msg, "details": {"missing_labels": missing}}] {
          provided := {label | input.review.object.metadata.labels[label]}
          required := {label | label := input.parameters.labels[_]}
          missing := required - provided
          count(missing) > 0
          msg := sprintf("Missing required labels: %v", [missing])
        }
```

#### Constraint

Enforces the policy.

```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: require-app-labels
spec:
  match:
    kinds:
      - apiGroups: ["apps"]
        kinds: ["Deployment"]
    namespaces:
      - production
  parameters:
    labels:
      - app
      - environment
      - owner
```

#### Common Constraints

**Require Container Limits:**
```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sContainerLimits
metadata:
  name: container-must-have-limits
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
  parameters:
    cpu: "2000m"
    memory: "4Gi"
```

**Block Privileged Containers:**
```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sPSPPrivilegedContainer
metadata:
  name: block-privileged-containers
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
```

**Require Image Registry:**
```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sAllowedRepos
metadata:
  name: allowed-repos
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
  parameters:
    repos:
      - "myregistry.io/"
      - "docker.io/library/"
```

### 7. Network Security

Covered in Module 02, but key points:

**Network Policies:**
- Default deny all traffic
- Explicitly allow required flows
- Isolate namespaces
- Control egress

**Service Mesh (Module 05):**
- mTLS between services
- Authorization policies
- End-to-end encryption

### 8. Image Security

#### Image Scanning

**Trivy** - Vulnerability scanner:
```bash
# Install Trivy
brew install aquasecurity/trivy/trivy

# Scan image
trivy image nginx:1.25

# Scan for critical vulnerabilities only
trivy image --severity CRITICAL nginx:1.25

# Scan Kubernetes manifests
trivy config deployment.yaml
```

#### Image Policy

**Always use specific tags** (not `:latest`):
```yaml
containers:
- name: app
  image: myapp:v1.2.3  # ✓ Good
  # image: myapp:latest  # ✗ Bad
```

**Use private registries:**
```yaml
imagePullSecrets:
- name: registry-credentials
```

**Image Pull Policy:**
```yaml
containers:
- name: app
  image: myapp:v1.2.3
  imagePullPolicy: Always  # Always pull (recommended for mutable tags)
  # imagePullPolicy: IfNotPresent  # Pull if not cached
  # imagePullPolicy: Never  # Never pull
```

### 9. Runtime Security

#### Falco

Runtime security monitoring.

```bash
# Install Falco
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo update

helm install falco falcosecurity/falco \
  --namespace falco-system \
  --create-namespace \
  --set ebpf.enabled=true
```

**Falco detects:**
- Shell execution in containers
- Unauthorized file access
- Privilege escalation
- Unusual network activity

#### KubeArmor

Container-aware runtime security.

```bash
# Install KubeArmor
kubectl apply -f https://raw.githubusercontent.com/kubearmor/KubeArmor/main/deployments/get/kubearmor.yaml

# Verify
kubectl get pods -n kube-system -l kubearmor-app=kubearmor
```

**KubeArmor Policy:**
```yaml
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: block-pkg-mgmt-tools
  namespace: default
spec:
  selector:
    matchLabels:
      app: web
  process:
    matchPaths:
    - path: /usr/bin/apt
    - path: /usr/bin/apt-get
    - path: /bin/yum
  action:
    Block
```

### 10. Audit Logging

Track API server activity for compliance and security.

**Audit Policy:**
```yaml
apiVersion: audit.k8s.io/v1
kind: Policy
rules:
  # Log secret access at RequestResponse level
  - level: RequestResponse
    resources:
    - group: ""
      resources: ["secrets"]
  
  # Log pod exec and portforward
  - level: Request
    verbs: ["create"]
    resources:
    - group: ""
      resources: ["pods/exec", "pods/portforward"]
  
  # Log metadata for everything else
  - level: Metadata
    omitStages:
      - RequestReceived
```

**Enable on API Server:**
```yaml
# In kube-apiserver manifest
--audit-policy-file=/etc/kubernetes/audit-policy.yaml
--audit-log-path=/var/log/kubernetes/audit.log
--audit-log-maxage=30
--audit-log-maxbackup=10
--audit-log-maxsize=100
```

### 11. Secrets Management Best Practices

**DO:**
- Use Vault or External Secrets Operator
- Encrypt secrets at rest (encryption provider)
- Rotate secrets regularly
- Use per-environment secrets
- Limit secret access with RBAC
- Use short-lived credentials

**DON'T:**
- Store secrets in Git
- Use environment variables for secrets (prefer volumes)
- Share secrets across namespaces
- Use default service account
- Log secret values

**Sealed Secrets** (GitOps alternative):
```bash
# Install Sealed Secrets controller
kubectl apply -f https://github.com/bitnami-labs/sealed-secrets/releases/download/v0.24.0/controller.yaml

# Install kubeseal CLI
brew install kubeseal

# Create sealed secret
kubectl create secret generic mysecret \
  --from-literal=password=secretvalue \
  --dry-run=client -o yaml | \
  kubeseal -o yaml > sealed-secret.yaml

# Commit sealed-secret.yaml to Git (safe)
```

## Hands-On Labs

### Lab 1: Pod Security Standards
See `labs/03-security/lab1-pod-security.md`

**Objectives:**
- Configure namespace with restricted PSS
- Deploy non-compliant pod (observe rejection)
- Fix pod to be compliant
- Test security context settings

### Lab 2: Vault Integration
See `labs/03-security/lab2-vault.md`

**Objectives:**
- Install Vault in dev mode
- Configure Kubernetes auth
- Use Vault Agent Injector
- Implement External Secrets Operator

### Lab 3: OPA Gatekeeper
See `labs/03-security/lab3-gatekeeper.md`

**Objectives:**
- Install Gatekeeper
- Create ConstraintTemplate
- Apply constraints
- Test policy enforcement

## Quick Reference

### Security Context

```yaml
# Pod level
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  fsGroup: 2000
  seccompProfile:
    type: RuntimeDefault

# Container level
containers:
- name: app
  securityContext:
    allowPrivilegeEscalation: false
    readOnlyRootFilesystem: true
    capabilities:
      drop: [ALL]
```

### Vault Commands

```bash
# Login to Vault
export VAULT_ADDR=http://localhost:8200
vault login <token>

# Write secret
vault kv put secret/app/database username=admin password=secret123

# Read secret
vault kv get secret/app/database

# List secrets
vault kv list secret/app/

# Create policy
vault policy write my-policy policy.hcl

# Create Kubernetes auth role
vault write auth/kubernetes/role/my-role \
  bound_service_account_names=my-sa \
  bound_service_account_namespaces=default \
  policies=my-policy
```

### Gatekeeper Commands

```bash
# List constraint templates
kubectl get constrainttemplates

# List constraints
kubectl get constraints

# View violations
kubectl get k8srequiredlabels -o yaml

# Test policy (dry-run)
kubectl apply -f deployment.yaml --dry-run=server
```

## Security Best Practices

### Cluster Level

1. **Enable RBAC** - Grant minimum necessary permissions
2. **Use Network Policies** - Default deny, explicit allow
3. **Enable Pod Security Admission** - Enforce security standards
4. **Audit logging** - Track all API operations
5. **Regular updates** - Keep Kubernetes and components updated
6. **Node security** - Harden OS, use minimal images

### Workload Level

1. **Security contexts** - runAsNonRoot, readOnlyRootFilesystem
2. **Resource limits** - Prevent resource exhaustion
3. **Health checks** - Detect and restart failed containers
4. **Image security** - Scan for vulnerabilities, use specific tags
5. **Secrets management** - Use Vault, never hardcode
6. **Least privilege** - Minimal capabilities and permissions

### Development Practices

1. **Shift left** - Security in CI/CD pipeline
2. **Image scanning** - Automated in build process
3. **Policy as code** - Gatekeeper, Kyverno
4. **Security testing** - Penetration testing, chaos engineering
5. **Compliance** - CIS benchmarks, PCI-DSS, SOC2

## Troubleshooting

### Pod Fails PSS

```bash
# Check namespace labels
kubectl get namespace <ns> -o yaml | grep pod-security

# Describe pod to see rejection reason
kubectl describe pod <pod-name>

# Test with warning mode first
kubectl label namespace <ns> pod-security.kubernetes.io/warn=restricted

# Fix security context
# - Add runAsNonRoot: true
# - Drop ALL capabilities
# - Set readOnlyRootFilesystem: true
```

### Vault Connection Issues

```bash
# Check Vault pod status
kubectl get pods -n vault

# View Vault logs
kubectl logs -n vault vault-0

# Test connectivity from pod
kubectl run test --image=curlimages/curl -it --rm -- \
  curl http://vault.vault:8200/v1/sys/health

# Check service account token
kubectl exec <pod-name> -- cat /var/run/secrets/kubernetes.io/serviceaccount/token
```

### Gatekeeper Not Enforcing

```bash
# Check Gatekeeper pods
kubectl get pods -n gatekeeper-system

# View webhook configuration
kubectl get validatingwebhookconfigurations

# Check constraint status
kubectl get constraint <constraint-name> -o yaml

# View Gatekeeper logs
kubectl logs -n gatekeeper-system -l control-plane=controller-manager

# Verify constraint matches resources
kubectl get <resource-type> -l <labels-in-constraint>
```

## Security Scanning Tools

| Tool | Purpose | Integration |
|------|---------|-------------|
| Trivy | Vulnerability scanning | CLI, CI/CD |
| Falco | Runtime security | Sidecar, DaemonSet |
| KubeArmor | Runtime protection | DaemonSet |
| kube-bench | CIS benchmarks | Job |
| kube-hunter | Penetration testing | Job |
| Polaris | Configuration audit | CLI, Admission Controller |

## Additional Resources

- [Kubernetes Security Documentation](https://kubernetes.io/docs/concepts/security/)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [HashiCorp Vault on Kubernetes](https://www.vaultproject.io/docs/platform/k8s)
- [OPA Gatekeeper](https://open-policy-agent.github.io/gatekeeper/)
- [CIS Kubernetes Benchmark](https://www.cisecurity.org/benchmark/kubernetes)

## Next Steps

After completing this module, proceed to:
- **Module 04: Observability** - Security monitoring and auditing
- **Module 05: Service Mesh** - mTLS and authentication
- **Module 06: GitOps** - Secure deployment workflows

## Workshop Resources

- Sample manifests: `resources/03-security/`
- Automation scripts: `scripts/03-security/`
- Hands-on labs: `labs/03-security/`
- Projects: `projects/03-security/`
