#!/bin/bash
# Master cleanup script for workshop components

set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common-functions.sh"

print_header "Kubernetes Enterprise Workshop - Cleanup"

# Check prerequisites
check_prerequisites kubectl helm || exit 1
check_kubectl_context || exit 1

# Confirm cleanup
echo ""
print_warning "This will DELETE all workshop components and data!"
echo "  - All Helm releases"
echo "  - All workshop namespaces and resources"
echo "  - All CRDs installed by workshop components"
echo "  - All PersistentVolumeClaims and data"
echo ""
print_error "THIS ACTION CANNOT BE UNDONE!"
echo ""

if ! confirm_action "Are you absolutely sure you want to proceed?"; then
    print_info "Cleanup cancelled"
    exit 0
fi

# Double confirmation for production-like environments
CLUSTER_CONTEXT=$(kubectl config current-context)
if ! is_kind_cluster && ! is_minikube_cluster; then
    echo ""
    print_error "Current cluster: $CLUSTER_CONTEXT"
    print_warning "This does not appear to be a local development cluster (kind/minikube)"
    
    if ! confirm_action "Are you REALLY sure you want to clean up this cluster?"; then
        print_info "Cleanup cancelled"
        exit 0
    fi
fi

# Uninstall Helm releases
print_header "Uninstalling Helm Releases"

uninstall_helm_release() {
    local release=$1
    local namespace=$2
    
    if helm list -n "$namespace" 2>/dev/null | grep -q "^$release"; then
        print_info "Uninstalling $release from $namespace..."
        helm uninstall "$release" -n "$namespace" || print_warning "Failed to uninstall $release"
        print_success "Uninstalled $release"
    fi
}

# Module 08: Advanced Topics
uninstall_helm_release "keda" "keda"

# Module 07: Disaster Recovery
uninstall_helm_release "velero" "velero"
uninstall_helm_release "minio" "velero"

# Module 06: GitOps
uninstall_helm_release "argocd" "argocd"

# Module 05: Service Mesh
if command_exists istioctl; then
    print_info "Uninstalling Istio..."
    istioctl uninstall --purge -y || print_warning "Failed to uninstall Istio"
fi

# Module 04: Observability
uninstall_helm_release "loki-stack" "loki-stack"
uninstall_helm_release "kube-prometheus-stack" "monitoring"

# Module 03: Security
uninstall_helm_release "gatekeeper" "gatekeeper-system"
uninstall_helm_release "vault" "vault"

# Module 02: Networking
uninstall_helm_release "cert-manager" "cert-manager"
uninstall_helm_release "ingress-nginx" "ingress-nginx"

# Delete namespaces
print_header "Deleting Namespaces"

delete_namespace() {
    local namespace=$1
    
    if kubectl get namespace "$namespace" &>/dev/null; then
        print_info "Deleting namespace $namespace..."
        kubectl delete namespace "$namespace" --timeout=60s || {
            print_warning "Namespace $namespace is stuck, forcing deletion..."
            kubectl patch namespace "$namespace" -p '{"metadata":{"finalizers":[]}}' --type=merge || true
        }
        print_success "Deleted $namespace"
    fi
}

WORKSHOP_NAMESPACES=(
    "sample-app"
    "keda"
    "velero"
    "minio"
    "argocd"
    "flux-system"
    "loki-stack"
    "monitoring"
    "gatekeeper-system"
    "vault"
    "cert-manager"
    "ingress-nginx"
    "istio-system"
    "bookinfo"
)

for ns in "${WORKSHOP_NAMESPACES[@]}"; do
    delete_namespace "$ns"
done

# Delete CRDs
print_header "Cleaning up CRDs"

