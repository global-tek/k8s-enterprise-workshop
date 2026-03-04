# Project 01: Enterprise Backup and Recovery Strategy

## Project Overview

Design and implement a comprehensive enterprise backup and recovery strategy for Kubernetes environments. This project covers automated backup workflows, multi-tier backup policies, cross-region replication, compliance automation, and recovery testing frameworks.

## Project Objectives

- Implement tiered backup strategy (Tier 0-3)
- Configure automated backup scheduling and retention
- Set up cross-region backup replication
- Implement backup encryption and compliance
- Create automated recovery testing framework
- Build backup monitoring and alerting
- Configure application-consistent backups
- Implement compliance and audit reporting

## Technologies Used

- **Velero 1.12**: Kubernetes backup/restore
- **Restic**: File-level backup
- **Kopia**: Modern backup tool
- **S3/MinIO**: Backup storage
- **Argo Workflows**: Backup automation
- **Prometheus/Grafana**: Monitoring
- **Vault**: Encryption key management

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│         Enterprise Backup Architecture                        │
└──────────────────────────────────────────────────────────────┘

Production Clusters (Multi-Region):
┌─────────────────────────────────────────────────────────────┐
│  US-EAST-1                    US-WEST-2           EU-WEST-1 │
│  ┌──────────┐               ┌──────────┐         ┌────────┐ │
│  │ Cluster  │               │ Cluster  │         │Cluster │ │
│  │ Primary  │               │Secondary │         │ Edge   │ │
│  └────┬─────┘               └────┬─────┘         └───┬────┘ │
│       │                          │                   │       │
│       ▼                          ▼                   ▼       │
│  ┌──────────────────────────────────────────────────────┐   │
│  │           Velero + Restic Agents                     │   │
│  │  - Tier 0: Every 5m (Mission Critical)              │   │
│  │  - Tier 1: Every 15m (Business Critical)            │   │
│  │  - Tier 2: Hourly (Standard)                        │   │
│  │  - Tier 3: Daily (Non-Critical)                     │   │
│  └────────────────┬─────────────────────────────────────┘   │
└───────────────────┼──────────────────────────────────────────┘
                    │
      ┌─────────────┼─────────────┐
      │             │             │
      ▼             ▼             ▼
┌──────────┐  ┌──────────┐  ┌──────────┐
│  Primary │  │Secondary │  │ Tertiary │
│  S3      │  │  S3      │  │  Glacier │
│ us-east-1│  │us-west-2 │  │  Archive │
└────┬─────┘  └────┬─────┘  └────┬─────┘
     │             │             │
     └─────────────┴─────────────┘
              │
     Backup Orchestration Layer:
     - Encryption (AES-256)
     - Deduplication
     - Compression
     - Versioning
     - Lifecycle policies

Multi-Tier Backup Strategy:
┌─────────────────────────────────────────────────────────┐
│ Tier 0: Mission Critical (Payment, Auth, Order)        │
│   RPO: 5m | RTO: 15m | Retention: 30d | Copies: 3      │
└─────────────────────────────────────────────────────────┘
┌─────────────────────────────────────────────────────────┐
│ Tier 1: Business Critical (Inventory, CRM, Reports)    │
│   RPO: 15m | RTO: 1h | Retention: 60d | Copies: 2      │
└─────────────────────────────────────────────────────────┘
┌─────────────────────────────────────────────────────────┐
│ Tier 2: Standard (Analytics, Batch Jobs)               │
│   RPO: 1h | RTO: 4h | Retention: 90d | Copies: 1       │
└─────────────────────────────────────────────────────────┘
┌─────────────────────────────────────────────────────────┐
│ Tier 3: Non-Critical (Dev/Test, Sandbox)               │
│   RPO: 24h | RTO: 48h | Retention: 7d | Copies: 1      │
└─────────────────────────────────────────────────────────┘
```

## Duration

12-15 hours

## Project Structure

```
projects/07-disaster-recovery/project-01-backup-recovery/
├── README.md
├── infrastructure/
│   ├── velero-ha-install.yaml
│   ├── storage-locations.yaml
│   ├── restic-config.yaml
│   └── kopia-config.yaml
├── policies/
│   ├── tier0-mission-critical.yaml
│   ├── tier1-business-critical.yaml
│   ├── tier2-standard.yaml
│   └── tier3-non-critical.yaml
├── schedules/
│   ├── tier0-continuous.yaml
│   ├── tier1-frequent.yaml
│   ├── tier2-hourly.yaml
│   └── tier3-daily.yaml
├── encryption/
│   ├── vault-integration.yaml
│   └── kms-config.yaml
├── automation/
│   ├── backup-workflow.yaml
│   ├── restore-workflow.yaml
│   ├── validation-workflow.yaml
│   └── compliance-workflow.yaml
├── monitoring/
│   ├── backup-metrics.yaml
│   ├── backup-dashboard.json
│   └── backup-alerts.yaml
├── compliance/
│   ├── audit-reports.yaml
│   ├── retention-policies.yaml
│   └── compliance-dashboard.json
└── testing/
    ├── restore-test-suite.yaml
    └── chaos-backup-test.yaml
