# Lab 04: External Secrets Operator

## Objective
Deploy External Secrets Operator (ESO) to synchronize secrets from external secret managers (Vault, AWS Secrets Manager, Azure Key Vault, GCP Secret Manager) into Kubernetes Secrets.

## Duration
90 minutes

## Prerequisites
- Running Kubernetes cluster
- kubectl and helm configured
- Vault installed (Lab 03) or cloud provider account
- Understanding of Kubernetes Secrets

## Learning Outcomes
- Deploy External Secrets Operator
- Configure SecretStore for various providers
- Create ExternalSecret resources
- Sync secrets automatically
- Handle secret rotation
- Use ClusterSecretStore for multi-namespace access

## Architecture

```
┌──────────────────────────────────────────────────────────┐
│         External Secret Providers                         │
│                                                           │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌─────────┐ │
│  │  Vault   │  │   AWS    │  │  Azure   │  │   GCP   │ │
│  │          │  │ Secrets  │  │ KeyVault │  │ Secret  │ │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └────┬────┘ │
└───────┼─────────────┼─────────────┼─────────────┼───────┘
        │             │             │             │
        └─────────────┼─────────────┼─────────────┘
                      │
                      ▼
┌──────────────────────────────────────────────────────────┐
│       External Secrets Operator Controller                │
│                                                           │
│  ┌──────────────┐         ┌──────────────────┐          │
│  │ SecretStore  │◄────────│  ExternalSecret  │          │
│  │ (Provider    │         │  (What to sync)  │          │
│  │  Config)     │         └────────┬─────────┘          │
│  └──────────────┘                  │                     │
│                                    │                     │
│                                    ▼                     │
│                         ┌──────────────────┐            │
│                         │ Kubernetes       │            │
│                         │ Secret (Created) │            │
│                         └──────────────────┘            │
└──────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Install External Secrets Operator

> **What:** Install External Secrets Operator.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


```bash
# Add External Secrets Helm repository
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

# Install ESO
helm install external-secrets \
   external-secrets/external-secrets \
    -n external-secrets-system \
    --create-namespace \
    --set installCRDs=true

# Wait for deployment
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/name=external-secrets \
  -n external-secrets-system \
  --timeout=120s
```

**Verify installation:**
```bash
kubectl get pods -n external-secrets-system
kubectl get crd | grep external-secrets
```

Expected CRDs:
- secretstores.external-secrets.io
- externalsecrets.external-secrets.io
- clustersecretstores.external-secrets.io

### Step 2: Configure SecretStore for Vault

> **What:** Configure SecretStore for Vault.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Assuming Vault from Lab 03 is still running:

```bash
# Create namespace for demo
kubectl create namespace app-secrets

# Get Vault root token from previous lab (or create new AppRole)
# For production, use AppRole or Kubernetes auth, not root token
VAULT_TOKEN="<your-vault-root-token>"

# Create Kubernetes secret with Vault token
kubectl create secret generic vault-token \
  --from-literal=token=$VAULT_TOKEN \
  -n app-secrets
```

Create SecretStore:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-backend
  namespace: app-secrets
spec:
  provider:
    vault:
      server: "http://vault.vault:8200"
      path: "secret"
      version: "v2"
      auth:
        tokenSecretRef:
          name: "vault-token"
          key: "token"
EOF
```

**Verify SecretStore status:**
```bash
kubectl get secretstore -n app-secrets
kubectl describe secretstore vault-backend -n app-secrets
```

Status should show "Valid".

### Step 3: Create ExternalSecret to Sync from Vault

> **What:** Create ExternalSecret to Sync from Vault.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


First, ensure secret exists in Vault:

```bash
kubectl exec -n vault vault-0 -- vault kv put secret/database/config \
  username="dbadmin" \
  password="securepassword123" \
  host="postgres.production.svc.cluster.local" \
  port="5432"
```

Create ExternalSecret:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: database-credentials
  namespace: app-secrets