if confirm_action "Delete all workshop CRDs? (This will remove custom resources)"; then
    print_info "Deleting Istio CRDs..."
    kubectl get crd -o name | grep '.istio.io' | xargs -r kubectl delete || true
    
    print_info "Deleting ArgoCD CRDs..."
    kubectl get crd -o name | grep '.argoproj.io' | xargs -r kubectl delete || true
    
    print_info "Deleting Flux CRDs..."
    kubectl get crd -o name | grep '.fluxcd.io' | xargs -r kubectl delete || true
    
    print_info "Deleting Prometheus CRDs..."
    kubectl get crd -o name | grep '.monitoring.coreos.com' | xargs -r kubectl delete || true
    
    print_info "Deleting Velero CRDs..."
    kubectl get crd -o name | grep '.velero.io' | xargs -r kubectl delete || true
    
    print_info "Deleting KEDA CRDs..."
    kubectl get crd -o name | grep '.keda.sh' | xargs -r kubectl delete || true
    
    print_info "Deleting Cert-Manager CRDs..."
    kubectl get crd -o name | grep '.cert-manager.io' | xargs -r kubectl delete || true
    
    print_info "Deleting Gatekeeper CRDs..."
    kubectl get crd -o name | grep 'gatekeeper.sh' | xargs -r kubectl delete || true
    
    print_success "CRDs cleaned up"
fi

# Delete remaining resources
print_header "Cleaning up Remaining Resources"

# Delete PVCs
if confirm_action "Delete all PersistentVolumeClaims? (This will delete all stored data)"; then
    print_info "Deleting all PVCs..."
    kubectl get pvc --all-namespaces -o json | \
        jq -r '.items[] | "\(.metadata.namespace) \(.metadata.name)"' | \
        while read -r ns name; do
            kubectl delete pvc "$name" -n "$ns" --timeout=30s || true
        done
    print_success "PVCs deleted"
fi

# Clean up VPA
print_info "Cleaning up VPA..."
if [ -d "$HOME/autoscaler" ]; then
    pushd "$HOME/autoscaler/vertical-pod-autoscaler" &>/dev/null
    ./hack/vpa-down.sh || true
    popd &>/dev/null
    rm -rf "$HOME/autoscaler"
fi

# Clean up MinIO client
if [ -f "/usr/local/bin/mc" ]; then
    if confirm_action "Remove MinIO client (mc)?"; then
        sudo rm -f /usr/local/bin/mc
        print_success "MinIO client removed"
    fi
fi

# Clean up Velero CLI
if [ -f "/usr/local/bin/velero" ]; then
    if confirm_action "Remove Velero CLI?"; then
        sudo rm -f /usr/local/bin/velero
        print_success "Velero CLI removed"
    fi
fi

# Clean up Istio
if [ -d "$HOME/istio-"* ]; then
    if confirm_action "Remove Istio installation directory?"; then
        rm -rf "$HOME"/istio-*
        print_success "Istio directory removed"
    fi
fi

# Summary
print_header "Cleanup Summary"

REMAINING_NAMESPACES=$(kubectl get namespaces -o name 2>/dev/null | grep -v "kube-\|default\|local-path-storage" | wc -l)
REMAINING_CRDS=$(kubectl get crds 2>/dev/null | wc -l)
REMAINING_PVCS=$(kubectl get pvc --all-namespaces 2>/dev/null | tail -n +2 | wc -l)

echo -e "${BLUE}Cleanup Results:${NC}"
echo -e "  Remaining workshop namespaces: $REMAINING_NAMESPACES"
echo -e "  Remaining CRDs: $REMAINING_CRDS"
echo -e "  Remaining PVCs: $REMAINING_PVCS"

if [ "$REMAINING_NAMESPACES" -eq 0 ] && [ "$REMAINING_CRDS" -eq 0 ]; then
    print_success "Cleanup complete! Cluster is clean."
else
    print_warning "Some resources may still exist. Run 'kubectl get all --all-namespaces' to verify."
fi

# Optional: Delete cluster
if is_kind_cluster || is_minikube_cluster; then
    echo ""
    if confirm_action "Do you want to delete the entire cluster?"; then
        if is_kind_cluster; then
            CLUSTER_NAME=$(kubectl config current-context | sed 's/kind-//')
            kind delete cluster --name "$CLUSTER_NAME"
            print_success "Kind cluster deleted"
        elif is_minikube_cluster; then
            minikube delete
            print_success "Minikube cluster deleted"
        fi
    fi
fi

print_success "Workshop cleanup complete!"