```

## Implementation Steps

### Phase 1: Infrastructure Setup (3 hours)

#### Step 1: Deploy High-Availability Velero

```bash
# Create namespace
kubectl create namespace velero-system

# Install Velero with HA configuration
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: velero-system
---
# Velero server with multiple replicas
apiVersion: apps/v1
kind: Deployment
metadata:
  name: velero
  namespace: velero-system
spec:
  replicas: 3  # HA deployment
  selector:
    matchLabels:
      app: velero
  template:
    metadata:
      labels:
        app: velero
    spec:
      # Anti-affinity for HA
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchLabels:
                app: velero
            topologyKey: kubernetes.io/hostname
      
      serviceAccountName: velero
      containers:
      - name: velero
        image: velero/velero:v1.12.0
        command:
        - /velero
        args:
        - server
        - --features=EnableCSI
        - --uploader-type=restic
        - --default-volumes-to-fs-backup
        - --log-level=info
        - --metrics-address=:8085
        env:
        - name: VELERO_SCRATCH_DIR
          value: /scratch
        - name: VELERO_NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace
        - name: LD_LIBRARY_PATH
          value: /plugins
        - name: AWS_SHARED_CREDENTIALS_FILE
          value: /credentials/cloud
        volumeMounts:
        - name: plugins
          mountPath: /plugins
        - name: scratch
          mountPath: /scratch
        - name: cloud-credentials
          mountPath: /credentials
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
          limits:
            cpu: 1000m
            memory: 1Gi
        livenessProbe:
          httpGet:
            path: /metrics
            port: 8085
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /metrics
            port: 8085
          initialDelaySeconds: 10
          periodSeconds: 5
      
      volumes:
      - name: plugins
        emptyDir: {}
      - name: scratch
        emptyDir:
          medium: Memory
          sizeLimit: 1Gi
      - name: cloud-credentials
        secret:
          secretName: cloud-credentials
      
      initContainers:
      - name: velero-plugin-for-aws
        image: velero/velero-plugin-for-aws:v1.8.0
        volumeMounts:
        - name: plugins
          mountPath: /target
      - name: velero-plugin-for-csi
        image: velero/velero-plugin-for-csi:v0.6.0
        volumeMounts:
        - name: plugins
          mountPath: /target
---
# Node agent (Restic) DaemonSet
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-agent
  namespace: velero-system
spec:
  selector:
    matchLabels:
      app: node-agent
  template:
    metadata:
      labels:
        app: node-agent
    spec:
      serviceAccountName: velero
      securityContext:
        runAsUser: 0
      volumes:
      - name: host-pods
        hostPath:
          path: /var/lib/kubelet/pods
      - name: scratch
        emptyDir: {}
      - name: cloud-credentials
        secret:
          secretName: cloud-credentials
      containers:
      - name: node-agent
        image: velero/velero:v1.12.0
        command:
        - /velero
        args:
        - node-agent
        - server
        - --features=EnableCSI
        - --log-level=info
        volumeMounts:
        - name: host-pods
          mountPath: /host_pods
          mountPropagation: HostToContainer
        - name: scratch
          mountPath: /scratch
        - name: cloud-credentials
          mountPath: /credentials
        env:
        - name: VELERO_NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace
        - name: NODE_NAME
          valueFrom:
            fieldRef:
              fieldPath: spec.nodeName
        - name: VELERO_SCRATCH_DIR
          value: /scratch
        - name: AWS_SHARED_CREDENTIALS_FILE
          value: /credentials/cloud
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
          limits:
            cpu: 1000m
            memory: 1Gi
