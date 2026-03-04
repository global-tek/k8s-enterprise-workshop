#!/bin/bash
set -euo pipefail

# Install OPA Gatekeeper
echo "Installing OPA Gatekeeper..."

helm repo add gatekeeper https://open-policy-agent.github.io/gatekeeper/charts
helm repo update

helm install gatekeeper gatekeeper/gatekeeper \
  --namespace gatekeeper-system \
  --create-namespace \
  --set replicas=3 \
  --set auditInterval=60

echo "Waiting for Gatekeeper to be ready..."
kubectl wait --for=condition=Available deployment/gatekeeper-audit -n gatekeeper-system --timeout=300s
kubectl wait --for=condition=Available deployment/gatekeeper-controller-manager -n gatekeeper-system --timeout=300s

# Create sample constraint template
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
EOF

# Create constraint
cat <<EOF | kubectl apply -f -
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: require-app-label
spec:
  match:
    kinds:
      - apiGroups: ["apps"]
        kinds: ["Deployment"]
  parameters:
    labels: ["app", "owner"]
EOF

echo ""
echo "OPA Gatekeeper installed successfully!"
echo "Testing constraint:"
echo ""
echo "This should fail (missing labels):"
echo "  kubectl run test --image=nginx"
echo ""
echo "This should succeed:"
echo "  kubectl create deployment test --image=nginx --dry-run=client -o yaml | \\"
echo "    kubectl label -f - app=test owner=platform --local --dry-run=client -o yaml | \\"
echo "    kubectl apply -f -"
