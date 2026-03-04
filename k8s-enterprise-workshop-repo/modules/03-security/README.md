# Module 03: Security

## Overview

This module covers comprehensive Kubernetes security, from admission control to runtime security, secrets management, and compliance.

## Learning Objectives

- Implement Pod Security Standards and admission webhooks
- Deploy and configure OPA Gatekeeper for policy enforcement
- Integrate HashiCorp Vault for secrets management
- Implement runtime security with KubeArmor
- Configure audit logging and compliance monitoring
- Understand zero-trust security principles

## Topics Covered

### 1. Kubernetes Security Fundamentals

#### Defense in Depth
```
┌─────────────────────────────────────────────┐
│           Supply Chain Security            │ 
│  (Image scanning, SBOM, signing)           │
├─────────────────────────────────────────────┤
│         Admission Control Layer             │
│  (PSS, OPA, Validating Webhooks)           │
├─────────────────────────────────────────────┤
│         Authentication & Authorization      │
│  (RBAC, OIDC, Service Accounts)            │
├─────────────────────────────────────────────┤
│         Network Security                    │
│  (NetworkPolicies, Service Mesh mTLS)      │
├─────────────────────────────────────────────┤
│         Runtime Security                    │
│  (KubeArmor, Falco, AppArmor, Seccomp)    │
├─────────────────────────────────────────────┤
│         Secrets Management                  │
│  (Vault, External Secrets, Encryption)     │
├─────────────────────────────────────────────┤
│         Audit & Compliance                  │
│  (Audit logs, compliance scanning)         │
└─────────────────────────────────────────────┘
```

### 2. Pod Security Standards (PSS)

#### Three Policy Levels

**Privileged**: Unrestricted (default)
**Baseline**: Minimally restrictive, prevents known privilege escalations
**Restricted**: Heavily restricted, follows security best practices

```yaml
# Enable PSS at namespace level
apiVersion: v1
kind: Namespace
metadata:
  name: secure-app
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
```

#### Restricted Policy Requirements
- Run as non-root
- Drop all capabilities
- No privilege escalation
- Read-only root filesystem
- Seccomp profile applied
- No host namespaces

Example compliant pod:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: secure-pod
spec:
  securityContext:
    runAsNonRootrunAsUser: 1000
    fsGroup: 1000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: app
    image: nginx:alpine
    securityContext:
      allowPrivilegeEscalation: false
      capabilities:
        drop:
        - ALL
      readOnlyRootFilesystem: true
    volumeMounts:
    - name: cache
      mountPath: /var/cache/nginx
    - name: run
      mountPath: /var/run
  volumes:
  - name: cache
    emptyDir: {}
  - name: run
    emptyDir: {}
```

### 3. OPA Gatekeeper

#### Policy as Code Architecture

```yaml
# ConstraintTemplate: Define policy logic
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
          msg := sprintf("You must provide labels: %v", [missing])
        }
---
# Constraint: Apply the policy
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: require-app-labels
spec:
  match:
    kinds:
      - apiGroups: ["apps"]
        kinds: ["Deployment", "StatefulSet"]
  parameters:
    labels:
      - app
      - environment
      - owner
```

#### Common Enterprise Policies

1. **Image Registry Restriction**
```yaml
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8sallowedrepos
spec:
  crd:
    spec:
      names:
        kind: K8sAllowedRepos
      validation:
        openAPIV3Schema:
          type: object
          properties:
            repos:
              type: array
              items:
                type: string
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8sallowedrepos

        violation[{"msg": msg}] {
          container := input.review.object.spec.containers[_]
          satisfied := [good | repo = input.parameters.repos[_]
                              good = startswith(container.image, repo)]
          not any(satisfied)
          msg := sprintf("container <%v> has invalid image repo <%v>", 
                        [container.name, container.image])
        }
```

2. **Block Latest Tag**
3. **Require Resource Limits**
4. **Require Liveness/Readiness Probes**
5. **Limit Host Paths**

### 4. Validating Admission Policies (VAP)

New in Kubernetes 1.26+, CEL-based policies:

```yaml
apiVersion: admissionregistration.k8s.io/v1alpha1
kind: ValidatingAdmissionPolicy
metadata:
  name: "require-labels.example.com"
spec:
  failurePolicy: Fail
  matchConstraints:
    resourceRules:
    - apiGroups:   ["apps"]
      apiVersions: ["v1"]
      operations:  ["CREATE", "UPDATE"]
      resources:   ["deployments"]
  validations:
  - expression: "has(object.metadata.labels.app)"
    message: "Deployment must have 'app' label"
  - expression: "has(object.metadata.labels.environment)"
    message: "Deployment must have 'environment' label"
---
apiVersion: admissionregistration.k8s.io/v1alpha1
kind: ValidatingAdmissionPolicyBinding
metadata:
  name: "require-labels-binding"
spec:
  policyName: "require-labels.example.com"
  validationActions: [Deny]
  matchResources:
    namespaceSelector:
      matchLabels:
        environment: production
```

### 5. Secrets Management with HashiCorp Vault

#### Architecture

```
┌──────────────────────────────────────────────┐
│         Kubernetes Cluster                   │
│                                              │
│  ┌─────────────────────────────────────┐    │
│  │  External Secrets Operator          │    │
│  │  - Syncs secrets from Vault         │◄───┼───┐
│  │  - Creates K8s Secrets              │    │   │
│  └──────────┬──────────────────────────┘    │   │
│             │                                │   │
│             ▼                                │   │
│  ┌─────────────────────────────────────┐    │   │
│  │  Kubernetes Secret (synced)         │    │   │
│  └──────────┬──────────────────────────┘    │   │
│             │                                │   │
│             ▼                                │   │
│  ┌─────────────────────────────────────┐    │   │
│  │  Application Pod                    │    │   │
│  │  - Mounts secret as volume          │    │   │
│  └─────────────────────────────────────┘    │   │
└──────────────────────────────────────────────┘   │
                                                   │