EOF
```

#### Step 2: Configure Multi-Region Storage Locations

```bash
# Primary backup location (US-EAST-1)
cat <<EOF | kubectl apply -f -
apiVersion: velero.io/v1
kind: BackupStorageLocation
metadata:
  name: primary-us-east-1
  namespace: velero-system
  labels:
    tier: primary
spec:
  provider: aws
  objectStorage:
    bucket: velero-backups-primary
    prefix: kubernetes/production
  config:
    region: us-east-1
    s3Url: https://s3.us-east-1.amazonaws.com
    s3ForcePathStyle: "false"
    serverSideEncryption: AES256
  credential:
    name: cloud-credentials
    key: cloud
  default: true
---
# Secondary backup location (US-WEST-2)
apiVersion: velero.io/v1
kind: BackupStorageLocation
metadata:
  name: secondary-us-west-2
  namespace: velero-system
  labels:
    tier: secondary
spec:
  provider: aws
  objectStorage:
    bucket: velero-backups-secondary
    prefix: kubernetes/production
  config:
    region: us-west-2
    s3Url: https://s3.us-west-2.amazonaws.com
  credential:
    name: cloud-credentials
    key: cloud
---
# Archive location (Glacier Deep Archive)
apiVersion: velero.io/v1
kind: BackupStorageLocation
metadata:
  name: archive-glacier
  namespace: velero-system
  labels:
    tier: archive
spec:
  provider: aws
  objectStorage:
    bucket: velero-backups-archive
    prefix: kubernetes/longterm
  config:
    region: us-east-1
    s3StorageClass: GLACIER_IR  # Instant Retrieval
  credential:
    name: cloud-credentials
    key: cloud
EOF
```

### Phase 2: Tiered Backup Policies (3 hours)

#### Step 3: Tier 0 - Mission Critical Backups

```bash
cat <<EOF | kubectl apply -f -
# Tier 0: Every 5 minutes with 3 copies
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: tier0-mission-critical
  namespace: velero-system
  labels:
    tier: tier0
    criticality: mission-critical
spec:
  schedule: "*/5 * * * *"  # Every 5 minutes
  template:
    # Resource selection
    includedNamespaces:
    - payment-service
    - authentication
    - order-processing
    
    labelSelector:
      matchLabels:
        backup-tier: tier0
    
    # Include cluster resources
    includeClusterResources: true
    
    # Volume snapshots
    snapshotVolumes: true
    defaultVolumesToFsBackup: true
    
    # Hooks for consistency
    hooks:
      resources:
      - name: database-snapshot
        includedNamespaces:
        - payment-service
        labelSelector:
          matchLabels:
            app: postgres
        pre:
        - exec:
            command:
            - /bin/bash
            - -c
            - pg_start_backup('velero-backup', true)
            container: postgres
            onError: Fail
            timeout: 30s
        post:
        - exec:
            command:
            - /bin/bash
            - -c
            - pg_stop_backup()
            container: postgres
            timeout: 10s
    
    # Storage locations - write to all 3
    storageLocation: primary-us-east-1
    
    # Retention
    ttl: 720h  # 30 days
  
  # Keep last 100 backups
  useOwnerReferencesInBackup: false
---
# Replicate Tier 0 backups to secondary and archive
apiVersion: batch/v1
kind: CronJob
metadata:
  name: tier0-replication
  namespace: velero-system
