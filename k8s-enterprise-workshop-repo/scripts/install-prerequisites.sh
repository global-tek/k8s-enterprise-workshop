#!/bin/bash

# Enterprise Kubernetes Workshop - Prerequisites Installation Script
# Compatible with: macOS, Linux (Ubuntu/Debian), Windows (WSL2)

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Versions
KUBECTL_VERSION="1.33.0"
KIND_VERSION="0.31.0"
HELM_VERSION="3.18.0"

# Utility functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

check_command() {
    if command -v "$1" &> /dev/null; then
        log_success "$1 is already installed"
        return 0
    else
        log_warn "$1 is not installed"
        return 1
    fi
}

# Detect OS and architecture
detect_os() {
    case "$(uname -s)" in
        Darwin*)
            OS="darwin"
            ;;
        Linux*)
            OS="linux"
            ;;
        MINGW*|MSYS*|CYGWIN*)
            OS="windows"
            ;;
        *)
            log_error "Unsupported operating system: $(uname -s)"
            exit 1
            ;;
    esac
    
    case "$(uname -m)" in
        x86_64)
            ARCH="amd64"
            ;;
        arm64|aarch64)
            ARCH="arm64"
            ;;
        *)
            log_error "Unsupported architecture: $(uname -m)"
            exit 1
            ;;
    esac
    
    log_info "Detected OS: $OS, Architecture: $ARCH"
}

# Install Docker
install_docker() {
    log_info "Checking Docker installation..."
    
    if check_command docker; then
        docker --version
        return 0
    fi
    
    log_info "Installing Docker..."
    
    case $OS in
        darwin)
            log_warn "Please install Docker Desktop from: https://www.docker.com/products/docker-desktop"
            log_warn "After installation, start Docker Desktop and re-run this script"
            exit 1
            ;;
        linux)
            # Install Docker using official script
            curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
            sudo sh /tmp/get-docker.sh
            
            # Add current user to docker group
            sudo usermod -aG docker "$USER"
            
            log_success "Docker installed successfully"
            log_warn "Please log out and log back in for group changes to take effect"
            ;;
        windows)
            log_warn "Please install Docker Desktop from: https://www.docker.com/products/docker-desktop"
            exit 1
            ;;
    esac
}

# Install kubectl
install_kubectl() {
    log_info "Checking kubectl installation..."
    
    if check_command kubectl; then
        kubectl version --client
        return 0
    fi
    
    log_info "Installing kubectl ${KUBECTL_VERSION}..."
    
    local url="https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/${OS}/${ARCH}/kubectl"
    
    if [ "$OS" = "darwin" ] || [ "$OS" = "linux" ]; then
        curl -LO "$url"
        chmod +x kubectl
        
        if [ "$OS" = "darwin" ]; then
            sudo mv kubectl /usr/local/bin/
        else
            sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
        fi
        
        rm -f kubectl
    fi
    
    log_success "kubectl installed successfully"
    kubectl version --client
}

# Install KinD
install_kind() {
    log_info "Checking KinD installation..."
    
    if check_command kind; then
        kind --version
        return 0
    fi
    
    log_info "Installing KinD ${KIND_VERSION}..."
    
    local url="https://kind.sigs.k8s.io/dl/v${KIND_VERSION}/kind-${OS}-${ARCH}"
    
    if [ "$OS" = "darwin" ] || [ "$OS" = "linux" ]; then
        curl -Lo kind "$url"
        chmod +x kind
        
        if [ "$OS" = "darwin" ]; then
            sudo mv kind /usr/local/bin/
        else
            sudo install -o root -g root -m 0755 kind /usr/local/bin/kind
        fi
        
        rm -f kind
    fi
    
    log_success "KinD installed successfully"
    kind --version
}

# Install Helm
install_helm() {
    log_info "Checking Helm installation..."
    
    if check_command helm; then
        helm version
        return 0
    fi
    
    log_info "Installing Helm ${HELM_VERSION}..."
    
    curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
    
    log_success "Helm installed successfully"
    helm version
}

