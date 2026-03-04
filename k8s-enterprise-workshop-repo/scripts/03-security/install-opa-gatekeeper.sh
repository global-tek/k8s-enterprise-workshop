#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Installing OPA Gatekeeper ===${NC}"

# Install Gatekeeper
echo -e "\n${YELLOW}Installing Gatekeeper via Helm...${NC}"
helm repo add gatekeeper https://open-policy-agent.github.io/gatekeeper/charts
helm repo update

helm upgrade --install gatekeeper gatekeeper/gatekeeper \
  --namespace gatekeeper-system \
  --create-namespace \
  --set replicas=3 \
  --set auditInterval=60 \
  --wait

# Wait for Gatekeeper to be ready
echo -e "\n${YELLOW}Waiting for Gatekeeper to be ready...${NC}"
kubectl wait --for=condition=ready pod -l control-plane=controller-manager -n gatekeeper-system --timeout=120s

# Create a constraint template
echo -e "\n${YELLOW}Creating constraint template for required labels...${NC}"
kubectl apply -f - <<EOF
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
EOF

# Wait for template to be created
sleep 5

# Create a constraint
echo -e "\n${YELLOW}Creating constraint requiring team and environment labels...${NC}"
kubectl apply -f - <<EOF
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: require-team-env-labels
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Namespace"]
  parameters:
    labels: ["team", "environment"]
EOF

# Create another template for container limits
echo -e "\n${YELLOW}Creating template for container resource limits...${NC}"
kubectl apply -f - <<EOF
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8scontainerlimits
spec:
  crd:
    spec:
      names:
        kind: K8sContainerLimits
  targets:
    - target: admission.k8s.gatekeeper.sh
      rego: |
        package k8scontainerlimits

        violation[{"msg": msg}] {
          container := input.review.object.spec.containers[_]
          not container.resources.limits
          msg := sprintf("Container %v does not have resource limits", [container.name])
        }
EOF

sleep 5

kubectl apply -f - <<EOF
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sContainerLimits
metadata:
  name: container-must-have-limits
spec:
  match:
    kinds:
      - apiGroups: ["apps"]
        kinds: ["Deployment", "StatefulSet", "DaemonSet"]
EOF

# Show Gatekeeper status
echo -e "\n${GREEN}=== Gatekeeper Status ===${NC}"
kubectl get pods -n gatekeeper-system

echo -e "\n${GREEN}=== Constraint Templates ===${NC}"
kubectl get constrainttemplates

echo -e "\n${GREEN}=== Constraints ===${NC}"
kubectl get constraints

echo -e "\n${GREEN}✓ OPA Gatekeeper installed!${NC}"

echo -e "\n${YELLOW}Testing Gatekeeper:${NC}"
echo "Try creating a namespace without required labels (should fail):"
echo "  kubectl create namespace test-ns"
echo ""
echo "Create with required labels (should succeed):"
echo "  kubectl create namespace test-ns --labels=team=platform,environment=dev"
