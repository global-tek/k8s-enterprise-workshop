# Workshop Scripts

This directory contains shell scripts to automate installation, deployment, configuration, and testing of all workshop components. All scripts are designed to be idempotent, include error handling, and provide clear feedback.

## Directory Structure

```
scripts/
├── common-functions.sh         # Shared utility functions
├── validate-cluster.sh         # Cluster validation and health check
├── install-all.sh              # Master installation script
├── cleanup-all.sh              # Master cleanup script
├── 01-foundation/              # Foundation setup scripts
├── 02-networking/              # Networking component scripts
├── 03-security/                # Security tool scripts
├── 04-observability/           # Monitoring and logging scripts
├── 05-service-mesh/            # Service mesh scripts
├── 06-gitops/                  # GitOps platform scripts
├── 07-disaster-recovery/       # Backup and restore scripts
└── 08-advanced-topics/         # Advanced feature scripts
```

## Quick Start

### Prerequisites

Most scripts require these tools installed:
- `kubectl` - Kubernetes CLI
- `helm` - Kubernetes package manager (v3+)
- `jq` - JSON processor
- `curl` - HTTP client

Module-specific tools are automatically downloaded by their respective scripts.

### Full Workshop Setup

```bash
# Validate your cluster first
./scripts/validate-cluster.sh

# Install all components (interactive)
./scripts/install-all.sh

# Or install specific modules
./scripts/01-foundation/setup-cluster.sh
./scripts/04-observability/install-prometheus.sh
```

### Cleanup

```bash
# Remove all workshop components
./scripts/cleanup-all.sh

# Or clean up specific components
helm uninstall prometheus -n monitoring
kubectl delete namespace monitoring
```

## Common Functions Library

### Usage

All scripts can source the common functions library:

```bash
#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common-functions.sh"

# Now you can use the functions
check_prerequisites kubectl helm
check_kubectl_context
print_success "Script started!"
```

### Available Functions

**Output Functions:**
- `print_success "message"` - Green checkmark with message
- `print_error "message"` - Red X with message
- `print_warning "message"` - Yellow warning with message
- `print_info "message"` - Blue info with message
- `print_header "message"` - Section header with separators

**Prerequisite Checks:**
- `command_exists "command"` - Check if command is available
- `check_prerequisites cmd1 cmd2 ...` - Verify required commands
- `check_kubectl_context` - Verify cluster connectivity

**Kubernetes Helpers:**
- `wait_for_deployment namespace deployment [timeout]` - Wait for deployment ready
- `wait_for_pods namespace label-selector [timeout]` - Wait for pods ready
- `wait_for_namespace namespace [timeout]` - Wait for namespace to exist
- `ensure_namespace namespace` - Create namespace if missing
- `wait_for_crd crd-name [timeout]` - Wait for CRD to be established
- `get_service_endpoint namespace service [timeout]` - Get LoadBalancer IP/hostname
- `get_pod_name namespace label-selector` - Get pod name by label

**Helm Helpers:**
- `helm_release_exists release namespace` - Check if Helm release exists

**Cluster Detection:**
- `is_kind_cluster` - Returns true if running on kind
- `is_minikube_cluster` - Returns true if running on minikube

**User Interaction:**
- `confirm_action "message" [default]` - Prompt for yes/no confirmation

**Utilities:**
- `download_file url output [retries]` - Download with retry
- `apply_yaml_url url [retries]` - Apply YAML from URL with retry
- `show_resource_usage namespace` - Display resource consumption

## Module Scripts

### Module 01: Foundation

**setup-cluster.sh**
- Creates multi-node kind cluster
- Installs metrics-server
- Patches for kind compatibility

**setup-rbac.sh**
- Applies RBAC examples
- Creates service account tokens
- Tests permissions

**deploy-sample-app.sh**
- Deploys sample nginx application
- Creates required resources
- Provides access instructions

**test-rbac.sh**
- Automated RBAC permission testing
- Validates service account capabilities

### Module 02: Networking

**install-calico.sh**
- Installs Calico CNI
- Configures operator and custom resources
- Enables network policy support

**install-ingress.sh**
- Installs nginx-ingress controller
- Installs cert-manager
- Creates Let's Encrypt ClusterIssuers

