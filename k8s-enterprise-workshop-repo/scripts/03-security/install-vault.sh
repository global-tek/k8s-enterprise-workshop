#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Installing HashiCorp Vault ===${NC}"

# Add Helm repo
echo -e "\n${YELLOW}Adding HashiCorp Helm repository...${NC}"
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update

# Install Vault in dev mode
echo -e "\n${YELLOW}Installing Vault in dev mode...${NC}"
helm upgrade --install vault hashicorp/vault \
  --namespace vault \
  --create-namespace \
  --set server.dev.enabled=true \
  --set server.dev.devRootToken="root" \
  --set ui.enabled=true \
  --set ui.serviceType="ClusterIP" \
  --wait

# Wait for Vault to be ready
echo -e "\n${YELLOW}Waiting for Vault to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=vault -n vault --timeout=120s

# Initialize Vault (in production, use proper init process)
echo -e "\n${YELLOW}Configuring Vault...${NC}"
kubectl exec -n vault vault-0 -- vault secrets enable -path=secret kv-v2 2>/dev/null || true

# Enable Kubernetes authentication
echo -e "\n${YELLOW}Enabling Kubernetes authentication...${NC}"
kubectl exec -n vault vault-0 -- vault auth enable kubernetes 2>/dev/null || true

# Configure Kubernetes auth
KUBERNETES_HOST="https://kubernetes.default.svc"
kubectl exec -n vault vault-0 -- vault write auth/kubernetes/config \
    kubernetes_host="$KUBERNETES_HOST" \
    kubernetes_ca_cert=@/var/run/secrets/kubernetes.io/serviceaccount/ca.crt \
    token_reviewer_jwt=@/var/run/secrets/kubernetes.io/serviceaccount/token

# Create a policy
echo -e "\n${YELLOW}Creating Vault policy...${NC}"
kubectl exec -n vault vault-0 -- vault policy write sample-app - <<EOF
path "secret/data/sample-app/*" {
  capabilities = ["read"]
}
path "database/creds/sample-app" {
  capabilities = ["read"]
}
EOF

# Create a role
echo -e "\n${YELLOW}Creating Vault role...${NC}"
kubectl exec -n vault vault-0 -- vault write auth/kubernetes/role/sample-app \
    bound_service_account_names=vault-auth \
    bound_service_account_namespaces=sample-app \
    policies=sample-app \
    ttl=24h

# Create sample secrets
echo -e "\n${YELLOW}Creating sample secrets...${NC}"
kubectl exec -n vault vault-0 -- vault kv put secret/sample-app/db \
    username="dbuser" \
    password="supersecret"

kubectl exec -n vault vault-0 -- vault kv put secret/sample-app/api \
    key="api-key-12345" \
    endpoint="https://api.example.com"

# Show Vault status
echo -e "\n${GREEN}=== Vault Status ===${NC}"
kubectl get pods -n vault
kubectl exec -n vault vault-0 -- vault status

echo -e "\n${GREEN}✓ Vault installed and configured!${NC}"
echo -e "\nVault details:"
echo -e "  Root token: ${YELLOW}root${NC}"
echo -e "  Namespace: ${YELLOW}vault${NC}"

echo -e "\n${YELLOW}To access Vault UI:${NC}"
echo "  kubectl port-forward -n vault svc/vault-ui 8200:8200"
echo "  Visit: http://localhost:8200"
echo "  Token: root"

echo -e "\n${YELLOW}To test Vault:${NC}"
echo "  kubectl exec -n vault vault-0 -- vault kv get secret/sample-app/db"
