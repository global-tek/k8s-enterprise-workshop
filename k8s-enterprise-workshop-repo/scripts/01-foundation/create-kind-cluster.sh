#!/bin/bash

# KinD Cluster Creation Script for Enterprise Kubernetes Workshop
# This script creates production-like Kubernetes clusters for learning

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Default values
CLUSTER_NAME="${1:-enterprise}"
CLUSTER_TYPE="${2:-standard}"  # standard, ha, or minimal
INSTALL_ADDONS="${INSTALL_ADDONS:-yes}"

# Utility functions
log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_success() { echo -e "${GREEN}[✓]${NC} $1"; }

show_usage() {
    cat <<EOF
Usage: $0 [CLUSTER_NAME] [CLUSTER_TYPE]

Create a Kubernetes cluster using KinD with various configurations.

Arguments:
    CLUSTER_NAME    Name of the cluster (default: enterprise)
    CLUSTER_TYPE    Type of cluster: minimal, standard, ha (default: standard)

Cluster Types:
    minimal    - 1 control plane, 1 worker (for resource-constrained environments)
    standard   - 1 control plane, 3 workers (recommended for most labs)
    ha         - 3 control planes, 3 workers (for HA and production simulations)

Environment Variables:
    INSTALL_ADDONS  Install common addons (metrics-server, etc.) (default: yes)

Examples:
    $0                          # Create 'enterprise' cluster with standard config
    $0 my-cluster ha            # Create HA cluster named 'my-cluster'
    $0 dev minimal              # Create minimal cluster for dev
    INSTALL_ADDONS=no $0 test   # Create cluster without addons

EOF
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."
    
    local missing=0
    
    for cmd in docker kubectl kind; do
        if ! command -v "$cmd" &> /dev/null; then
            log_error "$cmd is not installed"
            ((missing++))
        fi
    done
    
    if [ $missing -gt 0 ]; then
        log_error "Missing $missing prerequisite(s). Run ./scripts/install-prerequisites.sh"
        exit 1
    fi
    
    # Check Docker is running
    if ! docker ps &> /dev/null; then
        log_error "Docker is not running. Please start Docker Desktop or Docker daemon"
        exit 1
    fi
    
    log_success "All prerequisites met"
}

# Check if cluster already exists
check_cluster_exists() {
    if kind get clusters 2>/dev/null | grep -q "^${CLUSTER_NAME}$"; then
        log_warn "Cluster '${CLUSTER_NAME}' already exists!"
        echo -n "Delete and recreate? (y/N): "
        read -r response
        if [[ "$response" =~ ^[Yy]$ ]]; then
            log_info "Deleting existing cluster..."
            kind delete cluster --name "${CLUSTER_NAME}"
        else
            log_info "Keeping existing cluster. Exiting."
            exit 0
        fi
    fi
}

# Generate cluster configuration
generate_config() {
    local type=$1
    local config_file="/tmp/kind-${CLUSTER_NAME}.yaml"
    
    log_info "Generating ${type} cluster configuration..." >&2
    
    case $type in
        minimal)
            cat > "$config_file" <<'EOF'
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: CLUSTER_NAME
nodes:
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: ClusterConfiguration
    apiServer:
      extraArgs:
        enable-admission-plugins: NodeRestriction,LimitRanger,ResourceQuota
- role: worker
  labels:
    workload-type: general
networking:
  podSubnet: "10.244.0.0/16"
  serviceSubnet: "10.96.0.0/12"
EOF
            ;;
            
        standard)
            cat > "$config_file" <<'EOF'
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: CLUSTER_NAME
nodes:
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: ClusterConfiguration
    apiServer:
      extraArgs:
        enable-admission-plugins: NodeRestriction,LimitRanger,ResourceQuota
        audit-log-path: /var/log/kubernetes/audit.log
        audit-log-maxage: "30"
        audit-log-maxbackup: "3"
        audit-log-maxsize: "100"
  extraMounts:
  - hostPath: /tmp/kind-audit-logs
    containerPath: /var/log/kubernetes
    
- role: worker
  labels:
    workload-type: general
    zone: zone-a
    
- role: worker
  labels:
    workload-type: general
    zone: zone-b
    
- role: worker
  labels:
    workload-type: general
    zone: zone-c
    
networking:
  podSubnet: "10.244.0.0/16"
  serviceSubnet: "10.96.0.0/12"
EOF
            ;;
            
        ha)
            cat > "$config_file" <<'EOF'
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: CLUSTER_NAME
nodes:
# Control plane nodes
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: ClusterConfiguration
    etcd:
      local:
        dataDir: /var/lib/etcd
        extraArgs:
          quota-backend-bytes: "8589934592"
          auto-compaction-retention: "8"
    apiServer:
      extraArgs:
        enable-admission-plugins: NodeRestriction,LimitRanger,ResourceQuota
        audit-log-path: /var/log/kubernetes/audit.log
        audit-log-maxage: "30"
        audit-log-maxbackup: "3"
        audit-log-maxsize: "100"
  extraMounts:
  - hostPath: /tmp/kind-audit-logs
    containerPath: /var/log/kubernetes
    
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: ClusterConfiguration
    etcd:
      local:
        extraArgs:
          quota-backend-bytes: "8589934592"
          auto-compaction-retention: "8"
          
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: ClusterConfiguration
    etcd:
      local:
        extraArgs:
          quota-backend-bytes: "8589934592"
          auto-compaction-retention: "8"

