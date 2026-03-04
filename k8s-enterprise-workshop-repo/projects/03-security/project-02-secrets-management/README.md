# Project 02: Enterprise Secrets Management Pipeline

## Project Overview

Build a comprehensive secrets management system using HashiCorp Vault with dynamic credentials, automated rotation, encryption-as-a-service, PKI certificate management, and GitOps integration.

## Scenario

You're implementing secrets management for "DataCorp", a company with multiple applications requiring:

- **Dynamic database credentials** (PostgreSQL, MySQL) - auto-rotating, short-lived
- **PKI certificate management** - automated issuance and rotation for mTLS
- **Encryption-as-a-service** - centralized data encryption/decryption
- **GitOps integration** - Sealed Secrets for ArgoCD workflows
- **Multi-environment** - dev, staging, production with different policies
- **Audit compliance** - complete secrets access logging
- **Disaster recovery** - automated backup and restore

## Duration

5-7 hours (can be split across multiple sessions)

## Prerequisites

- Completed Lab 03-03: HashiCorp Vault
- Completed Lab 03-04: External Secrets Operator
- Understanding of certificate management and PKI
- PostgreSQL/MySQL knowledge helpful
- Familiarity with GitOps concepts

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                    Application Layer                          │
│                                                                │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐    │
│  │  App A   │  │  App B   │  │ App C    │  │ ArgoCD   │    │
│  │  (Dev)   │  │ (Staging)│  │  (Prod)  │  │ (GitOps) │    │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └────┬─────┘    │
│       │             │              │             │           │
└───────┼─────────────┼──────────────┼─────────────┼───────────┘
        │             │              │             │
        │     External Secrets Operator (ESO)     │
        │             │              │             │
        ├─────────────┴──────────────┴─────────────┘
        │
        ▼
┌──────────────────────────────────────────────────────────────┐
│              HashiCorp Vault (HA Cluster)                     │
│                                                                │
│  ┌────────────────────────────────────────────────────────┐  │
│  │              Secrets Engines                            │  │
│  │                                                          │  │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────┐ │  │
│  │  │  KV v2   │  │ Database │  │   PKI    │  │Transit │ │  │
│  │  │ Static   │  │ Dynamic  │  │  Certs   │  │ Encrypt│ │  │
│  │  │ Secrets  │  │  Creds   │  │          │  │        │ │  │
│  │  └──────────┘  └──────────┘  └──────────┘  └────────┘ │  │
│  └────────────────────────────────────────────────────────┘  │
│                                                                │
│  ┌────────────────────────────────────────────────────────┐  │
│  │            Authentication Methods                       │  │
│  │                                                          │  │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌────────┐ │  │
│  │  │Kubernetes│  │  AppRole │  │  LDAP    │  │  JWT   │ │  │
│  │  │   Auth   │  │   Auth   │  │  Auth    │  │  Auth  │ │  │
│  │  └──────────┘  └──────────┘  └──────────┘  └────────┘ │  │
│  └────────────────────────────────────────────────────────┘  │
│                                                                │
│  ┌────────────────────────────────────────────────────────┐  │
│  │                 Policies & ACLs                         │  │
│  │                                                          │  │
│  │  dev-policy  │  staging-policy  │  prod-policy         │  │
│  │  read: allow │  read: allow     │  read: conditional   │  │
│  │  write: allow│  write: limited  │  write: deny         │  │
│  └────────────────────────────────────────────────────────┘  │
└──────────────────────┬───────────────────────────────────────┘
                       │
                       ▼
┌──────────────────────────────────────────────────────────────┐
│                     Backend Databases                         │
│                                                                │
│  ┌──────────┐           ┌──────────┐           ┌──────────┐ │
│  │PostgreSQL│           │  MySQL   │           │  MongoDB │ │
│  │  (Dev)   │           │(Staging) │           │  (Prod)  │ │
│  └──────────┘           └──────────┘           └──────────┘ │
│                                                                │
│  Vault creates/rotates credentials dynamically                │
└──────────────────────────────────────────────────────────────┘

                       Audit & Backup
                              │