spec:
  refreshInterval: 1m  # Check for updates every minute
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: database-secret  # Name of K8s secret to create
    creationPolicy: Owner
  data:
  - secretKey: DB_USERNAME  # Key in K8s secret
    remoteRef:
      key: database/config  # Path in Vault
      property: username    # Property to extract
  - secretKey: DB_PASSWORD
    remoteRef:
      key: database/config
      property: password
  - secretKey: DB_HOST
    remoteRef:
      key: database/config
      property: host
  - secretKey: DB_PORT
    remoteRef:
      key: database/config
      property: port
EOF
```

**Verify secret creation:**
```bash
# Check ExternalSecret status
kubectl get externalsecret -n app-secrets
kubectl describe externalsecret database-credentials -n app-secrets

# Verify Kubernetes secret was created
kubectl get secret database-secret -n app-secrets
kubectl get secret database-secret -n app-secrets -o jsonpath='{.data.DB_USERNAME}' | base64 -d
```

### Step 4: Use Synced Secret in Application

> **What:** Use Synced Secret in Application.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-with-external-secrets
  namespace: app-secrets
spec:
  replicas: 1
  selector:
    matchLabels:
      app: demo-app
  template:
    metadata:
      labels:
        app: demo-app
    spec:
      containers:
      - name: app
        image: busybox
        command:
        - /bin/sh
        - -c
        - |
          echo "Database Configuration:"
          echo "Username: \$DB_USERNAME"
          echo "Password: \$DB_PASSWORD"
          echo "Host: \$DB_HOST"
          echo "Port: \$DB_PORT"
          sleep 3600
        env:
        - name: DB_USERNAME
          valueFrom:
            secretKeyRef:
              name: database-secret
              key: DB_USERNAME
        - name: DB_PASSWORD
          valueFrom:
            secretKeyRef:
              name: database-secret
              key: DB_PASSWORD
        - name: DB_HOST
          valueFrom:
            secretKeyRef:
              name: database-secret
              key: DB_HOST
        - name: DB_PORT
          valueFrom:
            secretKeyRef:
              name: database-secret
              key: DB_PORT
EOF

# View logs to see secrets
kubectl logs -n app-secrets -l app=demo-app
```

### Step 5: Test Secret Rotation

> **What:** Test Secret Rotation.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Update the secret in Vault:

```bash
kubectl exec -n vault vault-0 -- vault kv put secret/database/config \
  username="dbadmin" \
  password="ROTATED-newpassword999" \
  host="postgres.production.svc.cluster.local" \
  port="5432"
```

Wait for refresh (1 minute) or check immediately:

```bash
# Force reconciliation by annotating
kubectl annotate externalsecret database-credentials -n app-secrets \
  force-sync=$(date +%s) --overwrite

# Check updated secret
kubectl get secret database-secret -n app-secrets -o jsonpath='{.data.DB_PASSWORD}' | base64 -d
echo  # newline

# Note: Pod needs restart to see new env vars
kubectl rollout restart deployment app-with-external-secrets -n app-secrets
```

### Step 6: ClusterSecretStore (Multi-Namespace)

> **What:** ClusterSecretStore (Multi-Namespace).
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Create ClusterSecretStore for organization-wide use:

```bash
# Create cluster-level vault token secret
kubectl create secret generic vault-token-cluster \
  --from-literal=token=$VAULT_TOKEN \
  -n external-secrets-system

cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ClusterSecretStore
metadata:
  name: vault-cluster-backend
spec:
  provider:
    vault:
      server: "http://vault.vault:8200"
      path: "secret"
      version: "v2"
      auth:
        tokenSecretRef:
          name: "vault-token-cluster"
          key: "token"
          namespace: "external-secrets-system"
EOF
```

Use ClusterSecretStore in another namespace:

```bash
kubectl create namespace another-app

cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: shared-config
  namespace: another-app
spec:
  refreshInterval: 5m
  secretStoreRef:
    name: vault-cluster-backend
    kind: ClusterSecretStore  # Note: ClusterSecretStore
  target:
    name: app-config
  data:
  - secretKey: username
    remoteRef:
      key: database/config
      property: username
EOF

kubectl get secret app-config -n another-app
```