**apply-network-policies.sh**
- Checks CNI compatibility
- Applies network policies
- Provides testing guidance

**test-network-policies.sh**
- Deploys test pods
- Tests connectivity between tiers
- Validates policy enforcement

### Module 03: Security

**install-vault.sh**
- Installs HashiCorp Vault in dev mode
- Configures Kubernetes auth
- Creates sample policies and secrets

**install-opa-gatekeeper.sh**
- Installs OPA Gatekeeper
- Creates constraint templates
- Applies example constraints

**install-gatekeeper.sh**
- Simplified Gatekeeper installation
- Basic constraint configuration

### Module 04: Observability

**install-prometheus.sh**
- Installs kube-prometheus-stack
- Configures Grafana
- Applies custom PrometheusRules
- Provides access URLs

**install-loki.sh**
- Installs Loki stack with Promtail
- Configures Grafana datasource
- Enables log aggregation

### Module 05: Service Mesh

**install-istio.sh**
- Downloads and installs istioctl
- Installs Istio with demo profile
- Enables sidecar injection
- Installs Kiali and Jaeger

**deploy-bookinfo.sh**
- Deploys Istio BookInfo sample app
- Creates Gateway and VirtualService
- Configures DestinationRules

### Module 06: GitOps

**install-argocd.sh**
- Installs ArgoCD
- Retrieves initial admin password
- Provides UI and CLI access

**install-flux.sh**
- Installs Flux CLI
- Performs prerequisite checks
- Supports GitHub bootstrap or standalone

### Module 07: Disaster Recovery

**install-velero.sh**
- Installs Velero with AWS backend
- Creates S3 bucket
- Configures backup locations

**setup-minio-backup.sh**
- Deploys MinIO in-cluster
- Installs MinIO client
- Configures Velero with MinIO

**backup-cluster.sh**
- Creates Velero backups
- Supports full cluster or namespace backups
- Provides verification commands

### Module 08: Advanced Topics

**install-keda.sh**
- Installs KEDA for event-driven autoscaling
- Waits for operator readiness

**install-vpa.sh**
- Clones autoscaler repository
- Installs VPA components
- Provides cleanup instructions

## Script Conventions

### Error Handling

All scripts use strict bash mode:
```bash
set -euo pipefail
```

- `-e`: Exit on error
- `-u`: Exit on undefined variable
- `-o pipefail`: Fail on pipe errors

### Exit Codes

- `0`: Success
- `1`: General error
- `2`: Prerequisite missing
- `3`: User cancelled

### Color Coding

- 🟢 **Green**: Success messages
- 🔴 **Red**: Error messages
- 🟡 **Yellow**: Warning messages
- 🔵 **Blue**: Informational messages

### Consistent Output

Every script follows this pattern:
1. Print header with script purpose
2. Check prerequisites
3. Verify cluster connectivity
4. Perform main operations with progress updates
5. Wait for resources to be ready
6. Print success message with next steps

## Usage Examples

### Basic Installation

```bash
# Install Prometheus stack
cd scripts/04-observability
./install-prometheus.sh

# Install Istio
cd scripts/05-service-mesh
./install-istio.sh

# Deploy sample app
cd scripts/01-foundation
./deploy-sample-app.sh
```

### With Common Functions

```bash
# From your custom script
source scripts/common-functions.sh

check_prerequisites kubectl helm jq
check_kubectl_context

ensure_namespace "my-app"
kubectl apply -f my-app.yaml

wait_for_deployment "my-app" "my-deployment" 300
print_success "Deployment ready!"
```

### Validation and Testing

```bash
# Validate cluster health
./scripts/validate-cluster.sh

# Test network policies
cd scripts/02-networking
./test-network-policies.sh

# Test RBAC permissions
cd scripts/01-foundation
./test-rbac.sh
```

### Complete Workshop Flow

```bash
# 1. Create cluster (kind)
cd scripts/01-foundation
./setup-cluster.sh

# 2. Validate cluster
cd ../..
./scripts/validate-cluster.sh

# 3. Install core components
./scripts/install-all.sh

# 4. Verify installations
kubectl get pods --all-namespaces

# 5. Access services
# Grafana
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80

# ArgoCD
kubectl port-forward -n argocd svc/argocd-server 8080:443

# Kiali
kubectl port-forward -n istio-system svc/kiali 20001:20001
```

