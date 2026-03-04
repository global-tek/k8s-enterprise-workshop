# Project 01: Multi-Tenant SaaS Platform with Complete Security Stack

## Project Overview

Build a production-ready multi-tenant SaaS platform demonstrating enterprise-grade security controls across all layers: admission control, secrets management, runtime security, and threat detection.

## Scenario

You're building "SecureCloud", a multi-tenant platform hosting different applications for various customers with different compliance requirements:

- **Tenant A (FinTech)**: PCI-DSS compliant, strict isolation, HSM-backed secrets
- **Tenant B (Healthcare)**: HIPAA compliant, audit logging, data encryption
- **Tenant C (Standard)**: Basic security, best practices

Each tenant needs:
- Isolated namespaces with resource quotas
- Automated policy enforcement (OPA Gatekeeper)
- Centralized secrets management (Vault)
- Runtime security monitoring (KubeArmor + Falco)
- Compliance reporting and audit trails

## Duration

6-8 hours (can be split across multiple sessions)

## Prerequisites

- Completed Module 03: Security labs
- Basic understanding of compliance frameworks (PCI-DSS, HIPAA)
- Familiarity with policy-as-code concepts
- KinD cluster with minimum 8GB RAM

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                       Admission Control Layer                   │
│   ┌──────────────┐        ┌──────────────┐                     │
│   │     PSS      │        │     OPA      │                     │
│   │  Enforcer    │        │  Gatekeeper  │                     │
│   └──────┬───────┘        └──────┬───────┘                     │
│          │                       │                             │
│          └───────────┬───────────┘                             │
└────────────────────────┼─────────────────────────────────────┘
                         │ Validate & Mutate
                         ▼
┌────────────────────────────────────────────────────────────────┐
│                    Tenant Namespaces                            │
│                                                                 │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐       │
│  │  Tenant A   │    │  Tenant B   │    │  Tenant C   │       │
│  │  (FinTech)  │    │(Healthcare) │    │ (Standard)  │       │
│  │             │    │             │    │             │       │
│  │ PSS: Restrict│   │PSS: Baseline│   │PSS: Baseline│       │
│  │ Audit: Full  │   │Audit: Full  │   │Audit: Basic │       │
│  │ Network: ISO │   │Network: ISO │   │Network: Std │       │
│  └──────┬──────┘    └──────┬──────┘    └──────┬──────┘       │
│         │                  │                   │               │
└─────────┼──────────────────┼───────────────────┼──────────────┘
          │                  │                   │
          ├──────────────────┴───────────────────┘
          │
          ▼
┌────────────────────────────────────────────────────────────────┐
│                    Secrets Management Layer                     │
│                                                                 │
│         ┌───────────────────────────────────┐                  │
│         │      HashiCorp Vault (HA)         │                  │
│         │  ┌──────────┐    ┌──────────┐    │                  │
│         │  │ K/V v2   │    │ Database │    │                  │
│         │  │ Secrets  │    │ Dynamic  │    │                  │
│         │  └──────────┘    └──────────┘    │                  │
│         │  ┌──────────┐    ┌──────────┐    │                  │
│         │  │   PKI    │    │ Transit  │    │                  │
│         │  │  Engine  │    │ Encrypt  │    │                  │
│         │  └──────────┘    └──────────┘    │                  │
│         └───────────────┬───────────────────┘                  │
│                         │                                      │
│                         ▼                                      │
│         ┌───────────────────────────────────┐                  │
│         │  External Secrets Operator        │                  │
│         │  (Sync to K8s Secrets)            │                  │
│         └───────────────────────────────────┘                  │
└────────────────────────────────────────────────────────────────┘
          │
          ▼
┌────────────────────────────────────────────────────────────────┐
│                   Runtime Security Layer                        │
│                                                                 │
│  ┌──────────────────┐           ┌──────────────────┐          │
│  │   KubeArmor      │           │      Falco       │          │
│  │                  │           │                  │          │
│  │ - LSM/eBPF       │           │ - System calls   │          │
│  │ - File access    │           │ - Network        │          │
│  │ - Process exec   │           │ - Anomaly detect │          │
│  │ - Network        │           │ - Custom rules   │          │
│  └────────┬─────────┘           └────────┬─────────┘          │
│           │                              │                    │
│           └──────────┬───────────────────┘                    │
└──────────────────────┼──────────────────────────────────────────┘
                       │
                       ▼
