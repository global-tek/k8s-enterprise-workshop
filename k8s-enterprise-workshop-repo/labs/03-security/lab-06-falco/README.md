# Lab 06: Falco - Runtime Threat Detection

## Objective
Deploy Falco to detect runtime security threats in Kubernetes clusters using runtime behavior monitoring, custom rules, and alerting integrations.

## Duration
90 minutes

## Prerequisites
- Kubernetes cluster (1.19+)
- kubectl installed
- Helm installed
- Linux kernel headers (for eBPF driver)
- Understanding of syscalls and runtime behavior

## Learning Outcomes
- Deploy Falco with eBPF or kernel module
- Understand Falco rule syntax
- Detect suspicious runtime activities
- Create custom detection rules
- Integrate Falco with alerting systems
- Analyze security events and respond to threats

## Architecture

```
┌──────────────────────────────────────────────────────────┐
│                  Kubernetes Cluster                       │
│                                                           │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐     │
│  │   Pod A     │  │   Pod B     │  │   Pod C     │     │
│  │             │  │             │  │             │     │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘     │
│         │                │                │             │
└─────────┼────────────────┼────────────────┼─────────────┘
          │                │                │
          │ System Calls   │                │
          │                │                │
┌─────────▼────────────────▼────────────────▼─────────────┐
│              Linux Kernel                                 │
│                                                           │
│  ┌──────────────────────────────────────────────────┐   │
│  │       Falco eBPF Probe / Kernel Module           │   │
│  │    (Captures syscalls & kernel events)           │   │
│  └────────────────┬─────────────────────────────────┘   │
└───────────────────┼───────────────────────────────────────┘
                    │
                    ▼
┌──────────────────────────────────────────────────────────┐
│              Falco DaemonSet                              │
│                                                           │
│  ┌────────────────┐        ┌──────────────────┐         │
│  │  Rules Engine  │        │  Output Formats  │         │
│  │  - Default     │───────▶│  - Stdout        │         │
│  │  - Custom      │        │  - JSON          │         │
│  │                │        │  - gRPC          │         │
│  └────────────────┘        └────────┬─────────┘         │
└───────────────────────────────────────┼───────────────────┘
                                        │
                    ┌───────────────────┼───────────────────┐
                    │                   │                   │
                    ▼                   ▼                   ▼
          ┌─────────────────┐  ┌─────────────┐  ┌─────────────────┐
          │   Falcosidekick  │  │  Slack API  │  │   Prometheus    │
          │   (Forwarder)    │  │             │  │                 │
          └─────────────────┘  └─────────────┘  └─────────────────┘
```

## Step-by-Step Instructions

### Step 1: Install Falco

> **What:** Install Falco.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Add Falco Helm repository
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo update

# Install Falco with eBPF driver (modern approach)
helm install falco falcosecurity/falco \
  --namespace falco \
  --create-namespace \
  --set driver.kind=ebpf \
  --set falcosidekick.enabled=true \
  --set falcosidekick.webui.enabled=true \
  --set tty=true

# Wait for deployment
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/name=falco \
  -n falco \
  --timeout=120s
```

**Alternative: Kernel module driver (if eBPF not available):**
```bash
helm install falco falcosecurity/falco \
  --namespace falco \
  --create-namespace \
  --set driver.kind=module
```

### Step 2: Verify Installation

> **What:** Verify Installation.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Check Falco pods
kubectl get pods -n falco

# View Falco logs
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco

# Check driver loaded
kubectl exec -n falco \
  $(kubectl get pods -n falco -l app.kubernetes.io/name=falco -o name | head -1) \
  -- falco --version
```

Expected output:
```
Falco version: 0.36.x
Driver:
  Engine: ebpf
  Version: x.x.x
```

### Step 3: Test Default Rules

> **What:** Test Default Rules.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


Deploy a test pod that will trigger Falco alerts:

```bash
# Create test namespace
kubectl create namespace security-test

# Trigger: Terminal shell in container
kubectl run shell-test --image=nginx -n security-test
sleep 5
kubectl exec -it shell-test -n security-test -- bash
# Type 'exit' to leave

# View Falco alert
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=20 | grep shell
```

