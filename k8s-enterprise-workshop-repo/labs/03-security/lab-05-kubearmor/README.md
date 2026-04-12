# Lab 05: KubeArmor - Runtime Security

## Objective
Deploy KubeArmor to enforce runtime security policies using eBPF and LSM (Linux Security Modules), protecting containers from malicious behavior at the kernel level.

## Duration
90 minutes

## Prerequisites
- Kubernetes cluster (1.20+)
- kubectl installed
- Helm installed
- Linux kernel 4.15+ (for eBPF support)
- Understanding of Linux security modules

## Learning Outcomes
- Deploy KubeArmor on Kubernetes
- Create security policies to restrict file access
- Block network connections
- Prevent process execution
- Monitor security events in real-time
- Implement least-privilege runtime security

## Architecture

```
┌──────────────────────────────────────────────────────────┐
│                   Application Pods                        │
│                                                           │
│  ┌─────────────┐         ┌─────────────┐                │
│  │   Pod A     │         │   Pod B     │                │
│  │             │         │             │                │
│  └──────┬──────┘         └──────┬──────┘                │
└─────────┼───────────────────────┼────────────────────────┘
          │                       │
          │ Syscalls             │ Syscalls
          │                       │
┌─────────▼───────────────────────▼────────────────────────┐
│              Linux Kernel (eBPF/LSM)                      │
│                                                           │
│  ┌──────────────────────────────────────────────────┐   │
│  │        KubeArmor eBPF Programs                    │   │
│  │  - File Access Control                            │   │
│  │  - Network Control                                │   │
│  │  - Process Execution Control                      │   │
│  └────────────────┬─────────────────────────────────┘   │
└───────────────────┼───────────────────────────────────────┘
                    │
                    ▼
┌──────────────────────────────────────────────────────────┐
│           KubeArmor DaemonSet                             │
│                                                           │
│  ┌────────────────┐        ┌──────────────────┐         │
│  │  Policy        │        │  Security Event  │         │
│  │  Enforcement   │        │  Logs & Alerts   │         │
│  └────────────────┘        └──────────────────┘         │
└──────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Check Kernel Compatibility

> **What:** Check Kernel Compatibility.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


```bash
# Check kernel version (need 4.15+)
uname -r

# Check if eBPF is supported
kubectl run test-ebpf --image=busybox --rm -it --restart=Never -- sh -c "
  if [ -d /sys/kernel/debug/tracing ]; then
    echo 'eBPF supported ✓'
  else
    echo 'eBPF may not be fully supported'
  fi
"
```

### Step 2: Install KubeArmor

> **What:** Install KubeArmor.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


```bash
# Add KubeArmor Helm repository
helm repo add kubearmor https://kubearmor.github.io/charts
helm repo update

# Install KubeArmor
helm install kubearmor kubearmor/kubearmor \
  --namespace kubearmor \
  --create-namespace \
  --set kubearmor.enableStdOutLogs=true

# Wait for deployment
kubectl wait --for=condition=ready pod \
  -l kubearmor-app=kubearmor \
  -n kubearmor \
  --timeout=120s
```

**Verify installation:**
```bash
kubectl get pods -n kubearmor
kubectl get ds -n kubearmor
kubectl get crd | grep kubearmor
```

Expected CRDs:
- kubearmorpolicies.security.kubearmor.com
- kubearmorhostpolicies.security.kubearmor.com

### Step 3: Install karmor CLI

> **What:** Install karmor CLI.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


```bash
# Download karmor CLI
curl -sfL https://raw.githubusercontent.com/kubearmor/kubearmor-client/main/install.sh | sudo sh -s -- -b /usr/local/bin

# Verify installation
karmor version

# Check KubeArmor status
karmor probe
```

### Step 4: Deploy Test Application

> **What:** Deploy Test Application.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


```bash
# Create namespace
kubectl create namespace demo-app

# Deploy vulnerable application (for testing)
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-app
  namespace: demo-app
  labels:
    app: nginx
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
        kubearmor-policy: enabled
    spec:
      containers:
      - name: nginx
        image: nginx:alpine
        ports:
        - containerPort: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ubuntu-app
  namespace: demo-app
  labels:
    app: ubuntu
spec:
  replicas: 1
  selector:
    matchLabels:
      app: ubuntu
  template:
    metadata:
      labels:
        app: ubuntu
        kubearmor-policy: enabled
    spec:
      containers:
      - name: ubuntu
        image: ubuntu:20.04
        command: ["/bin/sleep", "3600"]
EOF

kubectl wait --for=condition=ready pod -l app=nginx -n demo-app --timeout=120s
kubectl wait --for=condition=ready pod -l app=ubuntu -n demo-app --timeout=120s
```

### Step 5: Test Baseline - No Policies

> **What:** Test Baseline - No Policies.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Test what's allowed before applying policies:

```bash
NGINX_POD=$(kubectl get pod -n demo-app -l app=nginx -o jsonpath='{.items[0].metadata.name}')
UBUNTU_POD=$(kubectl get pod -n demo-app -l app=ubuntu -o jsonpath='{.items[0].metadata.name}')