┌────────────────────────────────────────────────────────────────┐
│              Security Monitoring & Response                     │
│                                                                 │
│  ┌────────────────┐  ┌────────────────┐  ┌────────────────┐  │
│  │ Audit Logs     │  │ Alert Manager  │  │ Incident       │  │
│  │ (Loki/ES)      │  │ (Slack/PD)     │  │ Response       │  │
│  └────────────────┘  └────────────────┘  └────────────────┘  │
└────────────────────────────────────────────────────────────────┘
```

## Project Requirements

### Tenant Requirements

1. **Tenant A (FinTech - PCI-DSS)**
   - Pod Security Standard: Restricted
   - OPA policies: No privilege escalation, no host paths, read-only root FS
   - Secrets: Encrypted at rest + in transit, auto-rotation
   - Runtime: Block all file access outside /app, block network to other namespaces
   - Audit: All API calls logged, security events to SIEM

2. **Tenant B (Healthcare - HIPAA)**
   - Pod Security Standard: Restricted  
   - OPA policies: Required labels for data classification
   - Secrets: Encryption, audit access
   - Runtime: Monitor sensitive file access (/data), detect PHI exfiltration
   - Audit: Full compliance reporting

3. **Tenant C (Standard)**
   - Pod Security Standard: Baseline
   - OPA policies: Resource limits required
   - Secrets: Basic protection
   - Runtime: Detect suspicious behavior
   - Audit: Basic logging

### Security Controls

- **Prevent**: Admission control blocks violations
- **Detect**: Runtime monitoring identifies threats  
- **Respond**: Automated alerts and remediation
- **Audit**: Complete audit trail for compliance

## Implementation Steps

### Phase 1: Platform Foundation (60 minutes)

#### Step 1: Create Tenant Namespaces with Labels

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: tenant-fintech
  labels:
    tenant: fintech
    compliance: pci-dss
    pss-level: restricted
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
---
apiVersion: v1
kind: Namespace
metadata:
  name: tenant-healthcare
  labels:
    tenant: healthcare
    compliance: hipaa
    pss-level: restricted
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
---
apiVersion: v1
kind: Namespace
metadata:
  name: tenant-standard
  labels:
    tenant: standard
    compliance: none
    pss-level: baseline
    pod-security.kubernetes.io/enforce: baseline
    pod-security.kubernetes.io/audit: baseline
    pod-security.kubernetes.io/warn: baseline
---
apiVersion: v1
kind: Namespace
metadata:
  name: platform-security
  labels:
    name: platform-security
EOF

# Create resource quotas
for tenant in fintech healthcare standard; do
  cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: tenant-quota
  namespace: tenant-$tenant
spec:
  hard:
    requests.cpu: "10"
    requests.memory: "20Gi"
    limits.cpu: "20"
    limits.memory: "40Gi"
    pods: "50"
    services: "20"
    persistentvolumeclaims: "10"
---
apiVersion: v1
kind: LimitRange
metadata:
  name: tenant-limits
  namespace: tenant-$tenant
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
EOF
done
```

### Phase 2: Admission Control with OPA Gatekeeper (90 minutes)

#### Step 2: Deploy OPA Gatekeeper

```bash
# Deploy Gatekeeper
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.14.0/deploy/gatekeeper.yaml

# Wait for deployment
kubectl wait --for=condition=ready pod -l control-plane=controller-manager -n gatekeeper-system --timeout=300s

# Verify
kubectl get pods -n gatekeeper-system
```

#### Step 3: Create Baseline Constraint Templates

```bash
cat <<EOF | kubectl apply -f -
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
---
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8sblockprivileged
spec:
  crd:
    spec:
      names:
        kind: K8sBlockPrivileged
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8sblockprivileged

        violation[{"msg": msg}] {
          container := input_containers[_]
          container.securityContext.privileged
          msg := sprintf("Privileged containers not allowed: %v", [container.name])
        }

        input_containers[c] {
          c := input.review.object.spec.containers[_]
        }

        input_containers[c] {
          c := input.review.object.spec.initContainers[_]
        }
---
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8srequirereadonlyroot
spec:
  crd:
    spec:
      names:
        kind: K8sRequireReadOnlyRoot
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8srequirereadonlyroot

        violation[{"msg": msg}] {
          container := input_containers[_]
          not container.securityContext.readOnlyRootFilesystem == true
          msg := sprintf("Container must use read-only root filesystem: %v", [container.name])
        }

        input_containers[c] {
          c := input.review.object.spec.containers[_]
        }

        input_containers[c] {
          c := input.review.object.spec.initContainers[_]
        }
---
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8sblockhost namespace
spec:
  crd:
    spec:
      names:
        kind: K8sBlockHostNamespace
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8sblockhostnamespace

        violation[{"msg": msg}] {
          input.review.object.spec.hostNetwork
          msg := "HostNetwork is not allowed"
        }

        violation[{"msg": msg}] {
          input.review.object.spec.hostPID
          msg := "HostPID is not allowed"
        }

        violation[{"msg": msg}] {
          input.review.object.spec.hostIPC
          msg := "HostIPC is not allowed"
        }
EOF
```

#### Step 4: Apply Constraints per Tenant

