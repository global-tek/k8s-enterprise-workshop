# Lab 05: Advanced Security with Policy as Code

## Lab Overview

Implement comprehensive security controls using Policy as Code with OPA Gatekeeper, Kyverno, and Falco. Learn to enforce security policies, detect runtime threats, and maintain compliance through automated policy enforcement.

## Lab Objectives

- Deploy OPA Gatekeeper for admission control
- Implement Kyverno policies
- Configure Falco for runtime security
- Create custom security policies
- Implement compliance frameworks (PCI-DSS, CIS, SOC2)
- Automate security scanning
- Monitor and alert on policy violations

## Prerequisites

- Kubernetes cluster (v1.27+)
- kubectl configured
- Helm 3.x
- Admin access to cluster

## Duration

120-150 minutes

## Lab Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│              Policy-as-Code Security Platform                         │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Admission Control Layer                                        │  │
│  │  ┌────────────────────┬─────────────────────────────────────┐  │  │
│  │  │ OPA Gatekeeper     │ Kyverno                             │  │  │
│  │  │                    │                                     │  │  │
│  │  │ - Rego policies    │ - YAML policies                     │  │  │
│  │  │ - Constraints      │ - Validation                        │  │  │
│  │  │ - Templates        │ - Mutation                          │  │  │
│  │  │ - Audit            │ - Generation                        │  │  │
│  │  └────────────────────┴─────────────────────────────────────┘  │  │
│  │           │                        │                            │  │
│  │           ▼                        ▼                            │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Kubernetes API │Server                                     │  │  │
│  │  │ - Intercept requests                                      │  │  │
│  │  │ - Validate against policies                               │  │  │
│  │  │ - Allow/Deny/Mutate                                       │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Runtime Security Layer                                         │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Falco (eBPF-based Runtime Detection)                      │  │  │
│  │  │                                                            │  │  │
│  │  │ - System call monitoring                                  │  │  │
│  │  │ - File integrity monitoring                               │  │  │
│  │  │ - Network activity detection                              │  │  │
│  │  │ - Container escape detection                              │  │  │
│  │  │ - Privilege escalation detection                          │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  │           │                                                      │  │
│  │           ▼                                                      │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Falcosidekick (Event Routing)                            │  │  │
│  │  │ → Slack, PagerDuty, Elasticsearch, Lambda                 │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                                                                       │
│  Security Controls:                                                   │
│  ✓ No privileged containers                                          │
│  ✓ Read-only root filesystem                                         │
│  ✓ Non-root user required                                            │
│  ✓ Resource limits enforced                                          │
│  ✓ Approved registries only                                          │
│  ✓ NetworkPolicies required                                          │
│  ✓ Runtime threat detection                                          │
└──────────────────────────────────────────────────────────────────────┘
```

## Setup

### Step 1: Install OPA Gatekeeper

> **What:** Install OPA Gatekeeper.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Install Gatekeeper
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/release-3.14/deploy/gatekeeper.yaml

# Wait for Gatekeeper to be ready
kubectl wait --for=condition=Ready pod -l control-plane=controller-manager \
  -n gatekeeper-system --timeout=90s

# Verify installation
kubectl get pods -n gatekeeper-system
kubectl get crd | grep gatekeeper
```

### Step 2: Install Kyverno

> **What:** Install Kyverno.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Add Kyverno Helm repository
helm repo add kyverno https://kyverno.github.io/kyverno/
helm repo update

# Install Kyverno
helm install kyverno kyverno/kyverno \
  --namespace kyverno \
  --create-namespace \
  --set replicaCount=3

# Verify installation
kubectl get pods -n kyverno
```

### Step 3: Install Falco

> **What:** Install Falco.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Add Falco Helm repository
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo update

# Install Falco with Falcosidekick
helm install falco falcosecurity/falco \
  --namespace falco \
  --create-namespace \
  --set driver.kind=ebpf \
  --set falcosidekick.enabled=true \
  --set falcosidekick.config.slack.webhookurl=https://hooks.slack.com/services/YOUR/WEBHOOK/URL

# Verify installation
kubectl get pods -n falco
```

## OPA Gatekeeper Policies

### Step 4: Deny Privileged Containers