┌──────────────────────────────────────────────┐   │
│         HashiCorp Vault                      │   │
│  ┌──────────────────────────────────────┐   │   │
│  │  KV Secrets Engine                   │   │◄──┘
│  │  - Database credentials              │   │
│  │  - API keys                          │   │
│  │  - TLS certificates                  │   │
│  └──────────────────────────────────────┘   │
└──────────────────────────────────────────────┘
```

#### External Secrets Operator

```yaml
# SecretStore - connects to Vault
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-backend
  namespace: app
spec:
  provider:
    vault:
      server: "https://vault.example.com"
      path: "secret"
      version: "v2"
      auth:
        kubernetes:
          mountPath: "kubernetes"
          role: "app-role"
          serviceAccountRef:
            name: "external-secrets-sa"
---
# ExternalSecret - syncs specific secrets
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: database-credentials
  namespace: app
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: db-creds
    creationPolicy: Owner
  data:
  - secretKey: username
    remoteRef:
      key: database/production
      property: username
  - secretKey: password
    remoteRef:
      key: database/production
      property: password
```

### 6. Runtime Security with KubeArmor

#### LSM-based Runtime Protection

KubeArmor leverages Linux Security Modules (AppArmor/SELinux) and BPF:

```yaml
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: block-suspicious-binaries
  namespace: production
spec:
  selector:
    matchLabels:
      app: web-app
  process:
    matchPaths:
    - path: /bin/bash
      action: Block
    - path: /usr/bin/wget
      action: Block
    - path: /usr/bin/curl
      action: Block
  file:
    matchPaths:
    - path: /etc/passwd
      action: Audit
    - path: /etc/shadow
      action: Block
  capabilities:
    matchCapabilities:
    - capability: NET_RAW
      action: Block
```

### 7. Audit Logging

#### Audit Policy

```yaml
apiVersion: audit.k8s.io/v1
kind: Policy
rules:
# Log token requests
- level: Metadata
  resources:
  - group: authentication.k8s.io
    resources: ["tokenreviews"]

# Log secret access (but not the data)
- level: Metadata
  resources:
  - group: ""
    resources: ["secrets"]

# Log pod exec/attach
- level: RequestResponse
  verbs: ["create"]
  resources:
  - group: ""
    resources: ["pods/exec", "pods/attach", "pods/portforward"]

# Log RBAC changes
- level: RequestResponse
  verbs: ["create", "update", "patch", "delete"]
  resources:
  - group: "rbac.authorization.k8s.io"

# Don't log read-only requests
- level: None
  verbs: ["get", "list", "watch"]
```

## Labs

1. **[Lab 01: Pod Security Standards](../../labs/03-security/lab-01-pss)** - Configure and enforce PSS
2. **[Lab 02: OPA Gatekeeper](../../labs/03-security/lab-02-gatekeeper)** - Deploy policies with Gatekeeper
3. **[Lab 03: Vault Integration](../../labs/03-security/lab-03-vault)** - Integrate Vault for secrets
4. **[Lab 04: Runtime Security](../../labs/03-security/lab-04-runtime)** - Deploy KubeArmor
5. **[Lab 05: Audit Logging](../../labs/03-security/lab-05-audit)** - Configure comprehensive auditing

## Projects

1. **[Secure Multi-Tenant Platform](../../projects/03-security/project-01-secure-platform)** - Full security implementation
2. **[Secrets Management Pipeline](../../projects/03-security/project-02-secrets)** - Complete Vault integration
3. **[Threat Detection System](../../projects/03-security/project-03-threat-detection)** - Runtime security with monitoring

## Security Best Practices

### Image Security
- Use minimal base images (distroless, alpine)
- Scan images for vulnerabilities (Trivy, Grype)
- Sign images and verify signatures (Cosign, Notary)
- Use image digest instead of tags
- Implement image admission policies

### Network Security
- Default deny network policies
- Segment by namespace and labels
- Use service mesh for mTLS
- Monitor network flows

### Runtime Security
- Drop all capabilities by default
- Use security profiles (Seccomp, AppArmor)
- Read-only root filesystems
- Non-root users
- Monitor for anomalous behavior

### Secrets Security
- Never commit secrets to Git
- Use external secrets management
- Rotate secrets regularly
- Encrypt secrets at rest
- Audit secret access

## Tools and Resources

### Open Source Tools
- **OPA Gatekeeper**: Policy enforcement
- **KubeArmor**: Runtime protection
- **Falco**: Runtime threat detection
- **Trivy**: Vulnerability scanning
- **Kyverno**: Alternative policy engine
- **cert-manager**: Certificate management

### Commercial Solutions
- **Aqua Security**: Container security platform
- **Sysdig**: Security and monitoring
- **Snyk**: Vulnerability detection
- **Lacework**: Cloud security

## Compliance Frameworks

- **CIS Kubernetes Benchmark**: Industry standard
- **NIST Cybersecurity Framework**: Government standard
- **PCI DSS**: Payment card industry
- **HIPAA**: Healthcare
- **SOC 2**: Service organization controls

## Assessment

Test your understanding:
1. Explain the difference between admission control and runtime security
2. When would you use OPA Gatekeeper vs. Validating Admission Policies?
3. How does External Secrets Operator improve security?
4. What are the three Pod Security Standard levels?
5. How do you secure secrets in etcd?

## Next Steps

After mastering security, proceed to:
- **[Module 04: Observability](../04-observability/README.md)** - Monitor and secure your platform

---

**Security is not a feature, it's a requirement.**