Expected alert:
```
Notice A shell was spawned in a container with an attached terminal
```

### Step 4: Trigger More Default Rules

> **What:** Trigger More Default Rules.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Deploy privileged pod (will trigger alert)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: privileged-pod
  namespace: security-test
spec:
  containers:
  - name: container
    image: busybox
    command: ["/bin/sleep", "3600"]
    securityContext:
      privileged: true
EOF

# View privilege escalation alert
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=30 | grep -i privileged
```

### Step 5: Test File Access Detection

> **What:** Test File Access Detection.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Create pod and access sensitive files
kubectl run file-access-test --image=ubuntu:20.04 -n security-test -- sleep 3600

# Wait for pod to be ready
kubectl wait --for=condition=ready pod file-access-test -n security-test --timeout=60s

# Trigger: Read sensitive file
kubectl exec -n security-test file-access-test -- cat /etc/shadow

# Trigger: Write to system directory
kubectl exec -n security-test file-access-test -- touch /bin/malicious

# View alerts
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=50 | grep -E "Read sensitive file|Write below binary"
```

### Step 6: Create Custom Falco Rules

> **What:** Create Custom Falco Rules.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


Create ConfigMap with custom rules:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-custom-rules
  namespace: falco
data:
  custom-rules.yaml: |
    # Custom rule: Detect package manager execution
    - rule: Package Manager Execution
      desc: Detect package managers running in containers
      condition: >
        spawned_process and container and
        (proc.name in (apt, apt-get, yum, dnf, apk, pip, npm))
      output: >
        Package manager executed in container
        (user=%user.name command=%proc.cmdline container=%container.name
        image=%container.image.repository:%container.image.tag)
      priority: WARNING
      tags: [container, process]
    
    # Custom rule: Detect cryptocurrency mining
    - rule: Crypto Mining Detection
      desc: Detect potential cryptocurrency mining activity
      condition: >
        spawned_process and container and
        (proc.name in (xmrig, ethminer, cgminer, bfgminer, minerd))
      output: >
        Potential crypto mining detected
        (user=%user.name command=%proc.cmdline container=%container.name
        image=%container.image.repository)
      priority: CRITICAL
      tags: [container, malware]
    
    # Custom rule: Detect SSH in container
    - rule: SSH Server in Container
      desc: Detect SSH daemon running in container
      condition: >
        spawned_process and container and
        proc.name = sshd
      output: >
        SSH server started in container
        (user=%user.name container=%container.name
        image=%container.image.repository)
      priority: WARNING
      tags: [container, ssh]
    
    # Custom rule: Detect curl/wget to suspicious domains
    - rule: Suspicious Network Tool Usage
      desc: Detect network tools accessing external resources
      condition: >
        spawned_process and container and
        (proc.name in (curl, wget)) and
        (proc.args contains "github.com/malware" or
         proc.args contains "raw.githubusercontent")
      output: >
        Suspicious network tool usage detected
        (command=%proc.cmdline user=%user.name
        container=%container.name)
      priority: WARNING
      tags: [network, suspicious]
    
    # Custom rule: Kubernetes secret access
    - rule: Read Kubernetes Secret
      desc: Detect reading of Kubernetes secrets from filesystem
      condition: >
        open_read and container and
        (fd.name glob "/var/run/secrets/kubernetes.io/*" or
         fd.name glob "/run/secrets/*")
      output: >
        Kubernetes secret accessed
        (file=%fd.name user=%user.name command=%proc.cmdline
        container=%container.name)
      priority: INFO
      tags: [kubernetes, secrets]
EOF

# Update Falco deployment to use custom rules
helm upgrade falco falcosecurity/falco \
  --namespace falco \
  --reuse-values \
  --set-file customRules."custom-rules\.yaml"=/dev/stdin <<< $(kubectl get configmap falco-custom-rules -n falco -o jsonpath='{.data.custom-rules\.yaml}')