# File access (currently allowed)
kubectl exec -n demo-app $NGINX_POD -- cat /etc/passwd
kubectl exec -n demo-app $NGINX_POD -- cat /etc/shadow

# Process execution (currently allowed)
kubectl exec -n demo-app $UBUNTU_POD -- whoami
kubectl exec -n demo-app $UBUNTU_POD -- apt update

# Network (currently allowed)
kubectl exec -n demo-app $UBUNTU_POD -- apt install -y curl
kubectl exec -n demo-app $UBUNTU_POD -- curl https://api.github.com
```

All commands should succeed (no policies yet).

### Step 6: Block Sensitive File Access

> **What:** Block Sensitive File Access.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Create policy to block access to sensitive files:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: block-sensitive-files
  namespace: demo-app
spec:
  selector:
    matchLabels:
      kubearmor-policy: enabled
  file:
    matchPaths:
    - path: /etc/passwd
      action: Block
    - path: /etc/shadow
      action: Block
    - path: /etc/hostname
      action: Block
    matchDirectories:
    - dir: /etc/ssl/
      recursive: true
      action: Block
    - dir: /root/
      recursive: true
      action: Block
  action: Allow  # Default action
EOF
```

**Test the policy:**
```bash
# This should now be BLOCKED
kubectl exec -n demo-app $NGINX_POD -- cat /etc/passwd
# Expected: Permission denied

kubectl exec -n demo-app $NGINX_POD -- cat /etc/shadow
# Expected: Permission denied

# Allowed files still work
kubectl exec -n demo-app $NGINX_POD -- cat /etc/nginx/nginx.conf
# Expected: Success
```

### Step 7: Monitor Security Events

> **What:** Monitor Security Events.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Watch KubeArmor logs to see blocked actions:

```bash
# Watch logs in real-time
karmor log --namespace=demo-app --logFilter=policy

# Or use kubectl
kubectl logs -n kubearmor -l kubearmor-app=kubearmor -f | grep demo-app
```

Try accessing blocked files and watch events appear!

### Step 8: Block Dangerous Process Execution

> **What:** Block Dangerous Process Execution.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Prevent execution of package managers and shells:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: block-pkg-managers
  namespace: demo-app
spec:
  selector:
    matchLabels:
      app: ubuntu
  process:
    matchPaths:
    - path: /usr/bin/apt
      action: Block
    - path: /usr/bin/apt-get
      action: Block
    - path: /bin/sh
      action: Block
    - path: /bin/bash
      action: Block
  action: Allow
EOF
```

**Test:**
```bash
# Try to run package manager
kubectl exec -n demo-app $UBUNTU_POD -- apt update
# Expected: Blocked

# Try to spawn shell
kubectl exec -n demo-app $UBUNTU_POD -- /bin/bash -c "echo hello"
# Expected: Blocked

# Allowed commands still work
kubectl exec -n demo-app $UBUNTU_POD -- whoami
kubectl exec -n demo-app $UBUNTU_POD -- pwd
```

### Step 9: Network Policy - Block Outbound Connections

> **What:** Network Policy - Block Outbound Connections.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Restrict network access:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: block-outbound-network
  namespace: demo-app
spec:
  selector:
    matchLabels:
      app: ubuntu
  network:
    matchProtocols:
    - protocol: tcp
      fromSource:
      - path: /usr/bin/curl
      action: Block
    - protocol: tcp
      fromSource:
      - path: /usr/bin/wget
      action: Block
  action: Allow
EOF
```

**Test:**
```bash
# Install curl if needed (if not blocked by process policy)
# This depends on timing with previous policies

# Try to make outbound connection
kubectl exec -n demo-app $UBUNTU_POD -- curl https://google.com
# Expected: Blocked or connection refused
```

### Step 10: Audit Mode - Log Without Blocking

> **What:** Audit Mode - Log Without Blocking.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Monitor without enforcing (useful for testing):

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: audit-file-access
  namespace: demo-app
spec:
  selector:
    matchLabels:
      app: nginx
  file:
    matchPaths:
    - path: /etc/nginx/nginx.conf
      action: Audit  # Just log, don't block
    matchDirectories:
    - dir: /var/log/nginx/
      recursive: true
      action: Audit
  action: Allow
EOF
```

Access files and check logs (access is allowed but logged):

```bash
kubectl exec -n demo-app $NGINX_POD -- cat /etc/nginx/nginx.conf

# View audit logs
karmor log --namespace=demo-app --logFilter=all | grep Audit
```

### Step 11: Allow-List Policy (Default Deny)

> **What:** Allow-List Policy (Default Deny).
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Create strict allow-list - only allow specific actions:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorPolicy
metadata:
  name: strict-allowlist
  namespace: demo-app
spec:
  selector:
    matchLabels:
      app: nginx
      environment: production  # Add this label to nginx deployment
  file:
    matchPaths:
    - path: /etc/nginx/nginx.conf
      readOnly: true
      action: Allow
    - path: /usr/sbin/nginx
      action: Allow
    matchDirectories:
    - dir: /var/cache/nginx/
      recursive: true
      action: Allow
    - dir: /var/run/
      recursive: true
      action: Allow
  process:
    matchPaths:
    - path: /usr/sbin/nginx
      action: Allow
    - path: /bin/sh
      action: Allow  # Needed for nginx startup
  action: Block  # Default deny all!
EOF
```

