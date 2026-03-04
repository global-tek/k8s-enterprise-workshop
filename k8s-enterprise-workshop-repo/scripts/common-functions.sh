#!/bin/bash
# Common functions for workshop scripts
# Source this file in your scripts with: source "$(dirname "$0")/../common-functions.sh"

# Color definitions
export RED='\033[0;31m'
export GREEN='\033[0;32m'
export YELLOW='\033[1;33m'
export BLUE='\033[0;34m'
export NC='\033[0m' # No Color

# Print functions
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

print_header() {
    echo -e "\n${BLUE}================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================${NC}\n"
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check prerequisite commands
check_prerequisites() {
    local required_commands=("$@")
    local missing_commands=()
    
    for cmd in "${required_commands[@]}"; do
        if ! command_exists "$cmd"; then
            missing_commands+=("$cmd")
        fi
    done
    
    if [ ${#missing_commands[@]} -ne 0 ]; then
        print_error "Missing required commands: ${missing_commands[*]}"
        return 1
    fi
    
    print_success "All prerequisites found"
    return 0
}

# Check if kubectl context is available
check_kubectl_context() {
    if ! kubectl cluster-info &>/dev/null; then
        print_error "No Kubernetes cluster found. Please ensure your cluster is running."
        return 1
    fi
    
    local context=$(kubectl config current-context)
    print_success "Connected to cluster: $context"
    return 0
}

# Wait for deployment to be ready
wait_for_deployment() {
    local namespace=$1
    local deployment=$2
    local timeout=${3:-300}
    
    print_info "Waiting for deployment $deployment in namespace $namespace..."
    
    if kubectl wait --for=condition=available \
        --timeout="${timeout}s" \
        deployment/"$deployment" \
        -n "$namespace" &>/dev/null; then
        print_success "Deployment $deployment is ready"
        return 0
    else
        print_error "Deployment $deployment failed to become ready"
        return 1
    fi
}

# Wait for pods to be ready
wait_for_pods() {
    local namespace=$1
    local label_selector=$2
    local timeout=${3:-300}
    
    print_info "Waiting for pods with label $label_selector in namespace $namespace..."
    
    if kubectl wait --for=condition=ready \
        --timeout="${timeout}s" \
        pod -l "$label_selector" \
        -n "$namespace" &>/dev/null; then
        print_success "Pods are ready"
        return 0
    else
        print_error "Pods failed to become ready"
        return 1
    fi
}

# Wait for namespace to exist
wait_for_namespace() {
    local namespace=$1
    local timeout=${2:-60}
    local elapsed=0
    
    print_info "Waiting for namespace $namespace..."
    
    while ! kubectl get namespace "$namespace" &>/dev/null; do
        if [ $elapsed -ge $timeout ]; then
            print_error "Namespace $namespace not found after ${timeout}s"
            return 1
        fi
        sleep 2
        elapsed=$((elapsed + 2))
    done
    
    print_success "Namespace $namespace exists"
    return 0
}

# Create namespace if it doesn't exist
ensure_namespace() {
    local namespace=$1
    
    if kubectl get namespace "$namespace" &>/dev/null; then
        print_info "Namespace $namespace already exists"
    else
        kubectl create namespace "$namespace"
        print_success "Created namespace $namespace"
    fi
}

# Check if Helm release exists
helm_release_exists() {
    local release=$1
    local namespace=$2
    
    helm list -n "$namespace" | grep -q "^$release"
}

# Wait for CRD to be established
wait_for_crd() {
    local crd=$1
    local timeout=${2:-60}
    local elapsed=0
    
    print_info "Waiting for CRD $crd..."
    
    while ! kubectl get crd "$crd" &>/dev/null; do
        if [ $elapsed -ge $timeout ]; then
            print_error "CRD $crd not found after ${timeout}s"
            return 1
        fi
        sleep 2
        elapsed=$((elapsed + 2))
    done
    
    # Wait for CRD to be established
    kubectl wait --for=condition=established --timeout=60s crd/"$crd" &>/dev/null
    print_success "CRD $crd is ready"
    return 0
}

# Get service external IP or hostname
get_service_endpoint() {
    local namespace=$1
    local service=$2
    local timeout=${3:-300}
    local elapsed=0
    
    print_info "Getting endpoint for service $service in namespace $namespace..."
    
    while true; do
        local external_ip=$(kubectl get svc "$service" -n "$namespace" \
            -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null)
        
        if [ -z "$external_ip" ]; then
            external_ip=$(kubectl get svc "$service" -n "$namespace" \
                -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)
        fi
        
        if [ -n "$external_ip" ]; then
            echo "$external_ip"
            return 0
        fi
        
        if [ $elapsed -ge $timeout ]; then
            print_warning "Could not get external IP/hostname for $service after ${timeout}s"
            return 1
        fi
        
        sleep 5
        elapsed=$((elapsed + 5))
    done
}

# Get pod name by label selector
get_pod_name() {
    local namespace=$1
    local label_selector=$2
    
    kubectl get pod -n "$namespace" -l "$label_selector" \
        -o jsonpath='{.items[0].metadata.name}' 2>/dev/null
}

# Check if running on kind cluster
is_kind_cluster() {
    kubectl config current-context 2>/dev/null | grep -q "kind-"
}

# Check if running on minikube
is_minikube_cluster() {
    kubectl config current-context 2>/dev/null | grep -q "minikube"
}

# Confirm action with user
confirm_action() {
    local message=$1
    local default=${2:-n}
    
    if [ "$default" = "y" ]; then
        prompt="[Y/n]"
    else
        prompt="[y/N]"
    fi
    
    read -p "$(echo -e "${YELLOW}$message $prompt: ${NC}")" response
    
    response=${response:-$default}
    
    case "$response" in
        [yY][eE][sS]|[yY]) 
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

# Download file with retry
download_file() {
    local url=$1
    local output=$2
    local max_retries=${3:-3}
    local retry=0
    
    print_info "Downloading $url..."
    
    while [ $retry -lt $max_retries ]; do
        if curl -fsSL "$url" -o "$output"; then
            print_success "Downloaded successfully"
            return 0
        fi
        
        retry=$((retry + 1))
        print_warning "Download failed, retrying ($retry/$max_retries)..."
        sleep 2
    done
    
    print_error "Failed to download after $max_retries attempts"
    return 1
}

# Apply YAML from URL with retry
apply_yaml_url() {
    local url=$1
    local max_retries=${2:-3}
    local retry=0
    
    print_info "Applying YAML from $url..."
    
    while [ $retry -lt $max_retries ]; do
        if kubectl apply -f "$url" &>/dev/null; then
            print_success "Applied successfully"
            return 0
        fi
        
        retry=$((retry + 1))
        print_warning "Apply failed, retrying ($retry/$max_retries)..."
        sleep 2
    done
    
    print_error "Failed to apply after $max_retries attempts"
    return 1
}

# Show resource usage
show_resource_usage() {
    local namespace=$1
    
    print_header "Resource Usage in $namespace"
    
    echo -e "${BLUE}Pods:${NC}"
    kubectl top pods -n "$namespace" 2>/dev/null || print_warning "Metrics not available (install metrics-server)"
    
    echo -e "\n${BLUE}Nodes:${NC}"
    kubectl top nodes 2>/dev/null
}

# Export functions for use in other scripts
export -f print_success print_error print_warning print_info print_header
export -f command_exists check_prerequisites check_kubectl_context
export -f wait_for_deployment wait_for_pods wait_for_namespace ensure_namespace
export -f helm_release_exists wait_for_crd get_service_endpoint get_pod_name
export -f is_kind_cluster is_minikube_cluster confirm_action
export -f download_file apply_yaml_url show_resource_usage