# Restart Falco pods to load new rules
kubectl rollout restart daemonset falco -n falco
kubectl rollout status daemonset falco -n falco
```

### Step 7: Test Custom Rules

> **What:** Test Custom Rules.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Test: Package manager execution
kubectl run pkg-test --image=ubuntu:20.04 -n security-test -- sleep 3600
kubectl wait --for=condition=ready pod pkg-test -n security-test --timeout=60s
kubectl exec -n security-test pkg-test -- apt update

# Test: Network tools
kubectl exec -n security-test pkg-test -- apt install -y curl
kubectl exec -n security-test pkg-test -- curl https://raw.githubusercontent.com/test/file

# View custom rule alerts
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=50 | grep -E "Package manager|Suspicious network"
```

### Step 8: Configure Rule Priorities

> **What:** Configure Rule Priorities.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


View and test different priority levels:

```bash
# Check current priority levels in Falco config
kubectl exec -n falco \
  $(kubectl get pods -n falco -l app.kubernetes.io/name=falco -o name | head -1) \
  -- cat /etc/falco/falco.yaml | grep -A 10 priority

# Priorities: DEBUG, INFORMATIONAL, NOTICE, WARNING, ERROR, CRITICAL, ALERT, EMERGENCY

# Filter logs by priority
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco | grep "Priority: CRITICAL"
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco | grep "Priority: WARNING"
```

### Step 9: Enable JSON Output

> **What:** Enable JSON Output.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Update Falco to output JSON format
helm upgrade falco falcosecurity/falco \
  --namespace falco \
  --reuse-values \
  --set falco.jsonOutput=true \
  --set falco.jsonIncludeOutputProperty=true

# Restart to apply changes
kubectl rollout restart daemonset falco -n falco

# View JSON formatted alerts
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=10 | jq '.'
```

### Step 10: Access Falcosidekick UI

> **What:** Access Falcosidekick UI.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Port-forward to Falcosidekick UI
kubectl port-forward -n falco svc/falco-falcosidekick-ui 2802:2802 &

# Open browser to http://localhost:2802
echo "Open http://localhost:2802 in your browser"
```

The UI shows:
- Real-time alerts dashboard
- Event statistics
- Alert trends
- Event details

### Step 11: Configure Slack Alerts (Optional)

> **What:** Configure Slack Alerts (Optional).
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# If you have a Slack webhook URL
SLACK_WEBHOOK_URL="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"

# Update Falcosidekick with Slack integration
helm upgrade falco falcosecurity/falco \
  --namespace falco \
  --reuse-values \
  --set falcosidekick.config.slack.webhookurl=$SLACK_WEBHOOK_URL \
  --set falcosidekick.config.slack.minimumpriority=warning

# Test by triggering an alert
kubectl exec -n security-test shell-test -- bash
# Check Slack channel for alert
```

### Step 12: Macros and Lists

> **What:** Macros and Lists.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


Create reusable rule components:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-macros-lists
  namespace: falco
data:
  macros-lists.yaml: |
    # Define lists (reusable arrays)
    - list: allowed_dev_binaries
      items: [vim, nano, emacs, vi]
    
    - list: sensitive_paths
      items: [/etc/passwd, /etc/shadow, /etc/sudoers]
    
    # Define macros (reusable conditions)
    - macro: container_is_running
      condition: (container.id != host)
    
    - macro: is_package_manager
      condition: (proc.name in (apt, apt-get, yum, dnf, pip, npm, gem))
    
    - macro: protected_file_access
      condition: (fd.name in (sensitive_paths))
    
    # Rules using macros and lists
    - rule: Development Tools in Production
      desc: Detect usage of dev tools in production containers
      condition: >
        spawned_process and
        container_is_running and
        proc.name in (allowed_dev_binaries) and
        container.image.tag = latest
      output: >
        Development tool used in production container
        (tool=%proc.name container=%container.name image=%container.image.repository)
      priority: WARNING
      tags: [container, development]
EOF
```

### Step 13: Exception Handling

> **What:** Exception Handling.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


Add exceptions to rules to reduce false positives:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-exceptions
  namespace: falco
data:
  exceptions.yaml: |
    # Exception for monitoring tools
    - rule: Terminal shell in container
      exceptions:
      - name: known_admin_tools
        comps: [container.image.repository]
        values: [kubectl, k9s, rancher/rancher]
    
    # Exception for CI/CD pipelines
    - rule: Write below binary dir
      exceptions:
      - name: ci_cd_pipelines
        comps: [container.image.repository, proc.name]
        values:
        - [docker/dind, cp]
        - [gitlab/gitlab-runner, install]
    
    # Exception for specific namespaces
    - rule: Package Manager Execution
      exceptions:
      - name: build_namespaces
        comps: [k8s.ns.name]
        values: [build, ci, development]