### Step 7: Template Secrets (Advanced)

> **What:** Template Secrets (Advanced).
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Create formatted secrets using templates:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: connection-string
  namespace: app-secrets
spec:
  refreshInterval: 1m
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: db-connection-string
    template:
      type: Opaque
      data:
        # Create connection string from individual fields
        DATABASE_URL: "postgresql://{{ .username }}:{{ .password }}@{{ .host }}:{{ .port }}/mydb"
        # Create JSON config
        config.json: |
          {
            "database": {
              "username": "{{ .username }}",
              "password": "{{ .password }}",
              "host": "{{ .host }}",
              "port": {{ .port }}
            }
          }
  dataFrom:
  - extract:
      key: database/config
EOF

# View the generated secret
kubectl get secret db-connection-string -n app-secrets -o yaml
```

### Step 8: Find All Secrets with DataFrom

> **What:** Find All Secrets with DataFrom.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Sync all key-value pairs from asecret:

```bash
# Add more fields to Vault secret
kubectl exec -n vault vault-0 -- vault kv put secret/app/env \
  API_KEY="abc123xyz" \
  LOG_LEVEL="debug" \
  FEATURE_FLAG="enabled" \
  TIMEOUT="30"

cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: app-environment
  namespace: app-secrets
spec:
  refreshInterval: 2m
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: app-env-vars
  dataFrom:
  - extract:
      key: app/env  # Sync ALL properties from this secret
EOF

# All properties are now in the secret
kubectl get secret app-env-vars -n app-secrets -o yaml
```

### Step 9: Secret Metadata and Labels

> **What:** Secret Metadata and Labels.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Add labels and annotations to generated secrets:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: labeled-secret
  namespace: app-secrets
spec:
  refreshInterval: 5m
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: metadata-secret
    creationPolicy: Owner
    template:
      metadata:
        labels:
          environment: production
          managed-by: external-secrets
          app: myapp
        annotations:
          sync-time: "{{ now | date \"2006-01-02T15:04:05Z07:00\" }}"
  data:
  - secretKey: username
    remoteRef:
      key: database/config
      property: username
EOF

kubectl get secret metadata-secret -n app-secrets --show-labels
```

### Step 10: Handle Missing Secrets

> **What:** Handle Missing Secrets.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Configure behavior when external secret doesn't exist:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: optional-secret
  namespace: app-secrets
spec:
  refreshInterval: 1m
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: optional-config
    creationPolicy: Owner
    deletionPolicy: Retain  # Keep secret even if ExternalSecret is deleted
  data:
  - secretKey: existing_key
    remoteRef:
      key: database/config
      property: username
  - secretKey: optional_key
    remoteRef:
      key: nonexistent/path
      property: value
    # This will fail, but you can make it optional in v0.9.0+
EOF

# Check status for errors
kubectl describe externalsecret optional-secret -n app-secrets
```

### Step 11: AWS Secrets Manager (Bonus)

> **What:** AWS Secrets Manager (Bonus).
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


If you have AWS credentials:

```bash
# Create AWS credentials secret
kubectl create secret generic aws-credentials \
  --from-literal=access-key-id=AKIAIOSFODNN7EXAMPLE \
  --from-literal=secret-access-key=wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY \
  -n app-secrets

cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: aws-secretsmanager
  namespace: app-secrets
spec:
  provider:
    aws:
      service: SecretsManager
      region: us-east-1
      auth:
        secretRef:
          accessKeyIDSecretRef:
            name: aws-credentials
            key: access-key-id
          secretAccessKeySecretRef:
            name: aws-credentials
            key: secret-access-key
---
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: aws-example
  namespace: app-secrets
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: aws-secretsmanager
    kind: SecretStore
  target:
    name: aws-secret
  data:
  - secretKey: password
    remoteRef:
      key: prod/db/password  # ARN or name in AWS Secrets Manager
EOF
```

### Step 12: Monitor ExternalSecrets

> **What:** Monitor ExternalSecrets.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


Check synchronization status:

```bash
# List all ExternalSecrets and their status
kubectl get externalsecrets -A

