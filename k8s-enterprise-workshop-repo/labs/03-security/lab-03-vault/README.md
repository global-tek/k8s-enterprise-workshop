# Lab 03: HashiCorp Vault - Secrets Management

## Objective
Deploy HashiCorp Vault in Kubernetes and integrate it with applications to securely manage secrets, credentials, and sensitive data.

## Duration
120 minutes

## Prerequisites
- Running Kubernetes cluster
- kubectl and helm configured
- Basic understanding of secrets management
- Completed Labs 01-02 recommended

## Learning Outcomes
- Deploy Vault in HA mode on Kubernetes
- Initialize and unseal Vault
- Configure Kubernetes authentication
- Create and manage secrets
- Inject secrets into pods using Vault Agent
- Use Vault CSI provider for secret mounting
- Implement dynamic secrets

## Architecture

```
┌──────────────────────────────────────────────────────────┐
│                Application Pods                           │
│                                                           │
│  ┌─────────────┐         ┌──────────────┐               │
│  │   Pod with  │         │   Pod with   │               │
│  │   Vault     │         │   CSI        │               │
│  │   Agent     │         │   Provider   │               │
│  │   Sidecar   │         │   Volume     │               │
│  └──────┬──────┘         └──────┬───────┘               │
│         │                       │                        │
└─────────┼───────────────────────┼────────────────────────┘
          │                       │
          ▼                       ▼
┌──────────────────────────────────────────────────────────┐
│              Vault Cluster (HA)                           │
│                                                           │
│  ┌──────────┐    ┌──────────┐    ┌──────────┐          │
│  │  Vault   │    │  Vault   │    │  Vault   │          │
│  │  Pod 1   │◄──►│  Pod 2   │◄──►│  Pod 3   │          │
│  │ (Active) │    │(Standby) │    │(Standby) │          │
│  └────┬─────┘    └────┬─────┘    └────┬─────┘          │
│       │               │               │                  │
│       └───────────────┼───────────────┘                  │
│                       │                                  │
│                       ▼                                  │
│              ┌─────────────────┐                         │
│              │  Storage         │                         │
│              │  (Raft/Consul)   │                         │
│              └─────────────────┘                         │
└──────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Install Vault Using Helm

> **What:** Install Vault Using Helm.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
# Add HashiCorp Helm repository
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update

# Create namespace
kubectl create namespace vault

# Install Vault in HA mode with Raft storage
helm install vault hashicorp/vault \
  --namespace vault \
  --set server.ha.enabled=true \
  --set server.ha.replicas=3 \
  --set server.ha.raft.enabled=true \
  --set ui.enabled=true \
  --set ui.serviceType=ClusterIP
```