```bash
# FinTech (Strictest)
cat <<EOF | kubectl apply -f -
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: fintech-required-labels
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-fintech"]
  parameters:
    labels:
      - "app"
      - "version"
      - "owner"
      - "data-classification"
      - "compliance"
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sBlockPrivileged
metadata:
  name: fintech-block-privileged
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-fintech"]
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequireReadOnlyRoot
metadata:
  name: fintech-readonly-root
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-fintech"]
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sBlockHostNamespace
metadata:
  name: fintech-block-host
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-fintech"]
EOF

# Healthcare (Similar to FinTech)
cat <<EOF | kubectl apply -f -
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: healthcare-required-labels
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-healthcare"]
  parameters:
    labels:
      - "app"
      - "phi-data"
      - "compliance"
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sBlockPrivileged
metadata:
  name: healthcare-block-privileged
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-healthcare"]
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sBlockHostNamespace
metadata:
  name: healthcare-block-host
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-healthcare"]
EOF

# Standard (Basic policies)
cat <<EOF | kubectl apply -f -
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: standard-required-labels
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-standard"]
  parameters:
    labels:
      - "app"
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sBlockPrivileged
metadata:
  name: standard-block-privileged
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaces: ["tenant-standard"]
EOF
```

### Phase 3: Centralized Secrets Management (90 minutes)

#### Step 5: Deploy HashiCorp Vault in HA Mode

```bash
# Add Helm repo
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update

# Deploy Vault with HA Raft storage
cat <<EOF > vault-values.yaml
server:
  ha:
    enabled: true
    replicas: 3
    raft:
      enabled: true
      setNodeId: true
      config: |
        ui = true
        listener "tcp" {
          tls_disable = 1
          address = "[::]:8200"
          cluster_address = "[::]:8201"
        }
        storage "raft" {
          path = "/vault/data"
        }
        service_registration "kubernetes" {}
  dataStorage:
    enabled: true
    size: 10Gi
  auditStorage:
    enabled: true
    size: 5Gi
ui:
  enabled: true
  serviceType: "ClusterIP"
injector:
  enabled: false
EOF

helm install vault hashicorp/vault \
  --namespace platform-security \
  --values vault-values.yaml \
  --wait

# Wait for pods
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=vault -n platform-security --timeout=300s
```

#### Step 6: Initialize and Unseal Vault

```bash
# Initialize Vault (first pod)
kubectl exec -n platform-security vault-0 -- vault operator init \
  -key-shares=5 \
  -key-threshold=3 \
  -format=json > vault-keys.json

# Extract keys
VAULT_UNSEAL_KEY_1=$(cat vault-keys.json | jq -r '.unseal_keys_b64[0]')
VAULT_UNSEAL_KEY_2=$(cat vault-keys.json | jq -r '.unseal_keys_b64[1]')
VAULT_UNSEAL_KEY_3=$(cat vault-keys.json | jq -r '.unseal_keys_b64[2]')
VAULT_ROOT_TOKEN=$(cat vault-keys.json | jq -r '.root_token')

# Unseal all replicas
for pod in vault-0 vault-1 vault-2; do
  kubectl exec -n platform-security $pod -- vault operator unseal $VAULT_UNSEAL_KEY_1
  kubectl exec -n platform-security $pod -- vault operator unseal $VAULT_UNSEAL_KEY_2
  kubectl exec -n platform-security $pod -- vault operator unseal $VAULT_UNSEAL_KEY_3
done

# Join raft cluster
kubectl exec -n platform-security vault-1 -- vault operator raft join http://vault-0.vault-internal:8200
kubectl exec -n platform-security vault-2 -- vault operator raft join http://vault-0.vault-internal:8200

echo "Vault Root Token: $VAULT_ROOT_TOKEN"
echo "Save this token securely!"
```

#### Step 7: Configure Vault for Tenants

```bash
# Export root token
export VAULT_TOKEN=$VAULT_ROOT_TOKEN

# Enable Kubernetes auth
kubectl exec -n platform-security vault-0 -- vault auth enable kubernetes

# Configure Kubernetes auth
kubectl exec -n platform-security vault-0 -- vault write auth/kubernetes/config \
  kubernetes_host="https://kubernetes.default.svc:443"

# Enable KV v2 secrets engine for each tenant
for tenant in fintech healthcare standard; do
  kubectl exec -n platform-security vault-0 -- vault secrets enable -path=tenant-$tenant kv-v2
done

# Create sample secrets
kubectl exec -n platform-security vault-0 -- vault kv put tenant-fintech/database/config \
  username=fintech_app \
  password=super_secure_password \
  host=postgres.tenant-fintech.svc.cluster.local \
  port=5432

kubectl exec -n platform-security vault-0 -- vault kv put tenant-healthcare/api/credentials \
  api_key=healthcare_api_key_12345 \
  api_secret=healthcare_secret_67890

kubectl exec -n platform-security vault-0 -- vault kv put tenant-standard/app/config \
  feature_flag=enabled \
  max_connections=100
```