# Get detailed status
kubectl get externalsecret database-credentials -n app-secrets -o jsonpath='{.status}' | jq

# Watch for sync conditions
kubectl get externalsecret database-credentials -n app-secrets -o jsonpath='{.status.conditions}' | jq '.'
```

Status includes:
- `Ready`: Secret successfully synced
- `SecretSynced`: Last sync time
- `syncedResourceVersion`: Version of synced secret

### Step 13: Metrics and Monitoring

> **What:** Metrics and Monitoring.
> **Why:** This syncs secrets from an external manager before workloads read Kubernetes Secrets.


ESO exposes Prometheus metrics:

```bash
# Port forward to metrics endpoint
kubectl port-forward -n external-secrets-system \
  $(kubectl get pod -n external-secrets-system -l app.kubernetes.io/name=external-secrets -o jsonpath='{.items[0].metadata.name}') \
  8080:8080

# Check metrics
curl http://localhost:8080/metrics | grep external_secrets
```

Key metrics:
- `externalsecret_sync_calls_total` - Total sync operations
- `externalsecret_sync_calls_error` - Failed syncs
- `externalsecret_status_condition` - Current status

## Verification Checklist

- [ ] External Secrets Operator installed
- [ ] SecretStore configured and valid
- [ ] ExternalSecret creates Kubernetes Secret
- [ ] Secret contains correct data from provider
- [ ] Application can use synced secret
- [ ] Secret rotation works (updates propagate)
- [ ] ClusterSecretStore works across namespaces
- [ ] Templates generate formatted secrets
- [ ] Metrics available

## Troubleshooting

**SecretStore shows "Invalid":**
- Check provider connectivity
- Verify credentials in referenced secret
- Check server URL is correct
- Review logs: `kubectl logs -n external-secrets-system -l app.kubernetes.io/name=external-secrets`

**ExternalSecret not creating Secret:**
- Check ExternalSecret status: `kubectl describe externalsecret <name> -n <namespace>`
- Verify SecretStore is valid
- Ensure remote secret exists in provider
- Check RBAC permissions

**Secret not updating after rotation:**
- Check refreshInterval (default 1h)
- Verify ExternalSecret status shows last sync time
- Force sync with annotation
- Check controller logs for errors

**Template rendering fails:**
- Validate template syntax (Go templates)
- Ensure all referenced properties exist
- Check for typos in property names

## Cleanup

```bash
# Delete ExternalSecrets
kubectl delete externalsecret --all -n app-secrets
kubectl delete externalsecret --all -n another-app

# Delete SecretStores
kubectl delete secretstore --all -n app-secrets
kubectl delete clustersecretstore --all

# Delete namespaces
kubectl delete namespace app-secrets another-app

# Uninstall ESO
helm uninstall external-secrets -n external-secrets-system
kubectl delete namespace external-secrets-system
```

## Key Takeaways

1. **ESO syncs external secrets** into Kubernetes Secrets
2. **SecretStore** configures provider per namespace
3. **ClusterSecretStore** allows multi-namespace access
4. **ExternalSecret** defines what to sync
5. **Automatic refresh** keeps secrets updated
6. **Templates** allow customization of secret format
7. **Multiple providers** supported (Vault, AWS, Azure, GCP, etc)
8. **dataFrom** syncs entire secret objects
9. **Rotation** handled automatically with refresh interval
10. **Status conditions** show sync health

## Next Steps

- **[Lab 05: KubeArmor](../lab-05-kubearmor/)** - Runtime security
- Configure multiple secret providers
- Implement secret rotation policies
- Set up monitoring alerts for sync failures

## Additional Resources

- [External Secrets Operator Docs](https://external-secrets.io/)
- [Provider Guides](https://external-secrets.io/latest/provider/aws-secrets-manager/)
- [API Reference](https://external-secrets.io/latest/api/externalsecret/)
- [Examples](https://github.com/external-secrets/external-secrets/tree/main/deploy/charts/external-secrets/templates)