┌──────────────┬──────────────┴──────────────┬─────────────────┐
│              │                             │                 │
▼              ▼                             ▼                 ▼
┌────────┐  ┌────────┐  ┌───────────┐  ┌──────────────┐
│ Loki   │  │ S3     │  │ Prometheus│  │ Velero       │
│ Logs   │  │ Backup │  │ Metrics   │  │ K8s Backup   │
└────────┘  └────────┘  └───────────┘  └──────────────┘
```

## Project Requirements

### Functional Requirements

1. **Dynamic Database Credentials**
   - PostgreSQL role with read-only access (TTL: 1 hour)
   - MySQL role with read-write access (TTL: 24 hours)
   - Automatic credential rotation
   - Lease revocation on pod deletion

2. **PKI Certificate Management**
   - Root CA (10-year lifetime, offline)
   - Intermediate CA (5-year lifetime, Vault-managed)
   - Service certificates (90-day lifetime, auto-renew at 60 days)
   - mTLS between services

3. **Encryption-as-a-Service**
   - Encrypt sensitive data before storage
   - Decrypt on retrieval
   - Key rotation without re-encrypting data (BYOK)

4. **GitOps Integration**
   - Sealed Secrets for ArgoCD
   - Secret references in manifests
   - Automatic secret sync

5. **Multi-Environment Separation**
   - Namespace-based isolation (dev, staging, prod)
   - Different policies per environment
   - Prod requires approval for access

### Non-Functional Requirements

- **High Availability**: 3-node Vault cluster with Raft
- **Performance**: Secrets fetch < 100ms
- **Audit**: 100% of secret access logged
- **Backup**: Daily automated backups
- **Recovery**: RPO < 1 hour, RTO < 30 minutes

## Implementation Steps

### Phase 1: Deploy Vault HA Cluster (45 minutes)

#### Step 1: Deploy Vault with Enhanced Configuration

```bash
# Create vault namespace
kubectl create namespace vault-system

# Create custom Vault values
cat <<EOF > vault-ha-values.yaml
global:
  enabled: true
  tlsDisable: false

server:
  image:
    repository: hashicorp/vault
    tag: "1.15.4"
  
  ha:
    enabled: true
    replicas: 3
    raft:
      enabled: true
      setNodeId: true
      config: |
        ui = true
        
        listener "tcp" {
          address = "[::]:8200"
          cluster_address = "[::]:8201"
          tls_cert_file = "/vault/userconfig/vault-tls/tls.crt"
          tls_key_file  = "/vault/userconfig/vault-tls/tls.key"
        }

        storage "raft" {
          path = "/vault/data"
          retry_join {
            leader_api_addr = "https://vault-0.vault-internal:8200"
            leader_ca_cert_file = "/vault/userconfig/vault-tls/ca.crt"
          }
          retry_join {
            leader_api_addr = "https://vault-1.vault-internal:8200"
            leader_ca_cert_file = "/vault/userconfig/vault-tls/ca.crt"
          }
          retry_join {
            leader_api_addr = "https://vault-2.vault-internal:8200"
            leader_ca_cert_file = "/vault/userconfig/vault-tls/ca.crt"
          }
        }

        service_registration "kubernetes" {}

        # Enable audit logging
        log_level = "info"
        log_format = "json"

  dataStorage:
    enabled: true
    size: 20Gi
    storageClass: standard
  
  auditStorage:
    enabled: true
    size: 10Gi

  extraVolumes:
    - type: secret
      name: vault-tls

  extraEnvironmentVars:
    VAULT_CACERT: /vault/userconfig/vault-tls/ca.crt

  resources:
    requests:
      cpu: 500m
      memory: 512Mi
    limits:
      cpu: 1000m
      memory: 1Gi

ui:
  enabled: true
  serviceType: ClusterIP
  externalPort: 8200

injector:
  enabled: true
  resources:
    requests:
      cpu: 50m
      memory: 64Mi
    limits:
      cpu: 100m
      memory: 128Mi
EOF

# Generate TLS certificates for Vault
openssl req -x509 -nodes -newkey rsa:4096 \
  -keyout vault.key \
  -out vault.crt \
  -days 365 \
  -subj "/CN=vault.vault-system.svc.cluster.local" \
  -addext "subjectAltName=DNS:vault,DNS:vault.vault-system,DNS:vault.vault-system.svc,DNS:vault.vault-system.svc.cluster.local,DNS:*.vault-internal"

# Create TLS secret
kubectl create secret generic vault-tls \
  -n vault-system \
  --from-file=tls.crt=vault.crt \
  --from-file=tls.key=vault.key \
  --from-file=ca.crt=vault.crt

# Install Vault
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update
helm install vault hashicorp/vault \
  -n vault-system \
  -f vault-ha-values.yaml \
  --wait

# Verify
kubectl get pods -n vault-system
```

#### Step 2: Initialize and Unseal Vault Cluster

```bash
# Initialize vault-0
kubectl exec -n vault-system vault-0 -- vault operator init \
  -key-shares=5 \
  -key-threshold=3 \
  -format=json | tee vault-init.json

# Extract keys
export VAULT_UNSEAL_KEY_1=$(cat vault-init.json | jq -r '.unseal_keys_b64[0]')
export VAULT_UNSEAL_KEY_2=$(cat vault-init.json | jq -r '.unseal_keys_b64[1]')
export VAULT_UNSEAL_KEY_3=$(cat vault-init.json | jq -r '.unseal_keys_b64[2]')
export VAULT_ROOT_TOKEN=$(cat vault-init.json | jq -r '.root_token')

