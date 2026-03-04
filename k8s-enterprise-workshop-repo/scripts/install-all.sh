#!/bin/bash
# Master installation script for full workshop setup

set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common-functions.sh"

print_header "Kubernetes Enterprise Workshop - Full Setup"

# Check prerequisites
print_header "Checking Prerequisites"
check_prerequisites kubectl helm || exit 1
check_kubectl_context || exit 1

# Validate cluster
print_info "Validating cluster..."
if ! "$SCRIPT_DIR/validate-cluster.sh"; then
    print_error "Cluster validation failed"
    exit 1
fi

# Confirm installation
echo ""
print_warning "This will install ALL workshop components:"
echo "  - Foundation (metrics-server, RBAC, resources)"
echo "  - Networking (Calico, Ingress, cert-manager)"
echo "  - Security (Vault, OPA Gatekeeper)"
echo "  - Observability (Prometheus, Loki)"
echo "  - Service Mesh (Istio, Kiali)"
echo "  - GitOps (ArgoCD, Flux)"
echo "  - Disaster Recovery (Velero + MinIO)"
echo "  - Advanced (KEDA, VPA)"
echo ""

if ! confirm_action "Do you want to proceed with full installation?"; then
    print_info "Installation cancelled"
    exit 0
fi

# Module 01: Foundation
print_header "Module 01: Foundation"
if confirm_action "Install foundation components?" "y"; then
    "$SCRIPT_DIR/01-foundation/setup-cluster.sh" || print_error "Foundation setup failed"
    "$SCRIPT_DIR/01-foundation/setup-rbac.sh" || print_error "RBAC setup failed"
    "$SCRIPT_DIR/01-foundation/deploy-sample-app.sh" || print_error "Sample app deployment failed"
fi

# Module 02: Networking
print_header "Module 02: Networking"
if confirm_action "Install networking components?" "y"; then
    "$SCRIPT_DIR/02-networking/install-calico.sh" || print_error "Calico installation failed"
    "$SCRIPT_DIR/02-networking/install-ingress.sh" || print_error "Ingress installation failed"
    "$SCRIPT_DIR/02-networking/apply-network-policies.sh" || print_error "Network policies failed"
fi

# Module 03: Security
print_header "Module 03: Security"
if confirm_action "Install security components?" "y"; then
    "$SCRIPT_DIR/03-security/install-vault.sh" || print_error "Vault installation failed"
    "$SCRIPT_DIR/03-security/install-opa-gatekeeper.sh" || print_error "Gatekeeper installation failed"
fi

# Module 04: Observability
print_header "Module 04: Observability"
if confirm_action "Install observability components?" "y"; then
    "$SCRIPT_DIR/04-observability/install-prometheus.sh" || print_error "Prometheus installation failed"
    "$SCRIPT_DIR/04-observability/install-loki.sh" || print_error "Loki installation failed"
fi

# Module 05: Service Mesh
print_header "Module 05: Service Mesh"
if confirm_action "Install service mesh components?" "y"; then
    "$SCRIPT_DIR/05-service-mesh/install-istio.sh" || print_error "Istio installation failed"
    
    if confirm_action "Deploy Bookinfo demo application?"; then
        "$SCRIPT_DIR/05-service-mesh/deploy-bookinfo.sh" || print_error "Bookinfo deployment failed"
    fi
fi

# Module 06: GitOps
print_header "Module 06: GitOps"
if confirm_action "Install GitOps components?" "y"; then
    "$SCRIPT_DIR/06-gitops/install-argocd.sh" || print_error "ArgoCD installation failed"
    
    if confirm_action "Also install Flux?"; then
        "$SCRIPT_DIR/06-gitops/install-flux.sh" || print_error "Flux installation failed"
    fi
fi

# Module 07: Disaster Recovery
print_header "Module 07: Disaster Recovery"
if confirm_action "Install disaster recovery components?" "y"; then
    if confirm_action "Use MinIO (in-cluster) instead of AWS S3?" "y"; then
        "$SCRIPT_DIR/07-disaster-recovery/setup-minio-backup.sh" || print_error "MinIO setup failed"
    else
        "$SCRIPT_DIR/07-disaster-recovery/install-velero.sh" || print_error "Velero installation failed"
    fi
fi

# Module 08: Advanced Topics
print_header "Module 08: Advanced Topics"
if confirm_action "Install advanced components?" "y"; then
    "$SCRIPT_DIR/08-advanced-topics/install-keda.sh" || print_error "KEDA installation failed"
    "$SCRIPT_DIR/08-advanced-topics/install-vpa.sh" || print_error "VPA installation failed"
fi

# Final summary
print_header "Installation Summary"

echo -e "${BLUE}Installed Components:${NC}"

# Check what's running
check_ns_pods() {
    local ns=$1
    local name=$2
    
    if kubectl get namespace "$ns" &>/dev/null; then
        local pod_count=$(kubectl get pods -n "$ns" --no-headers 2>/dev/null | grep -c "Running" || echo 0)
        if [ "$pod_count" -gt 0 ]; then
            print_success "$name: $pod_count pods running"
        else
            print_warning "$name: namespace exists but no running pods"
        fi
    fi
}

check_ns_pods "sample-app" "Sample Application"
check_ns_pods "ingress-nginx" "Ingress Controller"
check_ns_pods "cert-manager" "Cert Manager"
check_ns_pods "vault" "Vault"
check_ns_pods "gatekeeper-system" "OPA Gatekeeper"
check_ns_pods "monitoring" "Prometheus Stack"
check_ns_pods "loki-stack" "Loki"
check_ns_pods "istio-system" "Istio"
check_ns_pods "argocd" "ArgoCD"
check_ns_pods "flux-system" "Flux"
check_ns_pods "velero" "Velero"
check_ns_pods "keda" "KEDA"
check_ns_pods "kube-system" "VPA"

print_header "Next Steps"
echo "1. Access Grafana:"
echo "   kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80"
echo "   Username: admin, Password: admin"
echo ""
echo "2. Access ArgoCD:"
echo "   kubectl port-forward -n argocd svc/argocd-server 8080:443"
echo "   Username: admin"
echo "   Password: \$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"
echo ""
echo "3. Access Kiali (Istio):"
echo "   kubectl port-forward -n istio-system svc/kiali 20001:20001"
echo ""
echo "4. Access Vault:"
echo "   kubectl port-forward -n vault svc/vault 8200:8200"
echo ""
echo "5. Run validation:"
echo "   $SCRIPT_DIR/validate-cluster.sh"
echo ""

print_success "Workshop setup complete!"