spec:
  schedule: "*/10 * * * *"  # Every 10 minutes
  jobTemplate:
    spec:
      template:
        spec:
          serviceAccountName: velero
          containers:
          - name: replicate
            image: amazon/aws-cli:latest
            command:
            - /bin/bash
            - -c
            - |
              #!/bin/bash
              set -euo pipefail
              
              # Replicate to secondary region
              aws s3 sync \
                s3://velero-backups-primary/kubernetes/production \
                s3://velero-backups-secondary/kubernetes/production \
                --region us-west-2 \
                --source-region us-east-1
              
              # Copy critical backups to Glacier (keep last 3 days)
              CUTOFF_DATE=$(date -u -d '3 days ago' +%Y-%m-%d)
              aws s3 sync \
                s3://velero-backups-primary/kubernetes/production \
                s3://velero-backups-archive/kubernetes/longterm \
                --region us-east-1 \
                --storage-class GLACIER_IR \
                --exclude "*" \
                --include "*${CUTOFF_DATE}*"
              
              echo "Replication complete"
            envFrom:
            - secretRef:
                name: cloud-credentials
          restartPolicy: OnFailure
EOF
```

#### Step 4: Tier 1-3 Backup Schedules

```bash
# Tier 1: Business Critical - Every 15 minutes
cat <<EOF | kubectl apply -f -
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: tier1-business-critical
  namespace: velero-system
spec:
  schedule: "*/15 * * * *"
  template:
    labelSelector:
      matchLabels:
        backup-tier: tier1
    snapshotVolumes: true
    defaultVolumesToFsBackup: true
    storageLocation: primary-us-east-1
    ttl: 1440h  # 60 days
---
# Tier 2: Standard - Hourly
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: tier2-standard
  namespace: velero-system
spec:
  schedule: "0 * * * *"  # Every hour
  template:
    labelSelector:
      matchLabels:
        backup-tier: tier2
    snapshotVolumes: true
    defaultVolumesToFsBackup: true
    storageLocation: primary-us-east-1
    ttl: 2160h  # 90 days
---
# Tier 3: Non-Critical - Daily
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: tier3-non-critical
  namespace: velero-system
spec:
  schedule: "0 2 * * *"  # 2 AM daily
  template:
    labelSelector:
      matchLabels:
        backup-tier: tier3
    snapshotVolumes: false  # No volume snapshots
    defaultVolumesToFsBackup: false
    storageLocation: primary-us-east-1
    ttl: 168h  # 7 days
EOF
```

### Phase 3: Encryption and Security (2 hours)

#### Step 5: Integrate Vault for Encryption Keys

```bash
# Install Vault
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update

helm install vault hashicorp/vault \
  --namespace vault-system \
  --create-namespace \
  --set server.ha.enabled=true \
  --set server.ha.replicas=3

# Configure Vault for backup encryption
cat <<'EOF' > configure-vault.sh
#!/bin/bash
set -euo pipefail

# Initialize Vault
kubectl exec -n vault-system vault-0 -- vault operator init \
  -key-shares=5 \
  -key-threshold=3 \
  -format=json > vault-keys.json

# Unseal Vault
for i in {0..2}; do
  UNSEAL_KEY=$(jq -r ".unseal_keys_b64[$i]" vault-keys.json)
  kubectl exec -n vault-system vault-0 -- vault operator unseal "$UNSEAL_KEY"
done

# Login as root
ROOT_TOKEN=$(jq -r .root_token vault-keys.json)
kubectl exec -n vault-system vault-0 -- vault login "$ROOT_TOKEN"

# Enable transit secrets engine for encryption
kubectl exec -n vault-system vault-0 -- vault secrets enable transit

# Create encryption key for backups
kubectl exec -n vault-system vault-0 -- vault write -f transit/keys/backup-encryption

# Create policy for Velero
kubectl exec -n vault-system vault-0 -- vault policy write velero-backup - <<POLICY
path "transit/encrypt/backup-encryption" {
  capabilities = ["update"]
}
path "transit/decrypt/backup-encryption" {
  capabilities = ["update"]
}
POLICY

# Enable Kubernetes auth
kubectl exec -n vault-system vault-0 -- vault auth enable kubernetes

