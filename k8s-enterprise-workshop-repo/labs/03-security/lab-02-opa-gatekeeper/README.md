# Lab 02: OPA Gatekeeper - Policy as Code

## Objective
Deploy OPA Gatekeeper to enforce custom policies using Rego language, implementing policy as code for comprehensive compliance and security controls.

## Duration
120 minutes

## Prerequisites
- Running Kubernetes cluster (1.16+)
- kubectl configured
- Basic understanding of admission controllers
- Completed Lab 01 (PSS) recommended

## Learning Outcomes
- Understand OPA Gatekeeper architecture
- Create ConstraintTemplates with Rego
- Implement Constraints to enforce policies
- Use mutations to modify resources
- Audit existing cluster resources
- Debug and troubleshoot policies

## Architecture

```
┌──────────────────────────────────────────────────────────┐
│           Kubernetes API Server                           │
│                                                           │
│  ┌────────────────────────────────────────────────────┐  │
│  │   Admission Webhook                                │  │
│  │   (Validates & Mutates)                            │  │
│  └────────────────┬───────────────────────────────────┘  │
│                   │                                       │
└───────────────────┼───────────────────────────────────────┘
                    │
                    ▼
┌───────────────────────────────────────────────────────────┐
│              OPA Gatekeeper Controller                     │
│                                                           │
│  ┌──────────────┐    ┌──────────────┐   ┌────────────┐  │
│  │ Constraint   │    │  Constraint  │   │  Mutation  │  │
│  │ Templates    │───►│ Instances    │   │  Webhooks  │  │
│  │ (Rego logic) │    │  (Config)    │   │  (Assign)  │  │
│  └──────────────┘    └──────────────┘   └────────────┘  │
│                                                           │
│  ┌──────────────────────────────────────────────────┐   │
│  │  Audit Controller                                 │   │
│  │  (Scans existing resources)                       │   │
│  └──────────────────────────────────────────────────┘   │
└───────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Install OPA Gatekeeper

> **What:** Install OPA Gatekeeper.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


```bash
# Install latest version
kubectl apply -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.15.0/deploy/gatekeeper.yaml

# Wait for deployment
kubectl wait --for=condition=ready pod \
  -l control-plane=controller-manager \
  -n gatekeeper-system \
  --timeout=120s

kubectl wait --for=condition=ready pod \
  -l control-plane=audit-controller \
  -n gatekeeper-system \
  --timeout=120s
```

**Verify installation:**
```bash
kubectl get pods -n gatekeeper-system
kubectl get crd | grep gatekeeper
kubectl get validatingwebhookconfigurations | grep gatekeeper
```

Expected CRDs:
- configs.config.gatekeeper.sh
- constrainttemplates.templates.gatekeeper.sh
- assign.mutations.gatekeeper.sh
- assignmetadata.mutations.gatekeeper.sh

### Step 2: Create Your First ConstraintTemplate

> **What:** Create Your First ConstraintTemplate.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


This template requires specific labels on all namespaces:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8srequiredlabels
  annotations:
    description: "Requires resources to contain specified labels"
spec:
  crd:
    spec:
      names:
        kind: K8sRequiredLabels
      validation:
        openAPIV3Schema:
          type: object
          properties:
            message:
              type: string
            labels:
              type: array
              description: "List of required labels"
              items:
                type: object
                properties:
                  key:
                    type: string
                  allowedRegex:
                    type: string
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8srequiredlabels

        violation[{"msg": msg, "details": {"missing_labels": missing}}] {
          provided := {label | input.review.object.metadata.labels[label]}
          required := {label | label := input.parameters.labels[_].key}
          missing := required - provided
          count(missing) > 0
          msg := sprintf("You must provide labels: %v", [missing])
        }

        violation[{"msg": msg}] {
          value := input.review.object.metadata.labels[key]
          expected := input.parameters.labels[_]
          expected.key == key
          expected.allowedRegex != ""
          not re_match(expected.allowedRegex, value)
          msg := sprintf("Label <%v: %v> does not match required regex: %v", [key, value, expected.allowedRegex])
        }
EOF
```

**Verify template creation:**
```bash
kubectl get constrainttemplates
kubectl describe constrainttemplate k8srequiredlabels
```

### Step 3: Create a Constraint from the Template

> **What:** Create a Constraint from the Template.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Require "owner" and "environment" labels on all namespaces:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: ns-must-have-owner-and-env
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Namespace"]
  parameters:
    message: "All namespaces must have 'owner' and 'environment' labels"
    labels:
      - key: "owner"
        allowedRegex: "^[a-zA-Z]+$"
      - key: "environment"
        allowedRegex: "^(dev|staging|prod)$"
