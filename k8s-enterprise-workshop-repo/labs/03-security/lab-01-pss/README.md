# Lab 01: Pod Security Standards (PSS)

## Objective
Implement Pod Security Standards to enforce security policies at the namespace level and ensure pods meet security requirements.

## Duration
90 minutes

## Prerequisites
- Kubernetes 1.25+ cluster
- kubectl configured
- Understanding of pod security context

## Learning Outcomes
- Understand three PSS levels (Privileged, Baseline, Restricted)
- Enforce PSS at namespace level
- Create compliant pod specifications
- Troubleshoot PSS violations
- Migrate from Pod Security Policies

## Architecture

```
┌──────────────────────────────────────────────────────┐
│           Kubernetes API Server                       │
│                                                       │
│  ┌────────────────────────────────────────────────┐ │
│  │   Pod Security Admission Controller            │ │
│  │   (Built-in, enabled by default 1.25+)         │ │
│  └────────────────┬───────────────────────────────┘ │
│                   │                                  │
│         ┌─────────▼──────────┐                      │
│         │  Check namespace   │                      │
│         │  PSS labels        │                      │
│         └─────────┬──────────┘                      │
│                   │                                  │
│      ┌────────────┼────────────┐                    │
│      ▼            ▼             ▼                    │
│  Privileged   Baseline      Restricted              │
│  (Allow all)  (Basic sec)   (Hardened)             │
│                                                      │
└──────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Verify PSS is Enabled

> **What:** Verify PSS is Enabled.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


Check API server for Pod Security admission:

```bash
kubectl api-versions | grep admission
```

For KinD/kubeadm, PSS is enabled by default in 1.25+.

### Step 2: Create Test Namespaces with Different Levels

> **What:** Create Test Namespaces with Different Levels.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


```bash
# Privileged namespace (allows everything)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: pss-privileged
  labels:
    pod-security.kubernetes.io/enforce: privileged
    pod-security.kubernetes.io/audit: privileged
    pod-security.kubernetes.io/warn: privileged
EOF

# Baseline namespace (basic restrictions)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: pss-baseline
  labels:
    pod-security.kubernetes.io/enforce: baseline
    pod-security.kubernetes.io/audit: baseline
    pod-security.kubernetes.io/warn: baseline
EOF

# Restricted namespace (strict security)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: pss-restricted
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
EOF
```

**Verify namespaces:**
```bash
kubectl get ns --show-labels | grep pss
```

### Step 3: Test Privileged Pod (Should Work Everywhere)

> **What:** Test Privileged Pod (Should Work Everywhere).
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


```bash
cat <<EOF > privileged-pod.yaml
apiVersion: v1
kind: Pod
metadata:
  name: privileged-pod
spec:
  containers:
  - name: nginx
    image: nginx:alpine
    securityContext:
      privileged: true
      runAsUser: 0
    volumeMounts:
    - name: host
      mountPath: /host
  volumes:
  - name: host
    hostPath:
      path: /
      type: Directory
EOF

# Try in privileged namespace (SHOULD SUCCEED)
kubectl apply -f privileged-pod.yaml -n pss-privileged
kubectl get pod -n pss-privileged

# Try in baseline namespace (SHOULD FAIL)
kubectl apply -f privileged-pod.yaml -n pss-baseline || echo "BLOCKED ✓"

# Try in restricted namespace (SHOULD FAIL)
kubectl apply -f privileged-pod.yaml -n pss-restricted || echo "BLOCKED ✓"
```

### Step 4: Test Baseline-Compliant Pod

> **What:** Test Baseline-Compliant Pod.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


```bash
cat <<EOF > baseline-pod.yaml
apiVersion: v1
kind: Pod
metadata:
  name: baseline-pod
spec:
  containers:
  - name: nginx
    image: nginx:alpine
    securityContext:
      runAsUser: 0  # Running as root is allowed in baseline
    ports:
    - containerPort: 80
EOF

# Privileged namespace (SHOULD SUCCEED)
kubectl apply -f baseline-pod.yaml -n pss-privileged
kubectl get pod -n pss-privileged

# Baseline namespace (SHOULD SUCCEED)
kubectl apply -f baseline-pod.yaml -n pss-baseline
kubectl get pod -n pss-baseline