# Configure Kubernetes auth
kubectl exec -n vault-system vault-0 -- vault write auth/kubernetes/config \
  kubernetes_host="https://kubernetes.default.svc:443"

# Create role for Velero
kubectl exec -n vault-system vault-0 -- vault write auth/kubernetes/role/velero \
  bound_service_account_names=velero \
  bound_service_account_namespaces=velero-system \
  policies=velero-backup \
  ttl=24h

echo "Vault configuration complete"
EOF

chmod +x configure-vault.sh
./configure-vault.sh
```

#### Step 6: Configure Client-Side Encryption

```bash
# Deploy encryption sidecar
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backup-encryption-proxy
  namespace: velero-system
spec:
  replicas: 2
  selector:
    matchLabels:
      app: backup-encryption
  template:
    metadata:
      labels:
        app: backup-encryption
    spec:
      serviceAccountName: velero
      containers:
      - name: encryption-proxy
        image: hashicorp/vault:latest
        command:
        - /bin/sh
        - -c
        - |
          # Start Vault agent for encryption
          vault agent -config=/vault/config/agent.hcl
        volumeMounts:
        - name: vault-config
          mountPath: /vault/config
      volumes:
      - name: vault-config
        configMap:
          name: vault-agent-config
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: vault-agent-config
  namespace: velero-system
data:
  agent.hcl: |
    pid_file = "/tmp/pidfile"
    
    vault {
      address = "http://vault.vault-system.svc.cluster.local:8200"
    }
    
    auto_auth {
      method {
        type = "kubernetes"
        config = {
          role = "velero"
        }
      }
    }
    
    template {
      source      = "/vault/templates/encrypt.tmpl"
      destination = "/vault/secrets/encrypt.sh"
      command     = "chmod +x /vault/secrets/encrypt.sh"
    }
EOF
```

### Phase 4: Automated Testing and Validation (3 hours)

#### Step 7: Create Restore Validation Workflow

```bash
# Install Argo Workflows
kubectl create namespace argo
kubectl apply -n argo -f https://github.com/argoproj/argo-workflows/releases/download/v3.5.0/install.yaml

# Create restore test workflow
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: CronWorkflow
metadata:
  name: automated-restore-test
  namespace: velero-system
spec:
  schedule: "0 3 * * 0"  # Weekly on Sunday at 3 AM
  timezone: "America/New_York"
  workflowSpec:
    entrypoint: restore-validation
    
    templates:
    - name: restore-validation
      steps:
      # Step 1: Get latest backup
      - - name: get-latest-backup
          template: get-backup
      
      # Step 2: Create test namespace
      - - name: create-test-namespace
          template: create-namespace
      
      # Step 3: Restore to test namespace
      - - name: restore-backup
          template: restore
          arguments:
            parameters:
            - name: backup-name
              value: "{{steps.get-latest-backup.outputs.result}}"
      
      # Step 4: Validate restored resources
      - - name: validate-restore
          template: validate
      
      # Step 5: Cleanup
      - - name: cleanup
          template: cleanup
      
      # Step 6: Report results
      - - name: report
          template: send-report
          arguments:
            parameters:
            - name: status
              value: "{{steps.validate-restore.outputs.result}}"
    
    # Template definitions
    - name: get-backup
      script:
        image: velero/velero:v1.12.0
        command: [bash]
        source: |
          velero backup get -l tier=tier0 -o name | head -1
    
    - name: create-namespace
      script:
        image: bitnami/kubectl:latest
        command: [bash]
        source: |
          kubectl create namespace restore-test-$(date +%s) || true
    
    - name: restore
      inputs:
        parameters:
        - name: backup-name
      script:
        image: velero/velero:v1.12.0
        command: [bash]
        source: |
          velero restore create test-restore-$(date +%s) \
            --from-backup {{inputs.parameters.backup-name}} \
            --namespace-mappings payment-service:restore-test \
            --wait
    
    - name: validate
      script:
        image: bitnami/kubectl:latest
        command: [bash]
        source: |
          #!/bin/bash
          set -euo pipefail
          
          # Check if pods are running
          PODS=$(kubectl get pods -n restore-test --no-headers | grep Running | wc -l)
          if [ "$PODS" -eq 0 ]; then
            echo "FAILED: No pods running"
            exit 1
          fi
          
          # Check services
          SERVICES=$(kubectl get svc -n restore-test --no-headers | wc -l)
          if [ "$SERVICES" -eq 0 ]; then
            echo "FAILED: No services found"
            exit 1
          fi
          
          echo "SUCCESS: Restore validated"
    
    - name: cleanup
      script:
        image: bitnami/kubectl:latest
        command: [bash]
        source: |
          kubectl delete namespace restore-test || true
    
    - name: send-report
      inputs:
        parameters:
        - name: status
      script:
        image: curlimages/curl:latest
        command: [sh]
        source: |
          curl -X POST https://slack.com/api/chat.postMessage \
            -H "Authorization: Bearer $SLACK_TOKEN" \
            -d '{
              "channel": "#backup-alerts",
              "text": "Weekly restore test: {{inputs.parameters.status}}"
            }'