EOF
```

**Check constraint:**
```bash
kubectl get k8srequiredlabels
kubectl describe k8srequiredlabels ns-must-have-owner-and-env
```

### Step 4: Test the Policy - Create Compliant Namespace

> **What:** Test the Policy - Create Compliant Namespace.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


```bash
# This should SUCCEED
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: compliant-ns
  labels:
    owner: "alice"
    environment: "dev"
EOF

kubectl get ns compliant-ns --show-labels
```

✅ Success!

### Step 5: Test the Policy - Create Non-Compliant Namespace

> **What:** Test the Policy - Create Non-Compliant Namespace.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


```bash
# This should FAIL - missing labels
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: noncompliant-ns
EOF
```

Expected error: "You must provide labels: {environment, owner}"

```bash
# This should FAIL - invalid environment value
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: bad-env-ns
  labels:
    owner: "bob"
    environment: "testing"  # not allowed!
EOF
```

Expected error: "Label <environment: testing> does not match required regex: ^(dev|staging|prod)$"

### Step 6: Container Image Registry Policy

> **What:** Container Image Registry Policy.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Only allow images from approved registries:

```bash
cat <<EOF | kubectl apply -f -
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
          satisfied := [good | repo = input.parameters.repos[_] ; good = startswith(container.image, repo)]
          not any(satisfied)
          msg := sprintf("container <%v> has an invalid image repo <%v>, allowed repos are %v", [container.name, container.image, input.parameters.repos])
        }

        violation[{"msg": msg}] {
          container := input.review.object.spec.initContainers[_]
          satisfied := [good | repo = input.parameters.repos[_] ; good = startswith(container.image, repo)]
          not any(satisfied)
          msg := sprintf("initContainer <%v> has an invalid image repo <%v>, allowed repos are %v", [container.name, container.image, input.parameters.repos])
        }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sAllowedRepos
metadata:
  name: allowed-docker-registries
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaceSelector:
      matchExpressions:
      - key: environment
        operator: In
        values: ["prod", "staging"]
  parameters:
    repos:
      - "gcr.io/mycompany/"
      - "docker.io/mycompany/"
      - "quay.io/mycompany/"
      - "registry.k8s.io/"
EOF
```

**Test the registry policy:**
```bash
# Create a staging namespace first
kubectl create namespace staging-test
kubectl label namespace staging-test environment=staging owner=alice

# This should FAIL - using docker.io/nginx (not from allowed repos)
kubectl run nginx --image=nginx:alpine -n staging-test
```

Error: "container <nginx> has an invalid image repo <nginx:alpine>"

```bash
# This should SUCCEED - using allowed registry
kubectl run nginx --image=gcr.io/mycompany/nginx:alpine -n staging-test --dry-run=client -o yaml | kubectl apply -f -
```

### Step 7: Require Resource Limits

> **What:** Require Resource Limits.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Ensure all containers have CPU/memory limits:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8scontainerlimits
spec:
  crd:
    spec:
      names:
        kind: K8sContainerLimits
      validation:
        openAPIV3Schema:
          type: object
          properties:
            cpu:
              type: string
            memory:
              type: string
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8scontainerlimits

        missing_cpu(container) {
          not container.resources.limits.cpu
        }

        missing_memory(container) {
          not container.resources.limits.memory
        }

        violation[{"msg": msg}] {
          container := input.review.object.spec.containers[_]
          missing_cpu(container)
          msg := sprintf("Container <%v> has no CPU limit", [container.name])
        }

        violation[{"msg": msg}] {
          container := input.review.object.spec.containers[_]
          missing_memory(container)
          msg := sprintf("Container <%v> has no memory limit", [container.name])
        }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sContainerLimits
metadata:
  name: container-must-have-limits
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
    namespaceSelector:
      matchLabels:
        environment: prod
  parameters:
    cpu: "2"
    memory: "2Gi"
EOF
```

### Step 8: Block Privileged Containers

> **What:** Block Privileged Containers.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8spspprivileged
spec:
  crd:
    spec:
      names:
        kind: K8sPSPPrivileged
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8spspprivileged

        violation[{"msg": msg}] {
          container := input.review.object.spec.containers[_]
          container.securityContext.privileged
          msg := sprintf("Privileged container <%v> is not allowed", [container.name])
        }

        violation[{"msg": msg}] {
          container := input.review.object.spec.initContainers[_]
          container.securityContext.privileged
          msg := sprintf("Privileged initContainer <%v> is not allowed", [container.name])
        }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sPSPPrivileged