# Store securely (simulate with K8s secret)
kubectl create secret generic vault-unseal-keys \
  -n vault-system \
  --from-literal=key1=$VAULT_UNSEAL_KEY_1 \
  --from-literal=key2=$VAULT_UNSEAL_KEY_2 \
  --from-literal=key3=$VAULT_UNSEAL_KEY_3 \
  --from-literal=root-token=$VAULT_ROOT_TOKEN

# Unseal vault-0
for key in $VAULT_UNSEAL_KEY_1 $VAULT_UNSEAL_KEY_2 $VAULT_UNSEAL_KEY_3; do
  kubectl exec -n vault-system vault-0 -- vault operator unseal $key
done

# Join vault-1 and vault-2 to Raft cluster
kubectl exec -n vault-system vault-1 -- vault operator raft join \
  -leader-ca-cert="$(cat vault.crt)" \
  https://vault-0.vault-internal:8200

kubectl exec -n vault-system vault-2 -- vault operator raft join \
  -leader-ca-cert="$(cat vault.crt)" \
  https://vault-0.vault-internal:8200

# Unseal vault-1 and vault-2
for pod in vault-1 vault-2; do
  for key in $VAULT_UNSEAL_KEY_1 $VAULT_UNSEAL_KEY_2 $VAULT_UNSEAL_KEY_3; do
    kubectl exec -n vault-system $pod -- vault operator unseal $key
  done
done

# Verify cluster
kubectl exec -n vault-system vault-0 -- vault operator raft list-peers
kubectl exec -n vault-system vault-0 -- vault status
```

#### Step 3: Enable Audit Logging

```bash
# Login to Vault
kubectl exec -n vault-system vault-0 -- vault login $VAULT_ROOT_TOKEN

# Enable file audit device
kubectl exec -n vault-system vault-0 -- vault audit enable file \
  file_path=/vault/audit/audit.log

# Verify
kubectl exec -n vault-system vault-0 -- vault audit list
```

### Phase 2: Dynamic Database Credentials (90 minutes)

#### Step 4: Deploy PostgreSQL and MySQL

```bash
# PostgreSQL
kubectl create namespace databases

cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: postgres-admin
  namespace: databases
stringData:
  username: postgres
  password: rootpassword123
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgres
  namespace: databases
spec:
  serviceName: postgres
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
        image: postgres:14-alpine
        ports:
        - containerPort: 5432
        env:
        - name: POSTGRES_PASSWORD
          valueFrom:
            secretKeyRef:
              name: postgres-admin
              key: password
        - name: PGDATA
          value: /var/lib/postgresql/data/pgdata
        volumeMounts:
        - name: data
          mountPath: /var/lib/postgresql/data
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 5Gi
---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: databases
spec:
  selector:
    app: postgres
  ports:
  - port: 5432
    targetPort: 5432
EOF

# MySQL
cat <<EOF | kubectl apply -f -
apiversion: v1
kind: Secret
metadata:
  name: mysql-admin
  namespace: databases
stringData:
  root-password: rootpassword123
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: mysql
  namespace: databases
spec:
  serviceName: mysql
  replicas: 1
  selector:
    matchLabels:
      app: mysql
  template:
    metadata:
      labels:
        app: mysql
    spec:
      containers:
      - name: mysql
        image: mysql:8.0
        ports:
        - containerPort: 3306
        env:
        - name: MYSQL_ROOT_PASSWORD
          valueFrom:
            secretKeyRef:
              name: mysql-admin
              key: root-password
        volumeMounts:
        - name: data
          mountPath: /var/lib/mysql
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 5Gi
---
apiVersion: v1
kind: Service
metadata:
  name: mysql
  namespace: databases
spec:
  selector:
    app: mysql
  ports:
  - port: 3306
    targetPort: 3306
EOF

# Wait for databases
kubectl wait --for=condition=ready pod -l app=postgres -n databases --timeout=300s
kubectl wait --for=condition=ready pod -l app=mysql -n databases --timeout=300s
```

#### Step 5: Configure Vault Database Secrets Engine for PostgreSQL

```bash
# Enable database secrets engine
kubectl exec -n vault-system vault-0 -- vault secrets enable -path=database database

# Configure PostgreSQL connection
kubectl exec -n vault-system vault-0 -- vault write database/config/postgres \
  plugin_name=postgresql-database-plugin \
  allowed_roles="readonly,readwrite" \
  connection_url="postgresql://{{username}}:{{password}}@postgres.databases.svc.cluster.local:5432/postgres?sslmode=disable" \
  username="postgres" \
  password="rootpassword123"

# Create readonly role (1 hour TTL)
kubectl exec -n vault-system vault-0 -- vault write database/roles/readonly \
  db_name=postgres \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; \
      GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
  default_ttl="1h" \
  max_ttl="24h"

# Create readwrite role (24 hour TTL)
kubectl exec -n vault-system vault-0 -- vault write database/roles/readwrite \
  db_name=postgres \
  creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; \
      GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
  default_ttl="24h" \
  max_ttl="72h"