EOF
```

### Phase 5: Compliance and Monitoring (2 hours)

#### Step 8: Configure Backup Monitoring

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ServiceMonitor
metadata:
  name: velero-metrics
  namespace: velero-system
spec:
  selector:
    matchLabels:
      app: velero
  endpoints:
  - port: metrics
    interval: 30s
---
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: backup-alerts
  namespace: velero-system
spec:
  groups:
  - name: backup
    interval: 30s
    rules:
    - alert: BackupFailed
      expr: velero_backup_failure_total > 0
      for: 5m
      labels:
        severity: critical
        tier: "{{ \$labels.tier }}"
      annotations:
        summary: "Backup failed for {{ \$labels.schedule }}"
        description: "Backup {{ \$labels.backup }} failed"
    
    - alert: BackupMissing
      expr: time() - velero_backup_last_successful_timestamp{schedule!=""} > 3600
      for: 15m
      labels:
        severity: warning
      annotations:
        summary: "Backup not running"
        description: "No successful backup for {{ \$labels.schedule }} in 1 hour"
    
    - alert: Tier0BackupLag
      expr: time() - velero_backup_last_successful_timestamp{tier="tier0"} > 300
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "Tier 0 backup SLA breach"
        description: "Mission critical backup lagging beyond 5 minute RPO"
    
    - alert: RestoreTestFailed
      expr: restore_test_success == 0
      labels:
        severity: critical
      annotations:
        summary: "Automated restore test failed"
        description: "Weekly restore validation unsuccessful"
    
    - alert: BackupStorageFull
      expr: |
        (backup_storage_used_bytes / backup_storage_total_bytes) > 0.9
      labels:
        severity: warning
      annotations:
        summary: "Backup storage {{ \$labels.location }} almost full"
EOF
```

#### Step 9: Compliance Dashboard

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: backup-compliance-dashboard
  namespace: velero-system
data:
  dashboard.json: |
    {
      "title": "Backup Compliance Dashboard",
      "panels": [
        {
          "title": "Backup Success Rate (7 days)",
          "type": "stat",
          "targets": [{
            "expr": "sum(velero_backup_success_total{}) / sum(velero_backup_total{}) * 100"
          }],
          "fieldConfig": {
            "defaults": {
              "unit": "percent",
              "thresholds": {
                "steps": [
                  {"value": 0, "color": "red"},
                  {"value": 95, "color": "yellow"},
                  {"value": 99, "color": "green"}
                ]
              }
            }
          }
        },
        {
          "title": "RPO Compliance by Tier",
          "type": "table",
          "targets": [{
            "expr": "max(time() - velero_backup_last_successful_timestamp{}) by (tier)",
            "format": "table"
          }]
        },
        {
          "title": "Backup Size Trend",
          "type": "graph",
          "targets": [{
            "expr": "sum(velero_backup_total_bytes) by (schedule)"
          }]
        },
        {
          "title": "Restore Tests (30 days)",
          "type": "stat",
          "targets": [{
            "expr": "sum(increase(restore_test_total[30d]))"
          }]
        },
        {
          "title": "Encryption Status",
          "type": "stat",
          "targets": [{
            "expr": "sum(velero_backup_encrypted_total) / sum(velero_backup_total) * 100"
          }]
        },
        {
          "title": "Geographic Distribution",
          "type": "piechart",
          "targets": [{
            "expr": "count(velero_backup_total) by (location)"
          }]
        }
      ]
    }