> **What:** Deny Privileged Containers.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Create ConstraintTemplate
kubectl apply -f - <<EOF
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8spspprivilegedcontainer
spec:
  crd:
    spec:
      names:
        kind: K8sPSPPrivilegedContainer
      validation:
        openAPIV3Schema:
          type: object
          properties:
            exemptImages:
              type: array
              items:
                type: string
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8spspprivilegedcontainer

        violation[{"msg": msg}] {
          container := input_containers[_]
          container.securityContext.privileged
          not exempt_image(container.image)
          msg := sprintf("Privileged container is not allowed: %v", [container.name])
        }

        input_containers[container] {
          container := input.review.object.spec.containers[_]
        }

        input_containers[container] {
          container := input.review.object.spec.initContainers[_]
        }

        exempt_image(image) {
          exempt_images := object.get(input, ["parameters", "exemptImages"], [])
          img := exempt_images[_]
          startswith(image, img)
        }
EOF

# Create Constraint
kubectl apply -f - <<EOF
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sPSPPrivilegedContainer
metadata:
  name: deny-privileged-containers
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    excludedNamespaces:
      - kube-system
      - gatekeeper-system
      - kyverno
  parameters:
    exemptImages:
      - "falcosecurity/falco"
EOF

# Test the policy
kubectl run test-privileged \
  --image=nginx \
  --overrides='{"spec": {"containers": [{"name": "nginx", "image": "nginx", "securityContext": {"privileged": true}}]}}'

# Should see: Error from server: admission webhook denied
```

### Step 5: Require Resource Limits

> **What:** Require Resource Limits.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
kubectl apply -f - <<EOF
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8srequiredresources
spec:
  crd:
    spec:
      names:
        kind: K8sRequiredResources
      validation:
        openAPIV3Schema:
          type: object
          properties:
            limits:
              type: array
              items:
                type: string
            requests:
              type: array
              items:
                type: string
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8srequiredresources

        violation[{"msg": msg}] {
          container := input_containers[_]
          required := input.parameters.limits[_]
          not container.resources.limits[required]
          msg := sprintf("Container <%v> does not have <%v> limit set", [container.name, required])
        }

        violation[{"msg": msg}] {
          container := input_containers[_]
          required := input.parameters.requests[_]
          not container.resources.requests[required]
          msg := sprintf("Container <%v> does not have <%v> request set", [container.name, required])
        }

        input_containers[container] {
          container := input.review.object.spec.containers[_]
        }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredResources
metadata:
  name: require-resources
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    excludedNamespaces:
      - kube-system
  parameters:
    limits: ["cpu", "memory"]
    requests: ["cpu", "memory"]
EOF
```

### Step 6: Allowed Container Registries

> **What:** Allowed Container Registries.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
kubectl apply -f - <<EOF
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
          container := input_containers[_]
          not allowed_repo(container.image)
          msg := sprintf("Container image <%v> is not from allowed repository", [container.image])
        }

        allowed_repo(image) {
          repo := input.parameters.repos[_]
          startswith(image, repo)
        }

        input_containers[container] {
          container := input.review.object.spec.containers[_]
        }

        input_containers[container] {
          container := input.review.object.spec.initContainers[_]
        }
---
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
      - "gcr.io/my-company/"
      - "docker.io/myorg/"
      - "quay.io/approved/"
EOF
```

## Kyverno Policies

### Step 7: Generate NetworkPolicies

> **What:** Generate NetworkPolicies.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
kubectl apply -f - <<EOF
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: add-default-networkpolicy
  annotations:
    policies.kyverno.io/title: Add Default NetworkPolicy
    policies.kyverno.io/description: >-
      Automatically generate a default deny-all NetworkPolicy for new namespaces
spec:
  rules:
  - name: add-networkpolicy
    match:
      any:
      - resources:
          kinds:
          - Namespace
    generate:
      apiVersion: networking.k8s.io/v1
      kind: NetworkPolicy
      name: default-deny-all
      namespace: "{{request.object.metadata.name}}"
      synchronize: true
      data:
        spec:
          podSelector: {}
          policyTypes:
          - Ingress
          - Egress
EOF
```

### Step 8: Mutate Pod Security

> **What:** Mutate Pod Security.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
kubectl apply -f - <<EOF
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: add-pod-security
  annotations:
    policies.kyverno.io/title: Add Pod Security Standards
    policies.kyverno.io/description: >-
      Automatically add security context to pods
spec:
  rules:
  - name: add-security-context
    match:
      any:
      - resources:
          kinds:
          - Pod
    mutate:
      patchStrategicMerge:
        spec:
          securityContext:
            runAsNonRoot: true
            seccompProfile:
              type: RuntimeDefault
          containers:
          - (name): "*"
            securityContext:
              allowPrivilegeEscalation: false
              capabilities:
                drop:
                - ALL
              readOnlyRootFilesystem: true