# Test credential generation
kubectl exec -n vault-system vault-0 -- vault read database/creds/readonly
```

#### Step 6: Configure MySQL Dynamic Credentials

```bash
# Configure MySQL connection
kubectl exec -n vault-system vault-0 -- vault write database/config/mysql \
  plugin_name=mysql-database-plugin \
  allowed_roles="app" \
  connection_url="{{username}}:{{password}}@tcp(mysql.databases.svc.cluster.local:3306)/" \
  username="root" \
  password="rootpassword123"

# Create app role
kubectl exec -n vault-system vault-0 -- vault write database/roles/app \
  db_name=mysql \
  creation_statements="CREATE USER '{{name}}'@'%' IDENTIFIED BY '{{password}}'; \
      GRANT SELECT, INSERT, UPDATE, DELETE ON *.* TO '{{name}}'@'%';" \
  default_ttl="1h" \
  max_ttl="24h"

# Test
kubectl exec -n vault-system vault-0 -- vault read database/creds/app
```

### Phase 3: PKI Certificate Management (90 minutes)

#### Step 7: Create Root CA (Offline - for simulation)

```bash
# Enable PKI secrets engine for root CA
kubectl exec -n vault-system vault-0 -- vault secrets enable -path=pki pki

# Tune max lease TTL to 10 years
kubectl exec -n vault-system vault-0 -- vault secrets tune -max-lease-ttl=87600h pki

# Generate root CA
kubectl exec -n vault-system vault-0 -- vault write -field=certificate pki/root/generate/internal \
  common_name="DataCorp Root CA" \
  issuer_name="root-ca" \
  ttl=87600h > root_ca.crt

# Configure CA and CRL URLs
kubectl exec -n vault-system vault-0 -- vault write pki/config/urls \
  issuing_certificates="https://vault.vault-system.svc.cluster.local:8200/v1/pki/ca" \
  crl_distribution_points="https://vault.vault-system.svc.cluster.local:8200/v1/pki/crl"
```

#### Step 8: Create Intermediate CA

```bash
# Enable PKI for intermediate CA
kubectl exec -n vault-system vault-0 -- vault secrets enable -path=pki_int pki

# Tune to 5 years
kubectl exec -n vault-system vault-0 -- vault secrets tune -max-lease-ttl=43800h pki_int

# Generate intermediate CSR
kubectl exec -n vault-system vault-0 -- vault write -format=json pki_int/intermediate/generate/internal \
  common_name="DataCorp Intermediate CA" \
  issuer_name="intermediate-ca" \
  | jq -r '.data.csr' > pki_intermediate.csr

# Sign intermediate with root
kubectl exec -n vault-system vault-0 -- vault write -format=json pki/root/sign-intermediate \
  issuer_ref="root-ca" \
  csr=@pki_intermediate.csr \
  format=pem_bundle \
  ttl=43800h \
  | jq -r '.data.certificate' > intermediate.cert.pem

# Import signed certificate
kubectl exec -n vault-system vault-0 -- vault write pki_int/intermediate/set-signed \
  certificate=@intermediate.cert.pem

# Configure URLs for intermediate
kubectl exec -n vault-system vault-0 -- vault write pki_int/config/urls \
  issuing_certificates="https://vault.vault-system.svc.cluster.local:8200/v1/pki_int/ca" \
  crl_distribution_points="https://vault.vault-system.svc.cluster.local:8200/v1/pki_int/crl"
```

#### Step 9: Create PKI Role for Service Certificates

```bash
# Create role for service certificates (90-day TTL)
kubectl exec -n vault-system vault-0 -- vault write pki_int/roles/service-cert \
  issuer_ref="intermediate-ca" \
  allowed_domains="svc.cluster.local" \
  allow_subdomains=true \
  max_ttl="2160h" \
  ttl="2160h"

# Test certificate issuance
kubectl exec -n vault-system vault-0 -- vault write pki_int/issue/service-cert \
  common_name="test.default.svc.cluster.local" \
  ttl="24h"
```

### Phase 4: Encryption-as-a-Service (60 minutes)

#### Step 10: Enable Transit Secrets Engine

```bash
# Enable transit engine
kubectl exec -n vault-system vault-0 -- vault secrets enable transit

# Create encryption key
kubectl exec -n vault-system vault-0 -- vault write -f transit/keys/customer-data

# Enable automatic key rotation (every 30 days)
kubectl exec -n vault-system vault-0 -- vault write transit/keys/customer-data/config \
  auto_rotate_period=720h

# Test encryption
kubectl exec -n vault-system vault-0 -- vault write transit/encrypt/customer-data \
  plaintext=$(echo "sensitive data" | base64)