# Install additional tools
install_additional_tools() {
    log_info "Installing additional useful tools..."
    
    # yq - YAML processor
    if ! check_command yq; then
        log_info "Installing yq..."
        if [ "$OS" = "darwin" ]; then
            brew install yq
        elif [ "$OS" = "linux" ]; then
            sudo wget -qO /usr/local/bin/yq https://github.com/mikefarah/yq/releases/latest/download/yq_linux_${ARCH}
            sudo chmod +x /usr/local/bin/yq
        fi
    fi
    
    # jq - JSON processor
    if ! check_command jq; then
        log_info "Installing jq..."
        if [ "$OS" = "darwin" ]; then
            brew install jq
        elif [ "$OS" = "linux" ]; then
            sudo apt-get update && sudo apt-get install -y jq
        fi
    fi
    
    # k9s - Kubernetes TUI (optional but recommended)
    if ! check_command k9s; then
        log_info "Installing k9s..."
        if [ "$OS" = "darwin" ]; then
            brew install k9s
        elif [ "$OS" = "linux" ]; then
            curl -sS https://webinstall.dev/k9s | bash
        fi
    fi
}

# Verify installations
verify_installations() {
    log_info "Verifying installations..."
    
    local all_ok=true
    
    if ! check_command docker; then
        log_error "Docker is not installed or not in PATH"
        all_ok=false
    fi
    
    if ! check_command kubectl; then
        log_error "kubectl is not installed or not in PATH"
        all_ok=false
    fi
    
    if ! check_command kind; then
        log_error "KinD is not installed or not in PATH"
        all_ok=false
    fi
    
    if ! check_command helm; then
        log_error "Helm is not installed or not in PATH"
        all_ok=false
    fi
    
    if [ "$all_ok" = true ]; then
        log_success "All prerequisites are installed!"
        return 0
    else
        log_error "Some prerequisites are missing. Please check the errors above."
        return 1
    fi
}

# Create a test cluster
create_test_cluster() {
    log_info "Would you like to create a test KinD cluster? (y/n)"
    read -r response
    
    if [[ "$response" =~ ^[Yy]$ ]]; then
        log_info "Creating test cluster 'workshop-test'..."
        
        cat <<EOF | kind create cluster --name workshop-test --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
- role: control-plane
- role: worker
- role: worker
EOF
        
        log_success "Test cluster created!"
        log_info "Cluster info:"
        kubectl cluster-info --context kind-workshop-test
        
        log_info "To delete this test cluster later, run:"
        echo "  kind delete cluster --name workshop-test"
    fi
}

# Main installation flow
main() {
    echo -e "${BLUE}"
    cat <<'EOF'
╔═══════════════════════════════════════════════════════════╗
║   Enterprise Kubernetes Workshop                         ║
║   Prerequisites Installation Script                      ║
╚═══════════════════════════════════════════════════════════╝
EOF
    echo -e "${NC}"
    
    detect_os
    
    log_info "This script will install the following tools:"
    echo "  - Docker (if not installed)"
    echo "  - kubectl v${KUBECTL_VERSION}"
    echo "  - KinD v${KIND_VERSION}"
    echo "  - Helm v${HELM_VERSION}"
    echo "  - Additional tools: yq, jq, k9s (optional)"
    echo ""
    
    log_info "Continue with installation? (y/n)"
    read -r response
    
    if [[ ! "$response" =~ ^[Yy]$ ]]; then
        log_warn "Installation cancelled"
        exit 0
    fi
    
    # Run installations
    install_docker
    install_kubectl
    install_kind
    install_helm
    install_additional_tools
    
    echo ""
    echo -e "${BLUE}════════════════════════════════════════════════════════${NC}"
    
    if verify_installations; then
        echo ""
        log_success "Installation completed successfully!"
        echo ""
        echo "Next steps:"
        echo "  1. Start Docker Desktop (if on macOS/Windows)"
        echo "  2. Navigate to the workshop directory"
        echo "  3. Start with Module 01: cd modules/01-foundation"
        echo "  4. Read the README and begin your first lab"
        echo ""
        
        create_test_cluster
    else
        log_error "Installation completed with errors. Please review and fix."
        exit 1
    fi
}

# Run main function
main "$@"