#### Step 8: Create Vault Policies per Tenant

```bash
# FinTech policy
kubectl exec -n platform-security vault-0 -- vault policy write fintech-policy - <<EOF
path "tenant-fintech/*" {
  capabilities = ["read", "list"]
}
path "tenant-fintech/data/*" {
  capabilities = ["read", "list"]
}
EOF

# Healthcare policy
kubectl exec -n platform-security vault-0 -- vault policy write healthcare-policy - <<EOF
path "tenant-healthcare/*" {
  capabilities = ["read", "list"]
}
path "tenant-healthcare/data/*" {
  capabilities = ["read", "list"]
}
EOF

# Standard policy
kubectl exec -n platform-security vault-0 -- vault policy write standard-policy - <<EOF
path "tenant-standard/*" {
  capabilities = ["read", "list"]
}
path "tenant-standard/data/*" {
  capabilities = ["read", "list"]
}
EOF
```

#### Step 9: Create Kubernetes Service Accounts and Roles

```bash
for tenant in fintech healthcare standard; do
  # Create service account
  kubectl create serviceaccount vault-auth -n tenant-$tenant
  
  # Bind to Vault role
  kubectl exec -n platform-security vault-0 -- vault write auth/kubernetes/role/$tenant \
    bound_service_account_names=vault-auth \
    bound_service_account_namespaces=tenant-$tenant \
    policies=${tenant}-policy \
    ttl=24h
done
```

### Phase 4: External Secrets Operator (60 minutes)

#### Step 10: Deploy External Secrets Operator

```bash
# Add Helm repo
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

# Install ESO
helm install external-secrets external-secrets/external-secrets \
  --namespace platform-security \
  --wait

# Verify
kubectl get pods -n platform-security -l app.kubernetes.io/name=external-secrets
```

#### Step 11: Create SecretStore per Tenant

```bash
# FinTech SecretStore
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-backend
  namespace: tenant-fintech
spec:
  provider:
    vault:
      server: "http://vault.platform-security.svc.cluster.local:8200"
      path: "tenant-fintech"
      version: "v2"
      auth:
        kubernetes:
          mountPath: "kubernetes"
          role: "fintech"
          serviceAccountRef:
            name: "vault-auth"
EOF

# Healthcare SecretStore
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-backend
  namespace: tenant-healthcare
spec:
  provider:
    vault:
      server: "http://vault.platform-security.svc.cluster.local:8200"
      path: "tenant-healthcare"
      version: "v2"
      auth:
        kubernetes:
          mountPath: "kubernetes"
          role: "healthcare"
          serviceAccountRef:
            name: "vault-auth"
EOF

# Standard SecretStore
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-backend
  namespace: tenant-standard
spec:
  provider:
    vault:
      server: "http://vault.platform-security.svc.cluster.local:8200"
      path: "tenant-standard"
      version: "v2"
      auth:
        kubernetes:
          mountPath: "kubernetes"
          role: "standard"
          serviceAccountRef:
            name: "vault-auth"
EOF
```

#### Step 12: Create ExternalSecrets

```bash
# FinTech database secret
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: database-credentials
  namespace: tenant-fintech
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
      key: database/config
      property: username
  - secretKey: password
    remoteRef:
      key: database/config
      property: password
  - secretKey: host
    remoteRef:
      key: database/config
      property: host
  - secretKey: port
    remoteRef:
      key: database/config
      property: port
EOF

# Healthcare API secret
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: api-credentials
  namespace: tenant-healthcare
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: api-credentials
    creationPolicy: Owner
  data:
  - secretKey: api_key
    remoteRef:
      key: api/credentials
      property: api_key
  - secretKey: api_secret
    remoteRef:
      key: api/credentials
      property: api_secret
EOF

# Verify secrets created
kubectl get externalsecret -A
kubectl get secret database-credentials -n tenant-fintech -o yaml
```

### Phase 5: Runtime Security with KubeArmor (60 minutes)

#### Step 13: Deploy KubeArmor

```bash
# Deploy KubeArmor using official install
kubectl apply -f https://raw.githubusercontent.com/kubearmor/KubeArmor/main/deployments/k8s/kubearmor.yaml

# Wait for deployment
kubectl wait --for=condition=ready pod -l kubearmor-app=kubearmor -n kube-system --timeout=300s

# Verify
kubectl get pods -n kube-system -l kubearmor-app
```

#### Step 14: Create KubeArmor Policies for FinTech

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: fintech-restrict-file-access
  namespace: tenant-fintech