**Wait for pods (they'll be in Not Ready state - not initialized yet):**
```bash
kubectl get pods -n vault -w
```

You should see 3 vault pods, all showing 0/1 Ready.

### Step 2: Initialize Vault

> **What:** Initialize Vault.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


Initialize the first Vault pod:

```bash
kubectl exec -n vault vault-0 -- vault operator init \
  -key-shares=5 \
  -key-threshold=3 \
  -format=json > vault-init-keys.json

# IMPORTANT: Save these keys securely! In production, use a KMS or secrets manager
cat vault-init-keys.json
```

Extract the unseal keys and root token:

```bash
# Get unseal keys
UNSEAL_KEY_1=$(cat vault-init-keys.json | jq -r '.unseal_keys_b64[0]')
UNSEAL_KEY_2=$(cat vault-init-keys.json | jq -r '.unseal_keys_b64[1]')
UNSEAL_KEY_3=$(cat vault-init-keys.json | jq -r '.unseal_keys_b64[2]')
ROOT_TOKEN=$(cat vault-init-keys.json | jq -r '.root_token')

echo "Root Token: $ROOT_TOKEN"
```

### Step 3: Unseal Vault Pods

> **What:** Unseal Vault Pods.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


Unseal requires 3 of 5 keys (threshold):

```bash
# Unseal vault-0
kubectl exec -n vault vault-0 -- vault operator unseal $UNSEAL_KEY_1
kubectl exec -n vault vault-0 -- vault operator unseal $UNSEAL_KEY_2
kubectl exec -n vault vault-0 -- vault operator unseal $UNSEAL_KEY_3

# Check status
kubectl exec -n vault vault-0 -- vault status
```

**Join and unseal vault-1:**
```bash
kubectl exec -n vault vault-1 -- vault operator raft join http://vault-0.vault-internal:8200
kubectl exec -n vault vault-1 -- vault operator unseal $UNSEAL_KEY_1
kubectl exec -n vault vault-1 -- vault operator unseal $UNSEAL_KEY_2
kubectl exec -n vault vault-1 -- vault operator unseal $UNSEAL_KEY_3
```

**Join and unseal vault-2:**
```bash
kubectl exec -n vault vault-2 -- vault operator raft join http://vault-0.vault-internal:8200
kubectl exec -n vault vault-2 -- vault operator unseal $UNSEAL_KEY_1
kubectl exec -n vault vault-2 -- vault operator unseal $UNSEAL_KEY_2
kubectl exec -n vault vault-2 -- vault operator unseal $UNSEAL_KEY_3
```

**Verify all pods are ready:**
```bash
kubectl get pods -n vault
```

All should now show 1/1 Ready.

### Step 4: Enable Kubernetes Authentication

> **What:** Enable Kubernetes Authentication.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
# Login to Vault
kubectl exec -n vault vault-0 -- vault login $ROOT_TOKEN

# Enable Kubernetes auth method
kubectl exec -n vault vault-0 -- vault auth enable kubernetes

# Configure Kubernetes auth with the cluster
kubectl exec -n vault vault-0 -- sh -c '
vault write auth/kubernetes/config \
  kubernetes_host="https://$KUBERNETES_PORT_443_TCP_ADDR:443"
'
```

### Step 5: Create a Secret Engine

> **What:** Create a Secret Engine.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
# Enable KV v2 secrets engine
kubectl exec -n vault vault-0 -- vault secrets enable -path=secret kv-v2

# Create a sample secret
kubectl exec -n vault vault-0 -- vault kv put secret/webapp/config \
  username="admin" \
  password="supersecret123" \
  api_key="abc-xyz-789"

# Read the secret
kubectl exec -n vault vault-0 -- vault kv get secret/webapp/config
```

### Step 6: Create Vault Policy

> **What:** Create Vault Policy.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
# Create policy that allows reading the webapp secrets
kubectl exec -n vault vault-0 -- sh -c 'cat <<EOF | vault policy write webapp-policy -
path "secret/data/webapp/*" {
  capabilities = ["read", "list"]
}

path "secret/metadata/webapp/*" {
  capabilities = ["list"]
}
EOF'

# Verify policy
kubectl exec -n vault vault-0 -- vault policy read webapp-policy
```

### Step 7: Configure Kubernetes Service Account

> **What:** Configure Kubernetes Service Account.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
# Create namespace for application
kubectl create namespace webapp

# Create service account
kubectl create serviceaccount webapp-sa -n webapp

# Create Vault role that binds the policy to the service account
kubectl exec -n vault vault-0 -- vault write auth/kubernetes/role/webapp \
  bound_service_account_names=webapp-sa \
  bound_service_account_namespaces=webapp \
  policies=webapp-policy \
  ttl=24h
```

### Step 8: Deploy App with Vault Agent Injector (Method 1)

> **What:** Deploy App with Vault Agent Injector (Method 1).
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


The Vault Agent Injector automatically adds sidecar containers:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: webapp-vault-agent
  namespace: webapp
spec:
  replicas: 1
  selector:
    matchLabels:
      app: webapp-agent
  template:
    metadata:
      labels:
        app: webapp-agent
      annotations:
        vault.hashicorp.com/agent-inject: "true"
        vault.hashicorp.com/role: "webapp"
        vault.hashicorp.com/agent-inject-secret-config: "secret/data/webapp/config"
        vault.hashicorp.com/agent-inject-template-config: |
          {{- with secret "secret/data/webapp/config" -}}
          export USERNAME="{{ .Data.data.username }}"
          export PASSWORD="{{ .Data.data.password }}"
          export API_KEY="{{ .Data.data.api_key }}"
          {{- end }}
    spec:
      serviceAccountName: webapp-sa
      containers:
      - name: app
        image: nginxinc/nginx-unprivileged:alpine
        command: ["/bin/sh", "-c"]
        args:
        - |
          while true; do
            echo "Config file contents:"
            cat /vault/secrets/config
            sleep 30
          done
EOF
```

**Verify secret injection:**
```bash
kubectl wait --for=condition=ready pod -l app=webapp-agent -n webapp --timeout=120s

# Check logs to see secrets
kubectl logs -n webapp -l app=webapp-agent -c app --tail=20
```

You should see the exported environment variables!

### Step 9: Check Injected Files

> **What:** Check Injected Files.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
POD_NAME=$(kubectl get pod -n webapp -l app=webapp-agent -o jsonpath='{.items[0].metadata.name}')

# List injected files
kubectl exec -n webapp $POD_NAME -c app -- ls -la /vault/secrets/

# View the config file
kubectl exec -n webapp $POD_NAME -c app -- cat /vault/secrets/config
```

### Step 10: Deploy App with CSI Provider (Method 2)

> **What:** Deploy App with CSI Provider (Method 2).
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


Install Vault CSI Provider:

```bash
helm install vault-csi-provider hashicorp/vault-csi-provider \
  --namespace vault \
  --set agent.enabled=true
```

Create SecretProviderClass:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: secrets-store.csi.x-k8s.io/v1
kind: SecretProviderClass
metadata:
  name: webapp-vault-csi
  namespace: webapp
spec:
  provider: vault
  parameters:
    vaultAddress: "http://vault.vault:8200"
    roleName: "webapp"
    objects: |
      - objectName: "username"
        secretPath: "secret/data/webapp/config"
        secretKey: "username"
      - objectName: "password"
        secretPath: "secret/data/webapp/config"
        secretKey: "password"
      - objectName: "api_key"
        secretPath: "secret/data/webapp/config"
        secretKey: "api_key"
EOF
```

Deploy app using CSI volume:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: webapp-csi
  namespace: webapp
spec:
  replicas: 1
  selector:
    matchLabels:
      app: webapp-csi
  template:
    metadata:
      labels:
        app: webapp-csi
    spec:
      serviceAccountName: webapp-sa
      containers:
      - name: app
        image: nginxinc/nginx-unprivileged:alpine
        command: ["/bin/sh", "-c"]
        args:
        - |
          while true; do
            echo "=== Secrets from CSI Volume ==="
            cat /mnt/secrets-store/username
            cat /mnt/secrets-store/password
            cat /mnt/secrets-store/api_key
            sleep 30
          done
        volumeMounts:
        - name: secrets-store
          mountPath: "/mnt/secrets-store"
          readOnly: true
      volumes:
      - name: secrets-store
        csi:
          driver: secrets-store.csi.k8s.io
          readOnly: true
          volumeAttributes:
            secretProviderClass: "webapp-vault-csi"
EOF
```

### Step 11: Dynamic Database Secrets

> **What:** Dynamic Database Secrets.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


Configure Vault to generate dynamic PostgreSQL credentials:

```bash
# Deploy PostgreSQL for testing
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: postgres
  namespace: webapp
spec:
  replicas: 1
  selector:
    matchLabels:
      app: postgres
  template:
    metadata:
      labels:
        app: postgres
    spec:
      containers:
      - name: postgres
        image: postgres:15-alpine
        env:
        - name: POSTGRES_PASSWORD
          value: rootpassword
        - name: POSTGRES_DB
          value: myapp
        ports:
        - containerPort: 5432
---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: webapp
spec:
  selector:
    app: postgres
  ports:
  - port: 5432
EOF

kubectl wait --for=condition=ready pod -l app=postgres -n webapp --timeout=120s
```

Enable database secrets engine:

```bash
# Enable database secrets engine
kubectl exec -n vault vault-0 -- vault secrets enable database

# Configure PostgreSQL connection
kubectl exec -n vault vault-0 -- vault write database/config/myapp-postgres \
  plugin_name=postgresql-database-plugin \
  allowed_roles="webapp-db-role" \
  connection_url="postgresql://{{username}}:{{password}}@postgres.webapp:5432/myapp?sslmode=disable" \
  username="postgres" \
  password="rootpassword"

# Create role that generates credentials
kubectl exec -n vault vault-0 -- vault write database/roles/webapp-db-role \
  db_name=myapp-postgres \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; \
    GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
  default_ttl="1h" \
  max_ttl="24h"

# Create policy for database access
kubectl exec -n vault vault-0 -- sh -c 'cat <<EOF | vault policy write webapp-db-policy -
path "database/creds/webapp-db-role" {
  capabilities = ["read"]
}
EOF'

# Update Kubernetes role to include database policy
kubectl exec -n vault vault-0 -- vault write auth/kubernetes/role/webapp \
  bound_service_account_names=webapp-sa \
  bound_service_account_namespaces=webapp \
  policies=webapp-policy,webapp-db-policy \
  ttl=24h
```

Test dynamic credentials:

```bash
# Generate credentials
kubectl exec -n vault vault-0 -- vault read database/creds/webapp-db-role

# You'll get a response like:
# Key                Value
# ---                -----
# lease_id           database/creds/webapp-db-role/abc123
# lease_duration     1h
# lease_renewable    true
# password           A1a-xyz123...
# username           v-kubernet-webapp-d-xyz123
```

### Step 12: Rotate Secrets

> **What:** Rotate Secrets.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


Update a secret and see it propagate:

```bash
# Update the webapp secret
kubectl exec -n vault vault-0 -- vault kv put secret/webapp/config \
  username="admin" \
  password="newpassword456" \
  api_key="new-key-999"

# Wait for Vault Agent to sync (default: 5 minutes)
# Or restart the pod to force immediate update
kubectl rollout restart deployment webapp-vault-agent -n webapp

# Watch logs for new values
kubectl logs -n webapp -l app=webapp-agent -c app -f
```

### Step 13: Enable Vault UI Access

> **What:** Enable Vault UI Access.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
# Port forward to access UI
kubectl port-forward -n vault vault-0 8200:8200

# Open browser to http://localhost:8200
# Login with root token
```

In the UI you can:
- Browse secrets
- View policies
- Check audit logs
- Manage auth methods

### Step 14: Enable Audit Logging

> **What:** Enable Audit Logging.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


```bash
# Enable file audit device
kubectl exec -n vault vault-0 -- vault audit enable file file_path=/vault/logs/audit.log

# View audit logs
kubectl exec -n vault vault-0 -- tail -f /vault/logs/audit.log
```

### Step 15: Backup and Restore

> **What:** Backup and Restore.
> **Why:** This brings up a secret backend before applications start consuming protected credentials.


Create a backup:

```bash
# Take a snapshot (Raft storage)
kubectl exec -n vault vault-0 -- vault operator raft snapshot save /tmp/vault-backup.snap

# Copy snapshot out of pod
kubectl cp vault/vault-0:/tmp/vault-backup.snap ./vault-backup-$(date +%Y%m%d).snap
```

Restore from backup:

```bash
# Copy snapshot to pod
kubectl cp ./vault-backup-20260228.snap vault/vault-0:/tmp/vault-restore.snap

# Restore (requires quorum of unsealed nodes)
kubectl exec -n vault vault-0 -- vault operator raft snapshot restore /tmp/vault-restore.snap
```

## Verification Checklist

- [ ] Vault cluster deployed with 3 pods
- [ ] All Vault pods initialized and unsealed
- [ ] Kubernetes authentication enabled
- [ ] Secrets stored in KV engine
- [ ] Policies created and applied
- [ ] ServiceAccount auth configured
- [ ] Vault Agent injector working
- [ ] CSI provider mounting secrets
- [ ] Dynamic database credentials generated
- [ ] Secret rotation working
- [ ] Audit logging enabled

## Troubleshooting

**Pods stuck in Init state:**
- Vault needs to be initialized and unsealed
- Check logs: `kubectl logs -n vault vault-0`
- Ensure storage backend is accessible

**Agent injection not working:**
- Verify annotations are correct
- Check service account exists
- Ensure Vault role is configured: `kubectl exec -n vault vault-0 -- vault read auth/kubernetes/role/webapp`
- Check mutating webhook: `kubectl get mutatingwebhookconfigurations | grep vault`

**Permission denied errors:**
- Verify policy allows the path
- Check role binding: service account to policy
- Ensure namespace matches in role configuration
- Review Vault logs: `kubectl logs -n vault vault-0`

**Secrets not updating:**
- Vault Agent has a cache (default 5 min)
- Restart pod to force update
- Check secret version in Vault
- Verify KV v2 path format: `secret/data/...` not `secret/...`

**Dynamic secrets failing:**
- Verify database connectivity from Vault pod
- Check plugin configuration
- Test connection: `kubectl exec -n vault vault-0 -- vault read database/config/myapp-postgres`
- Check database user permissions

## Cleanup

```bash
# Delete applications
kubectl delete namespace webapp

# Uninstall Vault
helm uninstall vault -n vault
helm uninstall vault-csi-provider -n vault

# Delete namespace
kubectl delete namespace vault

# Remove sensitive files
rm vault-init-keys.json vault-backup-*.snap
```

## Key Takeaways

1. **Vault provides centralized** secrets management
2. **HA deployment** ensures high availability
3. **Unsealing is required** after pod restarts (consider auto-unseal)
4. **Kubernetes auth** integrates natively with service accounts
5. **Agent injector** automatically injects secrets as sidecars
6. **CSI provider** mounts secrets as volumes
7. **Dynamic secrets** have automatic expiration and rotation
8. **Policies** provide fine-grained access control
9. **Audit logging** tracks all vault operations
10. **Raft storage** provides integrated HA without external dependencies

## Next Steps

- **[Lab 04: External Secrets Operator](../lab-04-external-secrets/)** - Kubernetes-native secrets sync
- Configure auto-unseal with cloud KMS
- Implement secrets rotation policies
- Set up Vault replication across clusters

## Additional Resources

- [Vault Documentation](https://www.vaultproject.io/docs)
- [Vault on Kubernetes Guide](https://www.vaultproject.io/docs/platform/k8s)
- [Vault Agent Injector](https://www.vaultproject.io/docs/platform/k8s/injector)
- [Vault CSI Provider](https://www.vaultproject.io/docs/platform/k8s/csi)
- [Dynamic Secrets](https://www.vaultproject.io/docs/secrets/databases)
