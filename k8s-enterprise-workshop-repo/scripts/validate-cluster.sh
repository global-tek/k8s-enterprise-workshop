#!/bin/bash
# Validate cluster prerequisites for workshop

set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common-functions.sh"

print_header "Kubernetes Cluster Validation"

# Check kubectl
if ! check_prerequisites kubectl; then
    print_error "kubectl is not installed"
    exit 1
fi

# Check cluster connectivity
if ! check_kubectl_context; then
    exit 1
fi

# Get cluster info
CLUSTER_VERSION=$(kubectl version --short 2>/dev/null | grep "Server Version" | awk '{print $3}')
CLUSTER_CONTEXT=$(kubectl config current-context)
NODE_COUNT=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)

print_info "Cluster Context: $CLUSTER_CONTEXT"
print_info "Kubernetes Version: $CLUSTER_VERSION"
print_info "Node Count: $NODE_COUNT"

# Check nodes
print_header "Checking Nodes"
kubectl get nodes

READY_NODES=$(kubectl get nodes --no-headers 2>/dev/null | grep -c " Ready" || echo 0)
if [ "$READY_NODES" -eq "$NODE_COUNT" ]; then
    print_success "All $NODE_COUNT nodes are Ready"
else
    print_error "Only $READY_NODES of $NODE_COUNT nodes are Ready"
fi

# Check node resources
print_header "Node Resources"
kubectl top nodes 2>/dev/null || print_warning "Metrics not available - consider installing metrics-server"

# Check for common components
print_header "Checking Common Components"

check_component() {
    local namespace=$1
    local component=$2
    local label=$3
    
    if kubectl get pods -n "$namespace" -l "$label" --no-headers 2>/dev/null | grep -q "Running"; then
        print_success "$component is running"
        return 0
    else
        print_warning "$component is not running"
        return 1
    fi
}

# Check for common namespaces and components
check_component "kube-system" "CoreDNS" "k8s-app=kube-dns" || true
check_component "kube-system" "Metrics Server" "k8s-app=metrics-server" || true

# Check for CNI
print_header "Checking CNI"
if kubectl get pods -n kube-system -l k8s-app=calico-node --no-headers 2>/dev/null | grep -q "Running"; then
    print_success "Calico CNI detected"
    CNI="Calico"
elif kubectl get pods -n kube-system -l k8s-app=cilium --no-headers 2>/dev/null | grep -q "Running"; then
    print_success "Cilium CNI detected"
    CNI="Cilium"
elif kubectl get pods -n kube-system -l name=weave-net --no-headers 2>/dev/null | grep -q "Running"; then
    print_success "Weave Net CNI detected"
    CNI="Weave"
else
    print_warning "CNI not detected or unknown"
    CNI="Unknown"
fi

# Check for storage classes
print_header "Checking Storage Classes"
STORAGE_CLASSES=$(kubectl get storageclass --no-headers 2>/dev/null | wc -l)
if [ "$STORAGE_CLASSES" -gt 0 ]; then
    print_success "Found $STORAGE_CLASSES storage class(es)"
    kubectl get storageclass
    
    DEFAULT_SC=$(kubectl get storageclass -o json 2>/dev/null | \
        jq -r '.items[] | select(.metadata.annotations["storageclass.kubernetes.io/is-default-class"]=="true") | .metadata.name' | head -n1)
    
    if [ -n "$DEFAULT_SC" ]; then
        print_success "Default storage class: $DEFAULT_SC"
    else
        print_warning "No default storage class found"
    fi
else
    print_error "No storage classes found"
fi

# Check RBAC
print_header "Checking RBAC"
if kubectl auth can-i create deployments --all-namespaces 2>/dev/null; then
    print_success "You have admin privileges"
else
    print_warning "You may not have full admin privileges"
fi

# Check for workshop namespaces
print_header "Checking Workshop Namespaces"
WORKSHOP_NAMESPACES=(
    "sample-app"
    "monitoring"
    "istio-system"
    "argocd"
    "flux-system"
    "velero"
)

for ns in "${WORKSHOP_NAMESPACES[@]}"; do
    if kubectl get namespace "$ns" &>/dev/null; then
        POD_COUNT=$(kubectl get pods -n "$ns" --no-headers 2>/dev/null | wc -l)
        print_info "Namespace $ns exists ($POD_COUNT pods)"
    fi
done

# Check for common CRDs
print_header "Checking Installed CRDs"
CRD_COUNT=$(kubectl get crds --no-headers 2>/dev/null | wc -l)
print_info "Total CRDs installed: $CRD_COUNT"

check_crd() {
    local crd=$1
    local component=$2
    
    if kubectl get crd "$crd" &>/dev/null; then
        print_success "$component CRDs found"
        return 0
    else
        return 1
    fi
}

check_crd "servicemonitors.monitoring.coreos.com" "Prometheus Operator" || true
check_crd "virtualservices.networking.istio.io" "Istio" || true
check_crd "applications.argoproj.io" "ArgoCD" || true
check_crd "kustomizations.kustomize.toolkit.fluxcd.io" "Flux" || true
check_crd "backups.velero.io" "Velero" || true
check_crd "scaledobjects.keda.sh" "KEDA" || true

# Summary
print_header "Validation Summary"
echo -e "${BLUE}Cluster:${NC} $CLUSTER_CONTEXT"
echo -e "${BLUE}Version:${NC} $CLUSTER_VERSION"
echo -e "${BLUE}Nodes:${NC} $READY_NODES/$NODE_COUNT Ready"
echo -e "${BLUE}CNI:${NC} $CNI"
echo -e "${BLUE}Storage Classes:${NC} $STORAGE_CLASSES"
echo -e "${BLUE}CRDs:${NC} $CRD_COUNT"

print_success "Cluster validation complete!"

# Check for specific cluster types
if is_kind_cluster; then
    print_info "Running on kind cluster - some features may require specific configuration"
elif is_minikube_cluster; then
    print_info "Running on minikube cluster - some features may require specific configuration"
fi

echo ""
print_info "Run individual installation scripts from the scripts/ directory to set up workshop components"