# Test decryption
CIPHERTEXT=$(kubectl exec -n vault-system vault-0 -- vault write -field=ciphertext transit/encrypt/customer-data plaintext=$(echo "sensitive data" | base64))
kubectl exec -n vault-system vault-0 -- vault write -field=plaintext transit/decrypt/customer-data \
  ciphertext=$CIPHERTEXT | base64 -d
```

### Phase 5: Multi-Environment Setup (90 minutes)

#### Step 11: Create Environment Namespaces

```bash
for env in dev staging prod; do
  kubectl create namespace app-$env
  kubectl label namespace app-$env environment=$env
done
```

#### Step 12: Configure KV v2 Secrets per Environment

```bash
# Enable KV v2 for each environment
for env in dev staging prod; do
  kubectl exec -n vault-system vault-0 -- vault secrets enable -path=secret/$env kv-v2
done

# Populate secrets
kubectl exec -n vault-system vault-0 -- vault kv put secret/dev/app \
  db_connection="postgresql://localhost:5432/dev" \
  api_key="dev-api-key-12345"

kubectl exec -n vault-system vault-0 -- vault kv put secret/staging/app \
  db_connection="postgresql://db.staging:5432/staging" \
  api_key="staging-api-key-67890"

kubectl exec -n vault-system vault-0 -- vault kv put secret/prod/app \
  db_connection="postgresql://db.prod:5432/prod" \
  api_key="prod-api-key-abcde"
```

#### Step 13: Create Environment-Specific Policies

```bash
# Dev policy (full access)
kubectl exec -n vault-system vault-0 -- vault policy write dev-policy - <<EOF
path "secret/data/dev/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}
path "database/creds/readonly" {
  capabilities = ["read"]
}
path "transit/encrypt/customer-data" {
  capabilities = ["update"]
}
path "transit/decrypt/customer-data" {
  capabilities = ["update"]
}
EOF

# Staging policy (read/write secrets, dynamic creds)
kubectl exec -n vault-system vault-0 -- vault policy write staging-policy - <<EOF
path "secret/data/staging/*" {
  capabilities = ["read", "list"]
}
path "database/creds/readwrite" {
  capabilities = ["read"]
}
path "pki_int/issue/service-cert" {
  capabilities = ["create", "update"]
}
EOF

# Prod policy (read-only secrets, require MFA)
kubectl exec -n vault-system vault-0 -- vault policy write prod-policy - <<EOF
path "secret/data/prod/*" {
  capabilities = ["read"]
}
path "database/creds/readonly" {
  capabilities = ["read"]
}
path "pki_int/issue/service-cert" {
  capabilities = ["create"]
}
EOF
```

#### Step 14: Configure Kubernetes Auth per Environment

```bash
# Enable Kubernetes auth
kubectl exec -n vault-system vault-0 -- vault auth enable kubernetes

# Configure Kubernetes auth
SA_JWT_TOKEN=$(kubectl get secret -n vault-system \
  $(kubectl get sa vault -n vault-system -o jsonpath='{.secrets[0].name}') \
  -o json path='{.data.token}' | base64 -d)

kubectl exec -n vault-system vault-0 -- vault write auth/kubernetes/config \
  kubernetes_host="https://kubernetes.default.svc:443" \
  kubernetes_ca_cert=@/var/run/secrets/kubernetes.io/serviceaccount/ca.crt

# Create role for each environment
for env in dev staging prod; do
  kubectl create serviceaccount app-sa -n app-$env
  
  kubectl exec -n vault-system vault-0 -- vault write auth/kubernetes/role/$env \
    bound_service_account_names="app-sa" \
    bound_service_account_namespaces="app-$env" \
    policies="$env-policy" \
    ttl=1h
done
```

### Phase 6: External Secrets Operator Integration (60 minutes)

#### Step 15: Deploy External Secrets Operator

```bash
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

helm install external-secrets external-secrets/external-secrets \
  -n vault-system \
  --wait

kubectl get pods -n vault-system -l app.kubernetes.io/name=external-secrets
```

#### Step 16: Create SecretStores per Environment

```bash
for env in dev staging prod; do
  cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-backend
  namespace: app-$env
spec:
  provider:
    vault:
      server: "https://vault.vault-system.svc.cluster.local:8200"
      path: "secret"
      version: "v2"
      caBundle: "$(cat vault.crt | base64)"
      auth:
        kubernetes:
          mountPath: "kubernetes"
          role: "$env"
          serviceAccountRef:
            name: "app-sa"
EOF
done
```

#### Step 17: Create ExternalSecrets for Static Secrets

```bash
for env in dev staging prod; do
  cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: app-config
  namespace: app-$env
spec:
  refreshInterval: 15m
  secretStoreRef:
    name: vault-backend
    kind: SecretStore
  target:
    name: app-config
    creationPolicy: Owner
  data:
  - secretKey: db_connection
    remoteRef:
      key: $env/app
      property: db_connection
  - secretKey: api_key
    remoteRef:
      key: $env/app
      property: api_key