Label the nginx deployment:
```bash
kubectl patch deployment nginx-app -n demo-app --type=json -p='[{"op": "add", "path": "/spec/template/metadata/labels/environment", "value": "production"}]'
kubectl rollout status deployment nginx-app -n demo-app
```

### Step 12: Host-Level Policies

> **What:** Host-Level Policies.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


Protect the host system (node):

```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.kubearmor.com/v1
kind: KubeArmorHostPolicy
metadata:
  name: protect-host-files
spec:
  nodeSelector:
    matchLabels:
      kubernetes.io/os: linux
  file:
    matchPaths:
    - path: /etc/kubernetes/
      readOnly: true
      action: Block
    - path: /var/lib/kubelet/
      readOnly: true
      action: Block
    matchDirectories:
    - dir: /etc/cni/
      recursive: true
      readOnly: true
      action: Audit
  action: Allow
EOF
```

### Step 13: Export and Discover Policies

> **What:** Export and Discover Policies.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


KubeArmor can auto-discover required policies:

```bash
# Discover policies for a namespace
karmor discover -n demo-app

# Recommend policies based on observed behavior
karmor recommend -n demo-app --labels app=nginx
```

### Step 14: View Policy Summary

> **What:** View Policy Summary.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


```bash
# List all policies
karmor get policies -n demo-app

# Get specific policy details
kubectl get kubearmorpolicy block-sensitive-files -n demo-app -o yaml

# View policy summary
karmor summary policy -n demo-app
```

### Step 15: Export Logs for Analysis

> **What:** Export Logs for Analysis.
> **Why:** This establishes runtime enforcement before you test file, process, and network restrictions.


```bash
# Export logs to file
karmor log --namespace=demo-app --logFilter=policy --output=json > kubearmor-events.json

# Export logs to specific formats
karmor log --logType=ContainerLog --output=json | jq '.'

# Filter by specific pod
karmor log --pod=$NGINX_POD --namespace=demo-app
```

## Verification Checklist

- [ ] KubeArmor DaemonSet running on all nodes
- [ ] KubePolicies CRDs created
- [ ] Sensitive file access blocked
- [ ] Process execution restrictions enforced
- [ ] Network policies blocking outbound traffic
- [ ] Audit mode logging without blocking
- [ ] Security events visible in logs
- [ ] Host policies protecting node filesystem
- [ ] karmor CLI working

## Troubleshooting

**KubeArmor pods CrashLoopBackOff:**
- Check kernel version: `uname -r` (need 4.15+)
- Verify eBPF support
- Check logs: `kubectl logs -n kubearmor -l kubearmor-app=kubearmor`
- Ensure LSM (AppArmor/SELinux) available

**Policies not enforcing:**
- Verify labels match: `kubectl get pod --show-labels -n demo-app`
- Check policy status: `kubectl describe kubearmorpolicy <name> -n <namespace>`
- Review KubeArmor logs for errors
- Ensure pods were created AFTER KubeArmor was deployed

**No logs appearing:**
- Check log level configuration
- Verify karmor CLI connection: `karmor probe`
- Ensure actions are actually being attempted
- Check relay service: `kubectl get svc -n kubearmor`

**Permission denied but not by policy:**
- Could be filesystem permissions
- Check pod's securityContext
- Verify Policy Security Standards (PSS) not interfering

## Cleanup

```bash
# Delete policies
kubectl delete kubearmorpolicy --all -n demo-app
kubectl delete kubearmorhostpolicy --all

# Delete applications
kubectl delete namespace demo-app

# Uninstall KubeArmor (optional)
helm uninstall kubearmor -n kubearmor
kubectl delete namespace kubearmor
```

## Key Takeaways

1. **KubeArmor provides runtime security** using eBPF and LSM
2. **Kernel-level enforcement** more robust than userspace
3. **Three policy types**: File, Process, Network
4. **Allow and Block actions** with Audit mode for monitoring
5. **Default-deny** possible with allow-list policies
6. **Host policies** protect node infrastructure
7. **No code changes** needed in applications
8. **Real-time monitoring** of security events
9. **MatchPaths and matchDirectories** provide granular control
10. **Discovery tools** help create policies from observed behavior

## Next Steps

- **[Lab 06: Falco](../lab-06-falco/)** - Runtime threat detection
- Integrate with SIEM for centralized logging
- Create policy library for common workloads
- Automate policy deployment via GitOps

## Additional Resources

- [KubeArmor Documentation](https://kubearmor.io/)
- [KubeArmor GitHub](https://github.com/kubearmor/KubeArmor)
- [Policy Examples](https://github.com/kubearmor/KubeArmor/tree/main/examples/multiubuntu)
- [KubeArmor vs Falco](https://kubearmor.io/blog/kubearmor-vs-falco/)