spec:
  selector:
    matchLabels:
      tenant: fintech
  file:
    matchDirectories:
    # Allow only /app directory
    - dir: /app/
      recursive: true
    # Block everything else
    - dir: /
      recursive: true
      action: Block
    # Allow read to essential system files
    - dir: /etc/
      recursive: true
      readOnly: true
    - dir: /lib/
      recursive: true
      readOnly: true
    - dir: /usr/
      recursive: true
      readOnly: true
  action: Block
---
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: fintech-restrict-processes
  namespace: tenant-fintech
spec:
  selector:
    matchLabels:
      tenant: fintech
  process:
    matchPaths:
    # Block dangerous binaries
    - path: /bin/sh
      action: Block
    - path: /bin/bash
      action: Block
    - path: /usr/bin/wget
      action: Block
    - path: /usr/bin/curl
      action: Block
    - path: /usr/bin/nc
      action: Block
  action: Block
---
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: fintech-restrict-network
  namespace: tenant-fintech
spec:
  selector:
    matchLabels:
      tenant: fintech
  network:
    matchProtocols:
    # Block raw sockets (ping, traceroute)
    - protocol: raw
      action: Block
  action: Block
EOF
```

#### Step 15: Create KubeArmor Policies for Healthcare

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: healthcare-protect-phi
  namespace: tenant-healthcare
spec:
  selector:
    matchLabels:
      phi-data: "true"
  file:
    matchDirectories:
    # Audit PHI data access
    - dir: /data/phi/
      recursive: true
      action: Audit
    # Block writes to sensitive directories
    - dir: /data/phi/
      recursive: true
      fromSource:
      - path: /usr/bin/curl
      - path: /usr/bin/wget
      action: Block
  action: Audit
---
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: healthcare-audit-network
  namespace: tenant-healthcare
spec:
  selector:
    matchLabels:
      tenant: healthcare
  network:
    matchProtocols:
    # Audit all external connections
    - protocol: tcp
      fromSource:
      - path: /app/server
      action: Audit
  action: Audit
EOF
```

### Phase 6: Threat Detection with Falco (60 minutes)

#### Step 16: Deploy Falco

```bash
# Add Helm repo
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo update

# Create custom config
cat <<EOF > falco-values.yaml
driver:
  kind: modern_ebpf
falco:
  rules_file:
    - /etc/falco/falco_rules.yaml
    - /etc/falco/falco_rules.local.yaml
    - /etc/falco/rules.d
  json_output: true
  json_include_output_property: true
  priority: warning
  buffered_outputs: false

falcosidekick:
  enabled: true
  webui:
    enabled: true
  config:
    slack:
      webhookurl: ""  # Add your Slack webhook
    
customRules:
  custom-rules.yaml: |-
    - rule: Detect Crypto Mining
      desc: Detect cryptocurrency mining processes
      condition: >
        spawned_process and (
          proc.name in (xmrig, minerd, ccminer) or
          proc.cmdline contains "stratum+tcp"
        )
      output: "Crypto mining detected (user=%user.name command=%proc.cmdline container=%container.info)"
      priority: CRITICAL
      tags: [crypto, mining]
    
    - rule: Sensitive File Access in FinTech
      desc: Detect access to sensitive financial data
      condition: >
        open_read and
        k8s.ns.name = "tenant-fintech" and
        fd.name glob "/app/data/transactions/*"
      output: "Sensitive file access (user=%user.name file=%fd.name container=%container.info)"
      priority: WARNING
      tags: [pci-dss, fintech]
   
    - rule: PHI Data Exfiltration Attempt
      desc: Detect potential PHI data exfiltration in healthcare tenant
      condition: >
        k8s.ns.name = "tenant-healthcare" and
        ((proc.name in (curl, wget) and fd.name glob "/data/phi/*") or
        (outbound and fd.sip != "127.0.0.1" and fd.name glob "/data/phi/*"))
      output: "Potential PHI exfiltration (user=%user.name process=%proc.name file=%fd.name dest=%fd.rip container=%container.info)"
      priority: CRITICAL
      tags: [hipaa, healthcare, exfiltration]
    
    - rule: Suspicious Shell Execution
      desc: Detect unexpected shell spawned in container
      condition: >
        spawned_process and
        container and
        proc.name in (bash, sh, zsh) and
        not proc.pname in (docker, dockerd, containerd)
      output: "Suspicious shell execution (user=%user.name shell=%proc.name parent=%proc.pname container=%container.info)"
      priority: WARNING
      tags: [shell, suspicious]
EOF

# Install Falco
helm install falco falcosecurity/falco \
  --namespace platform-security \
  --values falco-values.yaml \
  --wait

# Verify
kubectl get pods -n platform-security -l app.kubernetes.io/name=falco
```

### Phase 7: Deploy Sample Applications (60 minutes)

#### Step 17: Deploy FinTech Application