# Worker nodes
- role: worker
  labels:
    workload-type: general
    zone: zone-a
    
- role: worker
  labels:
    workload-type: general
    zone: zone-b
    
- role: worker
  labels:
    workload-type: general
    zone: zone-c
    
networking:
  podSubnet: "10.244.0.0/16"
  serviceSubnet: "10.96.0.0/12"
  
kubeadmConfigPatches:
- |
  kind: ClusterConfiguration
  controllerManager:
    extraArgs:
      node-monitor-period: "2s"
      node-monitor-grace-period: "16s"
      pod-eviction-timeout: "30s"
EOF
            ;;
            
        *)
            log_error "Unknown cluster type: $type"
            exit 1
            ;;
    esac
    
    # Replace cluster name in config
    sed -i.bak "s/CLUSTER_NAME/${CLUSTER_NAME}/" "$config_file"
    rm -f "${config_file}.bak"
    
    echo "$config_file"
}

# Create the cluster
create_cluster() {
    local config_file=$1
    
    log_info "Creating ${CLUSTER_TYPE} cluster '${CLUSTER_NAME}'..."
    log_info "This may take several minutes..."
    
    if kind create cluster --config "$config_file" --wait 300s; then
        log_success "Cluster created successfully!"
    else
        log_error "Failed to create cluster"
        exit 1
    fi
    
    # Set kubectl context
    kubectl cluster-info --context "kind-${CLUSTER_NAME}"
}

# Install add-ons
install_addons() {
    if [[ "$INSTALL_ADDONS" != "yes" ]]; then
        log_info "Skipping addon installation (INSTALL_ADDONS=${INSTALL_ADDONS})"
        return 0
    fi
    
    log_info "Installing essential add-ons..."
    
    # Install metrics-server
    log_info "Installing metrics-server..."
    kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
    
    # Patch for insecure TLS (KinD requirement)
    kubectl patch deployment metrics-server -n kube-system --type='json' \
      -p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--kubelet-insecure-tls"}]'
    
    log_info "Waiting for metrics-server to be ready..."
    kubectl wait --for=condition=available --timeout=300s deployment/metrics-server -n kube-system || {
        log_warn "metrics-server took longer than expected to become ready"
    }
    
    # Create common namespaces
    log_info "Creating common namespaces..."
    for ns in dev staging prod monitoring; do
        kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -
    done
    
    log_success "Add-ons installed successfully"
}

# Display cluster information
show_cluster_info() {
    echo ""
    echo -e "${BLUE}═══════════════════════════════════════════════════${NC}"
    log_success "Cluster '${CLUSTER_NAME}' is ready!"
    echo -e "${BLUE}═══════════════════════════════════════════════════${NC}" 
    echo ""
    
    log_info "Cluster Information:"
    echo ""
    kubectl cluster-info --context "kind-${CLUSTER_NAME}"
    echo ""
    
    log_info "Nodes:"
    kubectl get nodes -o wide
    echo ""
    
    if [[ "$INSTALL_ADDONS" == "yes" ]]; then
        log_info "Namespaces:"
        kubectl get namespaces
        echo ""
        
        log_info "System Pods:"
        kubectl get pods -n kube-system
        echo ""
    fi
    
    log_info "Next Steps:"
    echo "  1. Set your kubectl context:"
    echo "     export KUBECONFIG=\$(kind get kubeconfig --name=${CLUSTER_NAME})"
    echo ""
    echo "  2. Or use context directly:"
    echo "     kubectl --context kind-${CLUSTER_NAME} get nodes"
    echo ""
    echo "  3. Start with Module 01:"
    echo "     cd modules/01-foundation && cat README.md"
    echo ""
    echo "  4. To delete this cluster later:"
    echo "     kind delete cluster --name ${CLUSTER_NAME}"
    echo ""
}

# Main function
main() {
    # Handle help flag
    if [[ "${1:-}" == "-h" ]] || [[ "${1:-}" == "--help" ]]; then
        show_usage
        exit 0
    fi
    
    # Validate cluster type
    if [[ ! "$CLUSTER_TYPE" =~ ^(minimal|standard|ha)$ ]]; then
        log_error "Invalid cluster type: $CLUSTER_TYPE"
        show_usage
        exit 1
    fi
    
    echo -e "${BLUE}"
    cat <<'EOF'
╔═══════════════════════════════════════════════════════╗
║   Enterprise Kubernetes Workshop                     ║
║   KinD Cluster Creator                               ║
╚═══════════════════════════════════════════════════════╝
EOF
    echo -e "${NC}"
    
    check_prerequisites
    check_cluster_exists
    
    local config_file
    config_file=$(generate_config "$CLUSTER_TYPE")
    
    create_cluster "$config_file"
    install_addons
    show_cluster_info
    
    # Cleanup temp config
    rm -f "$config_file"
    
    log_success "All done! Happy learning! 🚀"
}

# Execute main function
main "$@"