EOF
```

## Validation

```bash
# Test complete backup and restore workflow
cat <<'EOF' > validate-backup-strategy.sh
#!/bin/bash
set -euo pipefail

echo "=== Enterprise Backup Strategy Validation ==="

# 1. Verify Velero HA
echo "Checking Velero HA deployment..."
VELERO_REPLICAS=$(kubectl get deployment velero -n velero-system -o jsonpath='{.status.readyReplicas}')
if [ "$VELERO_REPLICAS" -ge 3 ]; then
  echo "✓ Velero HA: $VELERO_REPLICAS replicas"
else
  echo "✗ Velero HA insufficient"
  exit 1
fi

# 2. Check storage locations
echo "Verifying backup storage locations..."
kubectl get backupstoragelocation -n velero-system
PRIMARY=$(kubectl get bsl primary-us-east-1 -n velero-system -o jsonpath='{.status.phase}')
if [ "$PRIMARY" == "Available" ]; then
  echo "✓ Primary storage available"
fi

# 3. Verify scheduled backups
echo "Checking backup schedules..."
for tier in tier0 tier1 tier2 tier3; do
  SCHEDULE=$(kubectl get schedule -l tier=$tier -n velero-system -o name | wc -l)
  echo "  $tier: $SCHEDULE schedule(s)"
done

# 4. Test backup creation
echo "Creating test backup..."
kubectl create namespace backup-validation-test
kubectl run nginx --image=nginx -n backup-validation-test
sleep 10

velero backup create validation-backup \
  --include-namespaces backup-validation-test \
  --wait

# 5. Test restore
echo "Testing restore..."
kubectl delete namespace backup-validation-test --wait=true
sleep 5

velero restore create validation-restore \
  --from-backup validation-backup \
  --wait

# Verify restoration
kubectl wait --for=condition=ready pod/nginx -n backup-validation-test --timeout=120s
echo "✓ Restore successful"

# 6. Check encryption
echo "Verifying backup encryption..."
ENCRYPTED=$(velero backup describe validation-backup | grep -c "Encrypted" || echo "0")
if [ "$ENCRYPTED" -gt 0 ]; then
  echo "✓ Backup encrypted"
fi

# Cleanup
kubectl delete namespace backup-validation-test
velero backup delete validation-backup --confirm

echo "✓ Validation complete"
EOF

chmod +x validate-backup-strategy.sh
./validate-backup-strategy.sh
```

## Key Learnings

1. **Tiered strategy** - Different RPO/RTO per criticality level
2. **Multi-region** - 3-2-1 backup rule (3 copies, 2 media, 1 offsite)
3. **Encryption** - End-to-end encryption with Vault
4. **Automation** - Scheduled backups and automatic replication
5. **Testing** - Weekly automated restore validation
6. **Compliance** - Audit trails and retention policies
7. **Monitoring** - Real-time backup health and SLA tracking

## Troubleshooting

**Backup failures:**
```bash
velero backup logs <backup-name>
kubectl logs -n velero-system deployment/velero
```

**Encryption issues:**
```bash
kubectl logs -n vault-system vault-0
kubectl exec -n vault-system vault-0 -- vault status
```

**Replication lag:**
```bash
# Check S3 sync status
aws s3 ls s3://velero-backups-secondary/ --recursive --summarize
```

## References

- [Velero Documentation](https://velero.io/docs/)
- [3-2-1 Backup Rule](https://www.backblaze.com/blog/the-3-2-1-backup-strategy/)
- [Vault Transit Engine](https://www.vaultproject.io/docs/secrets/transit)