```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-processor
  namespace: tenant-fintech
  labels:
    tenant: fintech
    compliance: pci-dss
spec:
  replicas: 3
  selector:
    matchLabels:
      app: payment-processor
      tenant: fintech
  template:
    metadata:
      labels:
        app: payment-processor
        version: v1
        owner: team-fintech
        data-classification: sensitive
        compliance: pci-dss
        tenant: fintech
    spec:
      serviceAccountName: vault-auth
      securityContext:
        runAsNonRoot: true
        runAsUser: 10000
        fsGroup: 10000
        seccompProfile:
          type: RuntimeDefault
      containers:
      - name: app
        image: nginx:alpine
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop: ["ALL"]
            add: ["NET_BIND_SERVICE"]
        ports:
        - containerPort: 8080
          name: http
        env:
        - name: DB_USERNAME
          valueFrom:
            secretKeyRef:
              name: database-credentials
              key: username
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: database-credentials
              key: password
        - name: DB_HOST
          valueFrom:
            secretKeyRef:
              name: database-credentials
              key: host
        volumeMounts:
        - name: tmp
          mountPath: /tmp
        - name: cache
          mountPath: /var/cache/nginx
        - name: run
          mountPath: /var/run
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
      volumes:
      - name: tmp
        emptyDir: {}
      - name: cache
        emptyDir: {}
      - name: run
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: payment-processor
  namespace: tenant-fintech
spec:
  selector:
    app: payment-processor
  ports:
  - port: 80
    targetPort: 8080
EOF

# Wait for deployment
kubectl wait --for=condition=ready pod -l app=payment-processor -n tenant-fintech --timeout=300s
```

#### Step 18: Deploy Healthcare Application

```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: patient-records
  namespace: tenant-healthcare
  labels:
    tenant: healthcare
    compliance: hipaa
spec:
  replicas: 2
  selector:
    matchLabels:
      app: patient-records
      tenant: healthcare
  template:
    metadata:
      labels:
        app: patient-records
        phi-data: "true"
        compliance: hipaa
        tenant: healthcare
    spec:
      serviceAccountName: vault-auth
      securityContext:
        runAsNonRoot: true
        runAsUser: 10000
        fsGroup: 10000
        seccompProfile:
          type: RuntimeDefault
      containers:
      - name: app
        image: httpd:alpine
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop: ["ALL"]
        ports:
        - containerPort: 8080
          name: http
        env:
        - name: API_KEY
          valueFrom:
            secretKeyRef:
              name: api-credentials
              key: api_key
        - name: API_SECRET
          valueFrom:
            secretKeyRef:
              name: api-credentials
              key: api_secret
        volumeMounts:
        - name: tmp
          mountPath: /tmp
        - name: phi-data
          mountPath: /data/phi
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
      volumes:
      - name: tmp
        emptyDir: {}
      - name: phi-data
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: patient-records
  namespace: tenant-healthcare
spec:
  selector:
    app: patient-records
  ports:
  - port: 80
    targetPort: 8080
EOF

# Wait for deployment
kubectl wait --for=condition=ready pod -l app=patient-records -n tenant-healthcare --timeout=300s
```

#### Step 19: Deploy Standard Application

```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: tenant-standard
  labels:
    tenant: standard
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web-app
      tenant: standard
  template:
    metadata:
      labels:
        app: web-app
        tenant: standard
    spec:
      serviceAccountName: vault-auth
      containers:
      - name: app
        image: nginx:alpine
        ports:
        - containerPort: 80
          name: http
        resources:
          requests:
            cpu: 50m
            memory: 64Mi
          limits:
            cpu: 100m
            memory: 128Mi
---
apiVersion: v1
kind: Service
metadata:
  name: web-app
  namespace: tenant-standard
spec:
  selector:
    app: web-app
  ports:
  - port: 80
    targetPort: 80
EOF

kubectl wait --for=condition=ready pod -l app=web-app -n tenant-standard --timeout=300s
```

### Phase 8: Testing and Validation (90 minutes)

#### Step 20: Test OPA Gatekeeper Policies

```bash
# Test 1: Try to deploy without required labels (should FAIL for FinTech)
cat <<EOF | kubectl apply -f - 
apiVersion: v1
kind: Pod
metadata:
  name: bad-pod
  namespace: tenant-fintech
spec:
  containers:
  - name: nginx
    image: nginx
EOF
# Expected: Error - missing required labels

# Test 2: Try to deploy privileged pod (should FAIL)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: privileged-pod
  namespace: tenant-fintech
  labels:
    app: test
    version: v1
    owner: test
    data-classification: test
    compliance: test
spec:
  containers:
  - name: nginx
    image: nginx
    securityContext:
      privileged: true
EOF
# Expected: Error - privileged containers not allowed

# Test 3: Deploy compliant pod (should SUCCEED)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: compliant-pod
  namespace: tenant-fintech
  labels:
    app: test
    version: v1
    owner: team-test
    data-classification: public
    compliance: pci-dss
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10000
    fsGroup: 10000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: nginx
    image: nginx:alpine
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      capabilities:
        drop: ["ALL"]
        add: ["NET_BIND_SERVICE"]
    volumeMounts:
    - name: tmp
      mountPath: /tmp
  volumes:
  - name: tmp
    emptyDir: {}
EOF
# Expected: Success

# View policy violations
kubectl get constraints
kubectl describe k8srequiredlabels fintech-required-labels
```