## Troubleshooting

### Script Fails with "command not found"

Check prerequisites:
```bash
./scripts/validate-cluster.sh
```

Install missing tools:
- macOS: `brew install kubectl helm jq`
- Ubuntu: `apt-get install kubectl jq && snap install helm --classic`

### Script Hangs on "Waiting for..."

Check resource status:
```bash
kubectl get pods --all-namespaces
kubectl get events --sort-by='.lastTimestamp'
```

Increase timeout or check cluster resources:
```bash
kubectl top nodes
kubectl describe node <node-name>
```

### Permission Denied

Make scripts executable:
```bash
chmod +x scripts/**/*.sh
```

### Cleanup Stuck

If namespace won't delete:
```bash
# Force remove finalizers
kubectl patch namespace <namespace> -p '{"metadata":{"finalizers":[]}}' --type=merge

# Or use cleanup script
./scripts/cleanup-all.sh
```

### Kind Cluster Issues

```bash
# Check Docker
docker ps

# Recreate cluster
kind delete cluster --name workshop
./scripts/01-foundation/setup-cluster.sh
```

## Advanced Usage

### Custom Installations

Modify scripts for your environment:
```bash
# Edit values before installation
vim scripts/04-observability/install-prometheus.sh

# Change retention, storage, replicas, etc.
```

### Integration with CI/CD

```bash
#!/bin/bash
# Example CI/CD pipeline

set -euo pipefail

# Setup
./scripts/01-foundation/setup-cluster.sh

# Install prerequisites
./scripts/04-observability/install-prometheus.sh
./scripts/02-networking/install-ingress.sh

# Deploy application
kubectl apply -f ./app/

# Wait for deployment
kubectl wait --for=condition=available --timeout=300s deployment/my-app

# Run tests
kubectl run test-pod --image=curlimages/curl --rm -it -- curl http://my-app
```

### Developing New Scripts

Template for new scripts:
```bash
#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../common-functions.sh"

print_header "My New Component Installation"

# Check prerequisites
check_prerequisites kubectl helm || exit 1
check_kubectl_context || exit 1

# Ensure namespace
ensure_namespace "my-component"

# Install with Helm
print_info "Installing my-component..."
helm install my-component my-repo/my-component \
    --namespace my-component \
    --set key=value

# Wait for ready
wait_for_deployment "my-component" "my-component" 300

print_success "Installation complete!"

# Next steps
print_header "Next Steps"
echo "Access the UI:"
echo "  kubectl port-forward -n my-component svc/my-component 8080:80"
```

## Best Practices

1. **Always validate first**: Run `validate-cluster.sh` before installations
2. **Read script output**: Scripts provide important information and next steps
3. **Check prerequisites**: Ensure required tools are installed
4. **Use cleanup scripts**: Clean up properly when done
5. **Review before running**: Understand what each script does
6. **Start small**: Install components individually before using `install-all.sh`
7. **Check logs**: If something fails, check pod logs and events
8. **Save credentials**: Scripts often output passwords and tokens - save them
9. **Port-forward for access**: Most UIs require port-forwarding to access
10. **Use namespaces**: Keep components isolated in their own namespaces

## Contributing

When creating new scripts:

1. Use `common-functions.sh` for consistency
2. Follow the error handling pattern (`set -euo pipefail`)
3. Add colored output for better UX
4. Include prerequisite checks
5. Wait for resources to be ready
6. Provide clear next steps
7. Test on clean cluster
8. Update this README
9. Make scripts idempotent (safe to run multiple times)
10. Add cleanup instructions

## References

- [Bash Best Practices](https://github.com/bahamas10/bash-style-guide)
- [Kubernetes kubectl](https://kubernetes.io/docs/reference/kubectl/)
- [Helm Documentation](https://helm.sh/docs/)
- Workshop resources in `resources/` directory
- Workshop labs in `labs/` directory
- Workshop documentation in `docs/` directory