EOF
```

### Step 9: Validate Pod Security Standards

> **What:** Validate Pod Security Standards.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
kubectl apply -f - <<EOF
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: restricted-pod-security
  annotations:
    policies.kyverno.io/title: Restricted Pod Security Standards
    policies.kyverno.io/severity: high
spec:
  validationFailureAction: enforce
  background: true
  rules:
  - name: restricted
    match:
      any:
      - resources:
          kinds:
          - Pod
    exclude:
      any:
      - resources:
          namespaces:
          - kube-system
          - kyverno
          - gatekeeper-system
    validate:
      message: >-
        Pod must run as non-root, drop all capabilities, and have read-only root filesystem
      pattern:
        spec:
          securityContext:
            runAsNonRoot: true
            seccompProfile:
              type: RuntimeDefault
          containers:
          - name: "*"
            securityContext:
              allowPrivilegeEscalation: false
              capabilities:
                drop:
                - ALL
              readOnlyRootFilesystem: true
EOF
```

## Runtime Security with Falco

### Step 10: Configure Falco Rules

> **What:** Configure Falco Rules.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Custom Falco rules
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-custom-rules
  namespace: falco
data:
  custom-rules.yaml: |
    - rule: Unauthorized Process in Container
      desc: Detect processes not in allow list running in containers
      condition: >
        spawned_process and
        container and
        not proc.name in (allowed_processes)
      output: >
        Unauthorized process started in container
        (user=%user.name command=%proc.cmdline container=%container.name image=%container.image.repository)
      priority: WARNING
      tags: [container, process]
    
    - rule: Write to Non-Approved Directory
      desc: Detect writes outside of approved paths
      condition: >
        open_write and
        container and
        not fd.name startswith /tmp and
        not fd.name startswith /var/app
      output: >
        Write to non-approved directory
        (user=%user.name file=%fd.name container=%container.name image=%container.image.repository)
      priority: WARNING
    
    - rule: Sensitive File Access
      desc: Detect access to sensitive files
      condition: >
        open_read and
        container and
        (fd.name startswith /etc/shadow or
         fd.name startswith /etc/passwd or
         fd.name contains id_rsa or
         fd.name contains id_dsa)
      output: >
        Sensitive file opened for reading
        (user=%user.name file=%fd.name container=%container.name image=%container.image.repository)
      priority: CRITICAL
      tags: [file, sensitive]
    
    - rule: Crypto Mining Activity
      desc: Detect potential crypto mining
      condition: >
        spawned_process and
        container and
        (proc.name in (cryptomining_pool_tools) or
         proc.cmdline contains "stratum+tcp" or
         proc.cmdline contains "xmrig" or
         proc.cmdline contains "minerd")
      output: >
        Potential crypto mining activity detected
        (user=%user.name command=%proc.cmdline container=%container.name)
      priority: CRITICAL
      tags: [crypto, mining]
    
    - list: allowed_processes
      items: [nginx, node, python, java]
    
    - list: cryptomining_pool_tools
      items: [xmrig, minerd, cpuminer, ethminer]
EOF

# Update Falco to use custom rules
helm upgrade falco falcosecurity/falco \
  --namespace falco \
  --reuse-values \
  --set customRules.custom-rules.yaml="$(kubectl get cm falco-custom-rules -n falco -o jsonpath='{.data.custom-rules\.yaml}')"