# Restricted namespace (SHOULD FAIL - runs as root)
kubectl apply -f baseline-pod.yaml -n pss-restricted || echo "BLOCKED ✓"
```

### Step 5: Create Restricted-Compliant Pod

> **What:** Create Restricted-Compliant Pod.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


```bash
cat <<EOF > restricted-pod.yaml
apiVersion: v1
kind: Pod
metadata:
  name: restricted-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    fsGroup: 1000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: nginx
    image: nginxinc/nginx-unprivileged:alpine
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
    ports:
    - containerPort: 8080
  volumes:
  - name: cache
    emptyDir: {}
  - name: run
    emptyDir: {}
EOF

# Should work in ALL namespaces
kubectl apply -f restricted-pod.yaml -n pss-privileged
kubectl apply -f restricted-pod.yaml -n pss-baseline
kubectl apply -f restricted-pod.yaml -n pss-restricted

kubectl get pods --all-namespaces -l '' | grep restricted-pod
```

### Step 6: Understand Specific Violations

> **What:** Understand Specific Violations.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


Test each restricted requirement:

**A. Run as root violation:**
```bash
cat <<EOF | kubectl apply -f - -n pss-restricted
apiVersion: v1
kind: Pod
metadata:
  name: root-user
spec:
  containers:
  - name: app
    image: nginx:alpine
    securityContext:
      runAsUser: 0  # Root
EOF
```

Error: `runAsNonRoot != true`

**B. Privilege escalation violation:**
```bash
cat <<EOF | kubectl apply -f - -n pss-restricted
apiVersion: v1
kind: Pod
metadata:
  name: priv-escalation
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
  containers:
  - name: app
    image: nginx:alpine
    securityContext:
      allowPrivilegeEscalation: true  # Not allowed
EOF
```

Error: `allowPrivilegeEscalation != false`

**C. Capabilities violation:**
```bash
cat <<EOF | kubectl apply -f - -n pss-restricted
apiVersion: v1
kind: Pod
metadata:
  name: with-caps
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
  containers:
  - name: app
    image: nginx:alpine
    securityContext:
      allowPrivilegeEscalation: false
      capabilities:
        add:
        - NET_ADMIN  # Not allowed
EOF
```

Error: `capabilities added beyond allowed set`

### Step 7: Create Deployment with PSS Compliance

> **What:** Create Deployment with PSS Compliance.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: secure-app
  namespace: pss-restricted
spec:
  replicas: 3
  selector:
    matchLabels:
      app: secure-app
  template:
    metadata:
      labels:
        app: secure-app
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        fsGroup: 1000
        seccompProfile:
          type: RuntimeDefault
      containers:
      - name: app
        image: nginxinc/nginx-unprivileged:alpine
        securityContext:
          allowPrivilegeEscalation: false
          capabilities:
            drop:
            - ALL
          readOnlyRootFilesystem: true
        ports:
        - containerPort: 8080
        volumeMounts:
        - name: cache
          mountPath: /var/cache/nginx
        - name: run
          mountPath: /var/run
        livenessProbe:
          httpGet:
            path: /
            port: 8080
          initialDelaySeconds: 10
        readinessProbe:
          httpGet:
            path: /
            port: 8080
          initialDelaySeconds: 5
      volumes:
      - name: cache
        emptyDir: {}
      - name: run
        emptyDir: {}
EOF

kubectl get deployments -n pss-restricted
kubectl get pods -n pss-restricted
```

### Step 8: Use Warning Mode for Migration

> **What:** Use Warning Mode for Migration.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


Create namespace with warn/audit but not enforce:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: pss-migration
  labels:
    pod-security.kubernetes.io/enforce: privileged
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
EOF
```

Deploy non-compliant pod (allowed but warned):

```bash
kubectl apply -f baseline-pod.yaml -n pss-migration
```

You'll see warnings but pod is created. Check audit logs for violations.

### Step 9: Progressive Migration Strategy

> **What:** Progressive Migration Strategy.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


Create namespace with version-specific enforcement:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: pss-versioned
  labels:
    # Enforce baseline now
    pod-security.kubernetes.io/enforce: baseline
    pod-security.kubernetes.io/enforce-version: v1.27
    
    # Warn about restricted (future enforcement)
    pod-security.kubernetes.io/warn: restricted
    pod-security.kubernetes.io/warn-version: v1.28
    
    # Audit restricted violations
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/audit-version: v1.28
EOF
```

### Step 10: Default Cluster-Wide PSS

> **What:** Default Cluster-Wide PSS.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