metadata:
  name: no-privileged-containers
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Pod"]
EOF
```

**Test:**
```bash
kubectl create namespace test --dry-run=client -o yaml | kubectl apply -f -

# This should FAIL
kubectl run privileged-test --image=nginx --dry-run=client -o yaml \
  --overrides='{"spec":{"containers":[{"name":"nginx","image":"nginx","securityContext":{"privileged":true}}]}}' \
  -n test | kubectl apply -f -
```

### Step 9: Use Mutations to Auto-Add Labels

> **What:** Use Mutations to Auto-Add Labels.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Automatically add labels to resources:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: mutations.gatekeeper.sh/v1
kind: Assign
metadata:
  name: add-default-labels
spec:
  applyTo:
    - groups: [""]
      kinds: ["Pod"]
      versions: ["v1"]
  location: "metadata.labels.managed-by"
  parameters:
    assign:
      value: "gatekeeper"
EOF
```

**Test mutation:**
```bash
kubectl run test-mutation --image=nginx:alpine -n default --dry-run=client -o yaml | kubectl apply -f -

# Check if label was added
kubectl get pod test-mutation -o jsonpath='{.metadata.labels.managed-by}'
# Should output: gatekeeper

kubectl delete pod test-mutation
```

### Step 10: Audit Existing Resources

> **What:** Audit Existing Resources.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Gatekeeper continuously audits existing resources in the cluster:

```bash
# Check audit results
kubectl get constraints -A

# Get violations for a specific constraint
kubectl get k8srequiredlabels ns-must-have-owner-and-env -o yaml | grep -A 20 status
```

View violations:
```bash
kubectl get k8srequiredlabels ns-must-have-owner-and-env -o jsonpath='{.status.violations}' | jq
```

### Step 11: Exclude Namespaces from Policies

> **What:** Exclude Namespaces from Policies.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Exempt system namespaces:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: config.gatekeeper.sh/v1alpha1
kind: Config
metadata:
  name: config
  namespace: gatekeeper-system
spec:
  match:
    - excludedNamespaces:
        - kube-system
        - kube-public
        - kube-node-lease
        - gatekeeper-system
      processes:
        - "*"
EOF
```

### Step 12: Dry Run Mode for Testing

> **What:** Dry Run Mode for Testing.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Test policies without enforcement:

```bash
# Update constraint to use dryrun
kubectl annotate k8srequiredlabels ns-must-have-owner-and-env \
  enforcement-action=dryrun

# Now violations are logged but not blocked
kubectl create namespace test-dryrun
# This succeeds but violation is recorded

# Check violations
kubectl get k8srequiredlabels ns-must-have-owner-and-env -o yaml | grep -A 10 violations

# Re-enable enforcement
kubectl annotate k8srequiredlabels ns-must-have-owner-and-env \
  enforcement-action-
```

### Step 13: Export and Backup Policies

> **What:** Export and Backup Policies.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


```bash
# Export all constraint templates
kubectl get constrainttemplates -o yaml > gatekeeper-templates-backup.yaml

# Export all constraints
kubectl get constraints -A -o yaml > gatekeeper-constraints-backup.yaml

# Export mutations
kubectl get assign,assignmetadata -A -o yaml > gatekeeper-mutations-backup.yaml
```

### Step 14: Monitor Gatekeeper Metrics

> **What:** Monitor Gatekeeper Metrics.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


```bash
# Port forward to metrics endpoint
kubectl port-forward -n gatekeeper-system \
  $(kubectl get pod -n gatekeeper-system -l control-plane=controller-manager -o jsonpath='{.items[0].metadata.name}') \
  8888:8888