```

### Step 11: Configure Falcosidekick for Automated Response

> **What:** Configure Falcosidekick for Automated Response.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Deploy Falcosidekick with response capabilities
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: falcosidekick-config
  namespace: falco
data:
  config.yaml: |
    slack:
      webhookurl: "https://hooks.slack.com/services/YOUR/WEBHOOK/URL"
      minimumpriority: "warning"
    
    webhook:
      address: "http://response-engine:8080/alert"
    
    elasticsearch:
      hostport: "elasticsearch:9200"
      index: "falco"
      type: "event"
    
    cloudwatchlogs:
      loggroup: "falco-alerts"
      logstream: "production"
EOF

# Deploy response engine (example: delete malicious pods)
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: falco-response-engine
  namespace: falco
spec:
  replicas: 1
  selector:
    matchLabels:
      app: response-engine
  template:
    metadata:
      labels:
        app: response-engine
    spec:
      serviceAccountName: falco-response
      containers:
      - name: engine
        image: python:3.11-slim
        command:
        - python
        - -u
        - /app/response.py
        volumeMounts:
        - name: script
          mountPath: /app
      volumes:
      - name: script
        configMap:
          name: response-script
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: falco-response
  namespace: falco
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: falco-response
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "delete"]
- apiGroups: [""]
  resources: ["events"]
  verbs: ["create"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: falco-response
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: falco-response
subjects:
- kind: ServiceAccount
  name: falco-response
  namespace: falco
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: response-script
  namespace: falco
data:
  response.py: |
    from flask import Flask, request
    from kubernetes import client, config
    import json
    
    app = Flask(__name__)
    config.load_incluster_config()
    v1 = client.CoreV1Api()
    
    @app.route('/alert', methods=['POST'])
    def handle_alert():
        alert = request.json
        priority = alert.get('priority', '')
        
        if priority == 'Critical':
            # Extract pod information
            output_fields = alert.get('output_fields', {})
            pod_name = output_fields.get('k8s.pod.name')
            namespace = output_fields.get('k8s.ns.name', 'default')
            
            if pod_name:
                print(f"Terminating malicious pod: {namespace}/{pod_name}")
                try:
                    v1.delete_namespaced_pod(pod_name, namespace)
                    print(f"Pod {pod_name} deleted successfully")
                except Exception as e:
                    print(f"Error deleting pod: {e}")
        
        return '', 200
    
    if __name__ == '__main__':
        app.run(host='0.0.0.0', port=8080)
---
apiVersion: v1
kind: Service
metadata:
  name: response-engine
  namespace: falco
spec:
  selector:
    app: response-engine
  ports:
  - port: 8080
EOF
```

## Compliance Frameworks

### Step 12: CIS Kubernetes Benchmark

> **What:** CIS Kubernetes Benchmark.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Apply CIS Benchmark policies with Kyverno
kubectl apply -f https://raw.githubusercontent.com/kyverno/policies/main/pod-security/restricted/restricted.yaml

# Install kube-bench for auditing
kubectl apply -f https://raw.githubusercontent.com/aquasecurity/kube-bench/main/job.yaml

# Check results
kubectl logs job/kube-bench
```

## Monitoring and Reporting

### Step 13: Policy Violation Dashboard

> **What:** Policy Violation Dashboard.
> **Why:** This builds the policy and runtime security layers before you enforce policy as code.


```bash
# Create Grafana dashboard for policy violations
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: policy-dashboard
  namespace: monitoring
  labels:
    grafana_dashboard: "1"
data:
  policy-violations.json: |
    {
      "title": "Policy Violations Dashboard",
      "panels": [
        {
          "id": 1,
          "title": "Gatekeeper Violations",
          "targets": [{
            "expr": "sum(gatekeeper_violations{enforcement_action='deny'}) by (constraint_kind, constraint_name)"
          }],
          "type": "graph"
        },
        {
          "id": 2,
          "title": "Kyverno Policy Results",
          "targets": [{
            "expr": "sum(kyverno_policy_results_total) by (policy_name, rule_result)"
          }],
          "type": "table"
        },
        {
          "id": 3,
          "title": "Falco Alerts by Severity",
          "targets": [{
            "expr": "sum(rate(falco_events[5m])) by (priority)"
          }],
          "type": "piechart"
        }
      ]
    }
EOF
```

## Cleanup

```bash
# Remove all policies
kubectl delete clusterpolicy --all
kubectl delete constrainttemplates --all

# Uninstall components
helm uninstall falco -n falco
helm uninstall kyverno -n kyverno
kubectl delete -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/release-3.14/deploy/gatekeeper.yaml

# Delete namespaces
kubectl delete namespace falco kyverno
```

## Key Learnings

1. **Policy as Code** - Version-controlled security policies
2. **Admission control** - Prevent insecure configurations
3. **Runtime security** - Detect threats in real-time
4. **Automated response** - Kill malicious pods automatically
5. **Compliance** - Enforce regulatory requirements
6. **defense in depth** - Multiple security layers
7. **Observability** - Visibility into violations

## References

- [OPA Gatekeeper](https://open-policy-agent.github.io/gatekeeper/)
- [Kyverno](https://kyverno.io/)
- [Falco](https://falco.org/)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [CIS Kubernetes Benchmark](https://www.cisecurity.org/benchmark/kubernetes)