Apply PSS to all new namespaces via admission configuration:

```yaml
# /etc/kubernetes/admission-config.yaml (on control plane)
apiVersion: apiserver.config.k8s.io/v1
kind: AdmissionConfiguration
plugins:
- name: PodSecurity
  configuration:
    apiVersion: pod-security.admission.config.k8s.io/v1
    kind: PodSecurityConfiguration
    defaults:
      enforce: "baseline"
      enforce-version: "latest"
      audit: "restricted"
      audit-version: "latest"
      warn: "restricted"
      warn-version: "latest"
    exemptions:
      usernames: []
      runtimeClasses: []
      namespaces:
      - kube-system
      - kube-public
      - kube-node-lease
```

For KinD, add to cluster config before creation.

### Step 11: Verify Pod Security Context

> **What:** Verify Pod Security Context.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


```bash
# Check deployed pod's actual security context
kubectl get pod restricted-pod -n pss-restricted -o yaml | grep -A 20 securityContext

# Verify no privileged containers
kubectl get pods --all-namespaces -o jsonpath='{range .items[*]}{.metadata.namespace}{"\t"}{.metadata.name}{"\t"}{.spec.containers[*].securityContext.privileged}{"\n"}{end}' | grep -v "^kube-system"
```

### Step 12: SecurityContext Templates

> **What:** SecurityContext Templates.
> **Why:** This introduces namespace-level admission controls before you test compliant and non-compliant pods.


Create templates for common scenarios:

```bash
# Create configMap with security templates
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: security-templates
  namespace: default
data:
  restricted-template.yaml: |
    # Use this template for restricted compliance
    securityContext:
      runAsNonRoot: true
      runAsUser: 1000
      fsGroup: 1000
      seccompProfile:
        type: RuntimeDefault
    containerSecurityContext:
      allowPrivilegeEscalation: false
      capabilities:
        drop:
        - ALL
      readOnlyRootFilesystem: true
  
  baseline-template.yaml: |
    # Use this template for baseline compliance
    securityContext:
      seccompProfile:
        type: RuntimeDefault
    containerSecurityContext:
      allowPrivilegeEscalation: false
EOF
```

## Verification Checklist

- [ ] Three PSS namespaces created (privileged, baseline, restricted)
- [ ] Privileged pods blocked in baseline/restricted namespaces
- [ ] Baseline pods allowed in baseline, blocked in restricted
- [ ] Restricted pods allowed in all namespaces
- [ ] Specific violations understood (root, caps, escalation)
- [ ] Deployment successfully runs in restricted namespace
- [ ] Warning mode works for migration
- [ ] SecurityContext properly configured in pods

## Troubleshooting

**Pod creation fails with PSS violation:**
- Read error message carefully for specific violation
- Check pod's securityContext and container security Context
- Verify all requirements: runAsNonRoot, drop ALL caps, no privilege escalation

**Pod runs but warnings appear:**
- Namespace has warn level higher than enforce
- Fix violations before enforcing stricter level
- Use audit logs to track all violations

**Cannot use privileged containers:**
- Business need for privilege is usually a code smell
- Consider: initContainers with specific caps, host path alternatives
- Create separate privileged namespace if absolutely required

## Cleanup

```bash
kubectl delete ns pss-privileged pss-baseline pss-restricted pss-migration pss-versioned
rm privileged-pod.yaml baseline-pod.yaml restricted-pod.yaml
```

## Key Takeaways

1. **PSS levels**: Privileged (allow all) → Baseline (basic) → Restricted (hardened)
2. **Enforce mode** blocks non-compliant pods
3. **Warn mode** shows warnings but allows pods
4. **Audit mode** logs violations for analysis
5. **Namespace labels** control PSS enforcement
6. **Restricted requires**: non-root, drop ALL caps, no escalation, seccomp, ro filesystem
7. **Migration strategy**: Use warn/audit before enforcing
8. **Version-specific** policies enable gradual tightening

## Next Steps

- **[Lab 02: OPA Gatekeeper](../lab-02-opa-gatekeeper/)** - Custom policy enforcement
- Explore third-party admission controllers
- Integrate with CI/CD for pre-deployment validation

## Additional Resources

- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [Pod Security Admission](https://kubernetes.io/docs/concepts/security/pod-security-admission/)
- [PSSControls](https://kubernetes.io/docs/concepts/security/pod-security-standards/#restricted)