# In another terminal, check metrics
curl http://localhost:8888/metrics | grep gatekeeper
```

Key metrics:
- `gatekeeper_constraints` - Number of constraints
- `gatekeeper_constraint_template_ingestion_count` - Template creation count
- `gatekeeper_violations` - Current violations

### Step 15: Advanced Rego - Unique Ingress Hosts

> **What:** Advanced Rego - Unique Ingress Hosts.
> **Why:** This creates policy templates and constraints before you enforce cluster-wide rules with Rego.


Ensure no two Ingresses use the same hostname:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8suniqueingresshost
spec:
  crd:
    spec:
      names:
        kind: K8sUniqueIngressHost
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8suniqueingresshost

        identical(obj, review) {
          obj.metadata.namespace == review.object.metadata.namespace
          obj.metadata.name == review.object.metadata.name
        }

        violation[{"msg": msg}] {
          input.review.kind.kind == "Ingress"
          re_match("^(extensions|networking.k8s.io)$", input.review.kind.group)
          host := input.review.object.spec.rules[_].host
          other := data.inventory.namespace[ns][otherapiversion]["Ingress"][name]
          re_match("^(extensions|networking.k8s.io)/.+$", otherapiversion)
          other.spec.rules[_].host == host
          not identical(other, input.review)
          msg := sprintf("Ingress host conflicts with an existing Ingress <%v/%v>", [ns, name])
        }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sUniqueIngressHost
metadata:
  name: unique-ingress-host
spec:
  match:
    kinds:
      - apiGroups: ["extensions", "networking.k8s.io"]
        kinds: ["Ingress"]
EOF
```

**Enable data replication for this policy:**
```bash
cat <<EOF | kubectl apply -f -
apiVersion: config.gatekeeper.sh/v1alpha1
kind: Config
metadata:
  name: config
  namespace: gatekeeper-system
spec:
  sync:
    syncOnly:
      - group: "networking.k8s.io"
        version: "v1"
        kind: "Ingress"
EOF
```

## Verification Checklist

- [ ] Gatekeeper controller and audit pods running
- [ ] ConstraintTemplates created successfully
- [ ] Constraints enforce policies (block non-compliant resources)
- [ ] Compliant resources are allowed
- [ ] Mutations automatically modify resources
- [ ] Audit controller detects violations in existing resources
- [ ] Namespace exclusions working
- [ ] Dry-run mode tested
- [ ] Metrics available

## Troubleshooting

**Constraint not enforcing:**
- Check constraint status: `kubectl describe <constrainttype> <name>`
- Verify match criteria (kinds, namespaces)
- Check webhook: `kubectl get validatingwebhookconfigurations`
- Review logs: `kubectl logs -n gatekeeper-system -l control-plane=controller-manager`

**Template creation fails:**
- Validate Rego syntax using `opa test` locally
- Check for duplicate template names
- Review template status: `kubectl get constrainttemplates -o yaml`

**Audit not detecting violations:**
- Verify audit controller is running
- Check audit interval (default 60s)
- Ensure resources match constraint criteria
- Review audit logs: `kubectl logs -n gatekeeper-system -l control-plane=audit-controller`

**Mutations not applying:**
- Verify mutation resource exists: `kubectl get assign,assignmetadata -A`
- Check mutation logs in controller
- Ensure applyTo matches resource spec
- Mutations only apply to new resources, not existing ones

## Cleanup

```bash
# Delete constraints
kubectl delete constraints --all

# Delete constraint templates
kubectl delete constrainttemplates --all

# Delete mutations
kubectl delete assign,assignmetadata --all -A

# Uninstall Gatekeeper
kubectl delete -f https://raw.githubusercontent.com/open-policy-agent/gatekeeper/v3.15.0/deploy/gatekeeper.yaml

# Clean up test namespaces
kubectl delete ns compliant-ns staging-test test test-dryrun --ignore-not-found
```

## Key Takeaways

1. **ConstraintTemplate** defines policy logic in Rego
2. **Constraint** is an instance applying the template with parameters
3. **Rego language** provides powerful policy expression capabilities
4. **Admission controller** validates resources at creation time
5. **Audit controller** continuously scans existing resources
6. **Mutations** can automatically modify resources
7. **Dry-run mode** allows testing policies safely
8. **Data replication** enables policies that compare across resources
9. **Namespace exclusions** prevent system disruption
10. **Metrics** enable monitoring of policy enforcement

## Next Steps

- **[Lab 03: HashiCorp Vault](../lab-03-vault/)** - Secrets management
- Create library of reusable constraint templates
- Integrate with CI/CD for policy validation
- Implement GitOps for policy management

## Additional Resources

- [Gatekeeper Documentation](https://open-policy-agent.github.io/gatekeeper/)
- [Gatekeeper Library](https://github.com/open-policy-agent/gatekeeper-library)
- [Rego Playground](https://play.openpolicyagent.org/)
- [OPA Documentation](https://www.openpolicyagent.org/docs/latest/)
- [Constraint Template Examples](https://github.com/open-policy-agent/gatekeeper-library/tree/master/library)