EOF
```

### Step 14: Analyze Falco Statistics

> **What:** Analyze Falco Statistics.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Get Falco metrics
kubectl exec -n falco \
  $(kubectl get pods -n falco -l app.kubernetes.io/name=falco -o name | head -1) \
  -- bash -c 'kill -USR1 $(pidof falco)'

# View statistics in logs
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=100 | grep -A 20 "Events detected"
```

### Step 15: Export and Analyze Events

> **What:** Export and Analyze Events.
> **Why:** This sets up runtime detection before you generate suspicious behavior and alert on it.


```bash
# Export recent events
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=1000 > falco-events.log

# Parse JSON events
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=1000 | \
  jq 'select(.priority == "WARNING" or .priority == "CRITICAL")' > critical-events.json

# Count events by rule
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=1000 | \
  jq -r '.rule' | sort | uniq -c | sort -rn

# Events by container
kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco --tail=1000 | \
  jq -r '.output_fields."container.name"' | sort | uniq -c | sort -rn
```

## Verification Checklist

- [ ] Falco DaemonSet running on all nodes
- [ ] Default rules detecting threats
- [ ] Custom rules loaded and active
- [ ] Shell spawning detected
- [ ] Privileged container detected
- [ ] Sensitive file access detected
- [ ] Package manager execution detected
- [ ] JSON output working
- [ ] Falcosidekick UI accessible
- [ ] Alerts visible in logs

## Troubleshooting

**Falco pods failing to start:**
- Check kernel headers: `uname -r` and ensure headers installed
- Try kernel module instead of eBPF: `--set driver.kind=module`
- View driver loader logs: `kubectl logs -n falco -l app.kubernetes.io/name=falco -c falco-driver-loader`
- Check `/dev/` permissions on nodes

**No alerts appearing:**
- Verify rules loaded: `kubectl exec -n falco <pod> -- falco --list`
- Check rule syntax in ConfigMaps
- Ensure activities are actually happening (trigger test events)
- Review Falco configuration: `kubectl get cm -n falco`

**Too many false positives:**
- Add exceptions to rules
- Adjust rule conditions to be more specific
- Use macros and lists for maintainability
- Increase priority threshold: `--set falco.priority=WARNING`

**High resource usage:**
- Limit syscall capture with filters
- Reduce rule complexity
- Use eBPF instead of kernel module (more efficient)
- Adjust buffering: `kubectl edit cm falco -n falco`

## Cleanup

```bash
# Delete test resources
kubectl delete namespace security-test

# Uninstall Falco (optional)
helm uninstall falco -n falco
kubectl delete namespace falco

# Stop port-forward
pkill kubectl && wait
```

## Key Takeaways

1. **Falco monitors runtime behavior** using syscalls and kernel events
2. **Rules engine** evaluates events against security policies
3. **Default rules** cover common threats out-of-the-box
4. **Custom rules** enable organization-specific detections
5. **Macros and lists** make rules reusable and maintainable
6. **Exceptions** reduce false positives
7. **Multiple output formats**: stdout, JSON, gRPC
8. **Falcosidekick** routes alerts to 50+ destinations
9. **Priority levels** help filter important alerts
10. **eBPF driver** offers better performance than kernel module

## Next Steps

- **[Module 04: Observability](../../04-observability/)** - Prometheus, Grafana, logging
- Integrate Falco with SIEM (Splunk, Elastic)
- Create incident response playbooks
- Automate response with Falco Talon
- Deploy across multiple clusters

## Additional Resources

- [Falco Documentation](https://falco.org/docs/)
- [Falco Rules Repository](https://github.com/falcosecurity/rules)
- [Falcosidekick](https://github.com/falcosecurity/falcosidekick)
- [Rule Writing Guide](https://falco.org/docs/rules/)
- [Falco vs. Other Tools](https://sysdig.com/blog/falco-vs-aqua-vs-twistlock/)