#### Step 21: Test Secrets Management

```bash
# Verify secrets sync from Vault
kubectl get externalsecret -n tenant-fintech
kubectl get secret database-credentials -n tenant-fintech

# Check secret contents
kubectl get secret database-credentials -n tenant-fintech -o jsonpath='{.data.username}' | base64 -d
kubectl get secret database-credentials -n tenant-fintech -o jsonpath='{.data.password}' | base64 -d

# Test rotation - update secret in Vault
kubectl exec -n platform-security vault-0 -- vault kv put tenant-fintech/database/config \
  username=fintech_app_new \
  password=new_secure_password \
  host=postgres.tenant-fintech.svc.cluster.local \
  port=5432

# Wait for sync (1 hour default, or patch for faster testing)
kubectl patch externalsecret database-credentials -n tenant-fintech \
  --type merge \
  -p '{"spec":{"refreshInterval":"30s"}}'

# Watch secret update
watch "kubectl get secret database-credentials -n tenant-fintech -o jsonpath='{.data.username}' | base64 -d"
```

#### Step 22: Test Runtime Security (KubeArmor)

```bash
# Get FinTech pod
FINTECH_POD=$(kubectl get pod -n tenant-fintech -l app=payment-processor -o jsonpath='{.items[0].metadata.name}')

# Test 1: Try to access blocked directory (should BLOCK)
kubectl exec -n tenant-fintech $FINTECH_POD -- ls /etc/shadow 2>&1 | grep -i "permission denied" && echo "Blocked ✓"

# Test 2: Try to execute blocked process (should BLOCK)
kubectl exec -n tenant-fintech $FINTECH_POD -- /bin/bash -c "echo test" 2>&1 | grep -i "permission denied" && echo "Blocked ✓"

# View KubeArmor logs
kubectl logs -n kube-system -l kubearmor-app=kubearmor --tail=50 | grep -i "alert"
```

#### Step 23: Test Threat Detection (Falco)

```bash
# Trigger alert: Spawn shell in container
kubectl exec -n tenant-standard $(kubectl get pod -n tenant-standard -l app=web-app -o jsonpath='{.items[0].metadata.name}') -- /bin/sh -c "echo This should trigger Falco"

# View Falco alerts
kubectl logs -n platform-security -l app.kubernetes.io/name=falco --tail=50 | grep -i "shell"

# Access Falcosidekick web UI
kubectl port-forward -n platform-security svc/falco-falcosidekick-ui 2802:2802

# Open browser to http://localhost:2802
```

#### Step 24: Generate Compliance Report

```bash
# Create compliance check script
cat <<EOF > compliance-check.sh
#!/bin/bash

echo "=== COMPLIANCE REPORT ==="
echo ""

echo "1. Pod Security Standards Enforcement:"
kubectl get ns -o custom-columns=NAME:.metadata.name,PSS:.metadata.labels.'pod-security\.kubernetes\.io/enforce'

echo ""
echo "2. OPA Gatekeeper Constraints:"
kubectl get constraints -o wide

echo ""
echo "3. Secrets Managed by External Secrets:"
kubectl get externalsecret -A

echo ""
echo "4. KubeArmor Policies:"
kubectl get kubearm orpolicy -A

echo ""
echo "5. Resource Quotas:"
kubectl get resourcequota -A

echo ""
echo "6. Vault Status:"
kubectl exec -n platform-security vault-0 -- vault status

echo ""
echo "7. Recent Security Events (Falco):"
kubectl logs -n platform-security -l app.kubernetes.io/name=falco --tail=20 | grep -i "priority"

EOF

chmod +x compliance-check.sh
./compliance-check.sh
```

## Project Deliverables

### Required Artifacts

1. **Architecture Diagram** - Multi-tenant security architecture
2. **Policy Documentation** - All OPA, KubeArmor, Falco policies
3. **Secrets Management Guide** - Vault configuration and workflows
4. **Compliance Mapping** - Controls mapped to PCI-DSS, HIPAA
5. **Security Test Results** - Evidence of all tests
6. **Incident Response Playbook** - Automated and manual response procedures
7. **Monitoring Dashboard** - Unified view of security events

### Validation Checklist