EOF
done

# Verify secrets created
kubectl get externalsecret -A
kubectl get secret app-config -n app-dev -o yaml
```

#### Step 18: Create ExternalSecrets for Dynamic Database Credentials

```bash
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: SecretStore
metadata:
  name: vault-database
  namespace: app-dev
spec:
  provider:
    vault:
      server: "https://vault.vault-system.svc.cluster.local:8200"
      path: "database"
      caBundle: "$(cat vault.crt | base64)"
      auth:
        kubernetes:
          mountPath: "kubernetes"
          role: "dev"
          serviceAccountRef:
            name: "app-sa"
---
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: postgres-dynamic-creds
  namespace: app-dev
spec:
  refreshInterval: 30m  # Refresh before 1h TTL expires
  secretStoreRef:
    name: vault-database
    kind: SecretStore
  target:
    name: postgres-creds
    creationPolicy: Owner
  dataFrom:
  - extract:
      key: creds/readonly  # Dynamic credentials endpoint
EOF

# Verify dynamic credentials
kubectl get secret postgres-creds -n app-dev -o yaml
```

### Phase 7: GitOps Integration with Sealed Secrets (60 minutes)

#### Step 19: Deploy Sealed Secrets Controller

```bash
helm repo add sealed-secrets https://bitnami-labs.github.io/sealed-secrets
helm repo update

helm install sealed-secrets sealed-secrets/sealed-secrets \
  -n kube-system \
  --wait

# Get public key
kubeseal --fetch-cert \
  --controller-namespace=kube-system \
  --controller-name=sealed-secrets > sealed-secrets-public.pem
```

#### Step 20: Create Workflow for Sealing Vault Secrets

```bash
# Example: Seal a secret from Vault
# 1. Read secret from Vault
kubectl exec -n vault-system vault-0 -- vault kv get -format=json secret/dev/app | \
  jq -r '.data.data | to_entries | map("  \(.key): \(.value | @base64)") | join("\n")' > secret-data.txt

# 2. Create Kubernetes secret manifest
cat <<EOF > unsealed-secret.yaml
apiVersion: v1
kind: Secret
metadata:
  name: app-config-sealed
  namespace: app-dev
type: Opaque
data:
$(cat secret-data.txt)
EOF

# 3. Seal the secret
kubeseal -f unsealed-secret.yaml -w sealed-secret.yaml \
  --cert sealed-secrets-public.pem

# 4. Commit sealed-secret.yaml to Git (safe to commit)
# 5. ArgoCD applies sealed-secret.yaml
kubectl apply -f sealed-secret.yaml

# Verify unsealing
kubectl get secret app-config-sealed -n app-dev
```

### Phase 8: Monitoring and Auditing (60 minutes)

#### Step 21: Export Audit Logs to Loki

```bash
# Deploy Promtail to collect Vault audit logs
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: promtail-config
  namespace: vault-system