- [ ] All tenant namespaces created with PSS labels
- [ ] OPA Gatekeeper blocking non-compliant resources
- [ ] Vault HA cluster running and unsealed
- [ ] External Secrets syncing for all tenants
- [ ] KubeArmor policies active and blocking violations
- [ ] Falco detecting threats and sending alerts
- [ ] All applications deployed successfully
- [ ] Secrets rotation working
- [ ] Compliance report generated
- [ ] Zero privileged containers running

## Advanced Challenges

### Challenge 1: Automateד Policy Generation

Create a tool that:
- Scans running workloads
- Generates OPA policies based on actual behavior
- Proposes KubeArmor policies for least privilege

### Challenge 2: Integrated SIEM

Deploy full SIEM stack:
- Collect logs from Vault, Gatekeeper, KubeArmor, Falco
- Use Elasticsearch/OpenSearch for storage
- Create correlation rules
- Build security operations dashboard

### Challenge 3: Dynamic Secret Rotation

Implement:
- Database dynamic credentials with Vault
- Automatic rotation every 24 hours
- Application restart on rotation
- Zero-downtime secret updates

### Challenge 4: Multi-Cluster Federation

Extend to multiple clusters:
- Centralized Vault for all clusters
- Federated OPA policies
- Cross-cluster threat intelligence
- Global security dashboard

### Challenge 5: Compliance Automation

Build automated compliance validation:
- CIS Kubernetes Benchmark scanning
- SOC 2 control evidence collection
- Automated remediation for drift
- Continuous compliance monitoring

## Troubleshooting Guide

### Issue: OPA policy blocking legitimate workload

**Diagnosis**:
```bash
kubectl describe constraint <constraint-name>
kubectl logs -n gatekeeper-system -l control-plane=controller-manager
```

**Solution**: Review constraint YAML, adjust selector or Rego logic

### Issue: External Secret not syncing

**Diagnosis**:
```bash
kubectl describe externalsecret <name> -n <namespace>
kubectl logs -n platform-security -l app.kubernetes.io/name=external-secrets
```

**Solution**: Check SecretStore connectivity to Vault, verify RBAC

### Issue: KubeArmor blocking too much

**Diagnosis**:
```bash
kubectl logs -n kube-system -l kubearmor-app=kubearmor | grep DENY
kubectl get kubearmor policy <policy-name> -n <namespace> -o yaml
```

**Solution**: Start with `action: Audit`, refine based on logs, then enforce

### Issue: Vault sealed after restart

**Diagnosis**:
```bash
kubectl exec -n platform-security vault-0 -- vault status
```

**Solution**: Re-unseal with unseal keys:
```bash
kubectl exec -n platform-security vault-0 -- vault operator unseal <key>
```

## Cleanup

```bash
# Delete tenant namespaces
kubectl delete ns tenant-fintech tenant-healthcare tenant-standard

# Uninstall Helm releases
helm uninstall vault -n platform-security
helm uninstall external-secrets -n platform-security
helm uninstall falco -n platform-security

# Delete network policies
kubectl delete globalnetworkpolicy --all

# Delete Gatekeeper
kubectl delete -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.14.0/deploy/gatekeeper.yaml

# Delete KubeArmor
kubectl delete -f https://raw.githubusercontent.com/kubearmor/KubeArmor/main/deployments/k8s/kubearmor.yaml

# Delete platform namespace
kubectl delete ns platform-security
```

## Key Learnings

1. **Defense-in-depth works**: Multiple security layers catch what one misses
2. **Policy-as-code scales**: OPA enables consistent, auditable security
3. **Centralized secrets critical**: Vault provides single source of truth
4. **Runtime security essential**: Static policies insufficient, need behavioral monitoring
5. **Automation key to compliance**: Manual processes don't scale
6. **Observability matters**: Must see threats to respond
7. **Testing policies critical**: Avoid blocking legitimate workloads

## Integration with Other Modules

- **Module 02 (Networking)**: Add network policies for microsegmentation
- **Module 04 (Observability)**: Security-focused Grafana dashboards, alert routing
- **Module 05 (Service Mesh)**: Istio mTLS + Authorization Policies
- **Module 06 (GitOps)**: Store policies in Git, ArgoCD for deployment

## Next Steps

1. Integrate with CI/CD pipeline for policy-as-code
2. Add cost governance policies (OPA for cost limits)
3. Implement security chaos engineering
4. Build automated penetration testing
5. Create security training scenarios

## References

- [OPA Gatekeeper Library](https://github.com/open-policy-agent/gatekeeper-library)
- [Vault on Kubernetes Guide](https://developer.hashicorp.com/vault/tutorials/kubernetes)
- [External Secrets Operator Docs](https://external-secrets.io)
- [KubeArmor Documentation](https://docs.kubearmor.io)
- [Falco Rules](https://github.com/falcosecurity/rules)
- [PCI-DSS Requirements](https://www.pcisecuritystandards.org)
- [HIPAA Security Rule](https://www.hhs.gov/hipaa/for-professionals/security)