data:
  promtail.yaml: |
    server:
      http_listen_port: 9080

    clients:
      - url: http://loki.monitoring.svc.cluster.local:3100/loki/api/v1/push

    positions:
      filename: /tmp/positions.yaml

    scrape_configs:
      - job_name: vault-audit
        static_configs:
        - targets:
            - localhost
          labels:
            job: vault-audit
            __path__: /vault/audit/*.log
---
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: promtail
  namespace: vault-system
spec:
  selector:
    matchLabels:
      app: promtail
  template:
    metadata:
      labels:
        app: promtail
    spec:
      containers:
      - name: promtail
        image: grafana/promtail:2.9.3
        args:
        - -config.file=/etc/promtail/promtail.yaml
        volumeMounts:
        - name: config
          mountPath: /etc/promtail
        - name: vault-audit
          mountPath: /vault/audit
      volumes:
      - name: config
        configMap:
          name: promtail-config
      - name: vault-audit
        persistentVolumeClaim:
          claimName: vault-vault-0-audit  # Match your Vault PVC
EOF
```

#### Step 22: Create Grafana Dashboard for Secrets Access

```bash
# Create Prometheus ServiceMonitor for Vault metrics
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: vault-metrics
  namespace: vault-system
  labels:
    app.kubernetes.io/name: vault
spec:
  selector:
    app.kubernetes.io/name: vault
  ports:
  - name: metrics
    port: 8200
    targetPort: 8200
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: vault
  namespace: vault-system
spec:
  selector:
    matchLabels:
      app.kubernetes.io/name: vault
  endpoints:
  - port: metrics
    path: /v1/sys/metrics
    params:
      format: ['prometheus']
    interval: 30s
EOF
```

### Phase 9: Backup and Disaster Recovery (60 minutes)

#### Step 23: Automated Vault Backup

```bash
# Create backup script
cat <<EOF > vault-backup.sh
#!/bin/bash
BACKUP_DIR="/backups/vault"
TIMESTAMP=\$(date +%Y%m%d-%H%M%S)
BACKUP_FILE="\$BACKUP_DIR/vault-snapshot-\$TIMESTAMP.snap"

# Create backup directory
mkdir -p \$BACKUP_DIR

# Take Raft snapshot
kubectl exec -n vault-system vault-0 -- vault operator raft snapshot save /tmp/vault.snap

# Copy snapshot from pod
kubectl cp vault-system/vault-0:/tmp/vault.snap \$BACKUP_FILE

# Upload to S3 (optional)
# aws s3 cp \$BACKUP_FILE s3://vault-backups/

# Keep only last 7 days
find \$BACKUP_DIR -name "vault-snapshot-*.snap" -mtime +7 -delete

echo "Backup completed: \$BACKUP_FILE"
EOF

chmod +x vault-backup.sh

# Create CronJob for daily backups
cat <<EOF | kubectl apply -f-
apiVersion: batch/v1
kind: CronJob
metadata:
  name: vault-backup
  namespace: vault-system
spec:
  schedule: "0 2 * * *"  # 2 AM daily
  jobTemplate:
    spec:
      template:
        spec:
          serviceAccountName: vault
          containers:
          - name: backup
            image: bitnami/kubectl:latest
            command:
            - /bin/bash
            - -c
            - |
              kubectl exec vault-0 -n vault-system -- vault operator raft snapshot save /tmp/backup.snap
              kubectl cp vault-system/vault-0:/tmp/backup.snap /backups/vault-\$(date +%Y%m%d).snap
            volumeMounts:
            - name: backups
              mountPath: /backups
          volumes:
          - name: backups
            persistentVolumeClaim:
              claimName: vault-backups
          restartPolicy: OnFailure
EOF
```

#### Step 24: Test Disaster Recovery

```bash
# Simulate disaster - delete Vault cluster
kubectl delete statefulset vault -n vault-system

# Restore from backup
# 1. Redeploy Vault
helm install vault hashicorp/vault -n vault-system -f vault-ha-values.yaml

# 2. Initialize new cluster
kubectl exec -n vault-system vault-0 -- vault operator init -key-shares=1 -key-threshold=1

# 3. Unseal
kubectl exec -n vault-system vault-0 -- vault operator unseal <unseal_key>

# 4. Restore snapshot
kubectl exec -n vault-system vault-0 -- vault operator raft snapshot restore -force /tmp/backup.snap

# 5. Verify data
kubectl exec -n vault-system vault-0 -- vault kv get secret/dev/app
```

### Phase 10: Deploy Sample Application (45 minutes)

#### Step 25: Deploy App with Dynamic Creds and mTLS

```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: data-api
  namespace: app-dev
spec:
  replicas: 2
  selector:
    matchLabels:
      app: data-api
  template:
    metadata:
      labels:
        app: data-api
      annotations:
        vault.hashicorp.com/agent-inject: "true"
        vault.hashicorp.com/role: "dev"
        vault.hashicorp.com/agent-inject-secret-db-creds: "database/creds/readonly"
        vault.hashicorp.com/agent-inject-template-db-creds: |
          {{- with secret "database/creds/readonly" -}}
          export DB_USERNAME="{{ .Data.username }}"
          export DB_PASSWORD="{{ .Data.password }}"
          export DB_HOST="postgres.databases.svc.cluster.local"
          export DB_PORT="5432"
          {{- end -}}
        vault.hashicorp.com/agent-inject-secret-cert: "pki_int/issue/service-cert"
        vault.hashicorp.com/agent-inject-template-cert: |
          {{- with secret "pki_int/issue/service-cert" "common_name=data-api.app-dev.svc.cluster.local" -}}
          {{ .Data.certificate }}
          {{- end -}}
        vault.hashicorp.com/agent-inject-secret-key: "pki_int/issue/service-cert"
        vault.hashicorp.com/agent-inject-template-key: |
          {{- with secret "pki_int/issue/service-cert" "common_name=data-api.app-dev.svc.cluster.local" -}}
          {{ .Data.private_key }}
          {{- end -}}
    spec:
      serviceAccountName: app-sa
      containers:
      - name: app
        image: nginx:alpine
        ports:
        - containerPort: 8080
        env:
        - name: APP_ENV
          value: "dev"
        volumeMounts:
        - name: secrets
          mountPath: /vault/secrets
      volumes:
      - name: secrets
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: data-api
  namespace: app-dev
spec:
  selector:
    app: data-api
  ports:
  - port: 443
    targetPort: 8080
EOF

# Verify Vault agent injection
kubectl get pods -n app-dev
kubectl exec -n app-dev $(kubectl get pod -n app-dev -l app=data-api -o jsonpath='{.items[0].metadata.name}') -c vault-agent -- cat /vault/secrets/db-creds
```

## Project Deliverables

### Required Documentation

1. **Architecture Diagram** - Complete secrets management architecture
2. **Vault Configuration Guide** - All engines, policies, roles
3. **Dynamic Credentials Workflow** - Step-by-step credential lifecycle
4. **PKI Certificate Management** - CA hierarchy, issuance, renewal
5. **Disaster Recovery Plan** - Backup and restore procedures
6. **Security Audit Report** - Access logs, policy compliance
7. **GitOps Integration Guide** - Sealed Secrets workflow

### Code Deliverables

1. Vault HA deployment manifests
2. Database engine configurations
** 3. PKI role definitions
4. Transit encryption examples
5. External Secrets configurations
6. Backup automation scripts
7. Monitoring dashboards

### Validation Checklist

- [ ] Vault 3-node cluster running and healthy
- [ ] All secrets engines enabled and configured
- [ ] Dynamic PostgreSQL credentials working (1h TTL)
- [ ] Dynamic MySQL credentials working
- [ ] PKI intermediate CA issuing certificates
- [ ] Transit encryption/decryption functional
- [ ] External Secrets syncing from Vault
- [ ] Sealed Secrets integrated with GitOps
- [ ] Audit logs flowing to Loki
- [ ] Automated backups running daily
- [ ] Disaster recovery tested successfully

## Advanced Challenges

### Challenge 1: Auto-Unseal with Cloud KMS

Configure Vault to automatically unseal using:
- AWS KMS
- Google Cloud KMS  
- Azure Key Vault

### Challenge 2: OIDC Authentication

Add OIDC authentication provider:
- Integrate with GitHub, Google, or Okta
- Map OIDC groups to Vault policies
- Enable MFA

### Challenge 3: Namespace-Based Multi-Tenancy

Use Vault namespaces for isolation:
- Tenant A namespace
- Tenant B namespace
- Separate policies, secrets engines per tenant

### Challenge 4: Secrets Rotation Automation

Build automated rotation system:
- Detect secrets nearing expiration
- Auto-rotate and udpate apps
- Zero-downtime rotation

### Challenge 5: Compliance Reporting

Generate compliance reports:
- SOC 2 evidence collection
- PCI-DSS secrets management
- automated audit log analysis
- policy drift detection

## Troubleshooting Guide

### Issue: Vault sealed after pod restart

**Diagnosis**:
```bash
kubectl exec -n vault-system vault-0 -- vault status
```

**Solution**: Implement auto-unseal with cloud KMS or K8s secrets

### Issue: External Secret not syncing

**Diagnosis**:
```bash
kubectl describe externalsecret <name> -n <namespace>
kubectl logs -n vault-system -l app.kubernetes.io/name=external-secrets
```

**Solution**: Check SecretStore auth, Vault policy, network connectivity

### Issue: Dynamic credentials expiring too fast

**Diagnosis**:
```bash
kubectl exec -n vault-system vault-0 -- vault read database/roles/readonly
```

**Solution**: Increase `default_ttl` and `max_ttl` for role

### Issue: PKI certificate validation failing

**Diagnosis**:
```bash
openssl verify -CAfile ca.crt cert.crt
```

**Solution**: Ensure full chain present, check expiration

## Cleanup

```bash
# Delete applications
kubectl delete namespace app-dev app-staging app-prod databases

# Uninstall External Secrets
helm uninstall external-secrets -n vault-system

# Uninstall Sealed Secrets
helm uninstall sealed-secrets -n kube-system

# Uninstall Vault
helm uninstall vault -n vault-system

# Delete namespace
kubectl delete namespace vault-system
```

## Key Learnings

1. **Dynamic credentials** reduce attack surface (short-lived)
2. **PKI automation** eliminates manual certificate management
3. **Encryption-as-a-service** centralizes key management
4. **GitOps + Sealed Secrets** enables secure CD
5. **HA Vault** critical for production
6. **Backup/restore** must be tested regularly
7. **Audit logs** essential for compliance

## Integration with Other Modules

- **Module 02 (Networking)**: mTLS with Vault-issued certificates
- **Module 04 (Observability)**: Metrics and audit log dashboards
- **Module 05 (Service Mesh)**: Istio integration with Vault CA
- **Module 06 (GitOps)**: ArgoCD with Sealed Secrets

## Next Steps

1. Implement secret rotation automation
2. Add OIDC authentication
3. Deploy Vault in multi-region setup
4. Integrate with CI/CD pipelines
5. Build self-service secrets portal

## References

- [Vault on Kubernetes Guide](https://developer.hashicorp.com/vault/tutorials/kubernetes)
- [External Secrets Operator Docs](https://external-secrets.io)
- [Vault Database Secrets Engine](https://developer.hashicorp.com/vault/docs/secrets/databases)
- [Vault PKI Secrets Engine](https://developer.hashicorp.com/vault/docs/secrets/pki)
- [Sealed Secrets](https://github.com/bitnami-labs/sealed-secrets)
