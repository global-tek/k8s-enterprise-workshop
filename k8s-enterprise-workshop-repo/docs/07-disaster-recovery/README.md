# Module 07: Disaster Recovery

## Overview

This module covers disaster recovery strategies for Kubernetes, focusing on backup and restore operations using Velero, persistent volume snapshots, and multi-cluster failover scenarios. You'll learn to protect workloads, data, and cluster state for business continuity.

## Learning Objectives

By the end of this module, you will be able to:

- Understand Kubernetes disaster recovery concepts
- Install and configure Velero for backup/restore
- Backup applications and persistent volumes
- Restore from backups in recovery scenarios
- Schedule automated backups
- Implement multi-cluster disaster recovery
- Use backup hooks for application consistency
- Develop and test DR procedures

## Prerequisites

- Completed Module 01 (Foundation)
- Understanding of persistent volumes and storage
- AWS, GCP, or Azure account (for cloud storage) OR
- Local installation with MinIO for practice
- Module 06 (GitOps) recommended

## Module Content

### 1. DR Fundamentals

**Key Concepts:**
- **RTO (Recovery Time Objective)**: Maximum acceptable downtime
- **RPO (Recovery Point Objective)**: Maximum acceptable data loss
- **Backup**: Point-in-time copy of data
- **Restore**: Recovering from backup
- **Failover**: Switching to standby system

**DR Tiers:**
| Tier | RTO | RPO | Strategy |
|------|-----|-----|----------|
| Tier 0 | < 1 hour | Near-zero | Active-active, synchronous replication |
| Tier 1 | 1-4 hours | < 1 hour | Active-passive, async replication |
| Tier 2 | 4-24 hours | < 4 hours | Warm standby, periodic sync |
| Tier 3 | > 24 hours | < 24 hours | Cold standby, backup/restore |

### 2. What to Backup

**Cluster Resources:**
- Deployments, StatefulSets, DaemonSets
- Services, Ingresses
- ConfigMaps, Secrets
- PersistentVolumeClaims
- Custom Resource Definitions (CRDs)
- RBAC policies

**Data:**
- Persistent Volume data
- etcd cluster state (for cluster recovery)
- Application databases

**Not Backed Up (by default):**
- Running pod state
- Node configuration
- Events, logs

### 3. Velero

Backup and restore Kubernetes clusters.

#### Architecture

```
┌────────────┐
│   Velero   │
│   Client   │
└──────┬─────┘
       │
       │ create backup
       ▼
┌────────────┐     ┌──────────────┐
│   Velero   │────>│    Object    │
│   Server   │     │   Storage    │
│  (pod)     │     │  (S3, GCS)   │
└──────┬─────┘     └──────────────┘
       │
       │ snapshots
       ▼
┌────────────┐
│   Volume   │
│  Snapshots │
│ (EBS, etc) │
└────────────┘
```

#### Installation with AWS

```bash
# Install Velero CLI
wget https://github.com/vmware-tanzu/velero/releases/download/v1.12.0/velero-v1.12.0-linux-amd64.tar.gz
tar -xvf velero-v1.12.0-linux-amd64.tar.gz
sudo mv velero-v1.12.0-linux-amd64/velero /usr/local/bin/

# Configure AWS credentials
cat > credentials-velero <<EOF
[default]
aws_access_key_id=$AWS_ACCESS_KEY_ID
aws_secret_access_key=$AWS_SECRET_ACCESS_KEY
EOF

# Create S3 bucket
BUCKET=k8s-backups-$(date +%s)
REGION=us-east-1
aws s3 mb s3://$BUCKET --region $REGION

# Install Velero
velero install \
  --provider aws \
  --plugins velero/velero-plugin-for-aws:v1.8.0 \
  --bucket $BUCKET \
  --backup-location-config region=$REGION \
  --snapshot-location-config region=$REGION \
  --secret-file ./credentials-velero
```

#### Installation with MinIO (Local)

```bash
# Deploy MinIO
kubectl apply -f - <<EOF
apiVersion: v1
kind: Namespace
metadata:
  name: velero
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: minio
  namespace: velero
spec:
  replicas: 1
  selector:
    matchLabels:
      app: minio
  template:
    metadata:
      labels:
        app: minio
    spec:
      containers:
      - name: minio
        image: minio/minio:latest
        args:
        - server
        - /storage
        env:
        - name: MINIO_ACCESS_KEY
          value: "minio"
        - name: MINIO_SECRET_KEY
          value: "minio123"
        ports:
        - containerPort: 9000
        volumeMounts:
        - name: storage
          mountPath: /storage
      volumes:
      - name: storage
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: minio
  namespace: velero
spec:
  ports:
  - port: 9000
    targetPort: 9000
  selector:
    app: minio
EOF

# Create MinIO bucket
kubectl run mc --image=minio/mc -it --rm --restart=Never -- \
  /bin/sh -c "mc alias set myminio http://minio.velero:9000 minio minio123 && mc mb myminio/velero"

# Install Velero with MinIO
velero install \
  --provider aws \
  --plugins velero/velero-plugin-for-aws:v1.8.0 \
  --bucket velero \
  --secret-file ./credentials-velero \
  --use-volume-snapshots=false \
  --backup-location-config \
    region=minio,s3ForcePathStyle="true",s3Url=http://minio.velero:9000
```

### 4. Backup Operations

#### On-Demand Backup

**Full Cluster Backup:**
```bash
velero backup create full-backup-$(date +%Y%m%d-%H%M%S)
```

**Namespace Backup:**
```bash
velero backup create production-backup \
  --include-namespaces production
```

**Label-Based Backup:**
```bash
velero backup create app-backup \
  --selector app=myapp
```

**Exclude Resources:**
```bash
velero backup create selective-backup \
  --include-namespaces production \
  --exclude-resources pods,events
```

#### Backup Resource

```yaml
apiVersion: velero.io/v1
kind: Backup
metadata:
  name: production-backup
  namespace: velero
spec:
  # Include namespaces
  includedNamespaces:
  - production
  - staging
  
  # Exclude resources
  excludedResources:
  - events
  - pods
  
  # Label selector
  labelSelector:
    matchLabels:
      backup: "true"
  
  # Include cluster resources
  includeClusterResources: true
  
  # TTL (30 days)
  ttl: 720h
  
  # Storage location
  storageLocation: default
  
  # Volume snapshot locations
  volumeSnapshotLocations:
  - default
```

#### Scheduled Backups

```yaml
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: daily-backup
  namespace: velero
spec:
  schedule: "0 2 * * *"  # 2 AM daily (cron format)
  template:
    includedNamespaces:
    - production
    - database
    includeClusterResources: true
    ttl: 720h  # 30 days
```

**Common Schedules:**
```yaml
# Daily at 2 AM
schedule: "0 2 * * *"

# Every 6 hours
schedule: "0 */6 * * *"

# Weekly (Sunday 3 AM)
schedule: "0 3 * * 0"

# Monthly (1st day, 4 AM)
schedule: "0 4 1 * *"
```

### 5. Restore Operations

#### List Backups

```bash
# List all backups
velero backup get

# Describe backup
velero backup describe production-backup

# Get logs
velero backup logs production-backup
```

#### Restore from Backup

**Full Restore:**
```bash
velero restore create --from-backup production-backup
```

**Selective Restore:**
```bash
# Restore specific namespace
velero restore create production-restore \
  --from-backup production-backup \
  --include-namespaces production

# Restore with label selector
velero restore create app-restore \
  --from-backup production-backup \
  --selector app=myapp

# Restore to different namespace
velero restore create test-restore \
  --from-backup production-backup \
  --namespace-mappings production:test-production
```

#### Restore Resource

```yaml
apiVersion: velero.io/v1
kind: Restore
metadata:
  name: production-restore
  namespace: velero
spec:
  backupName: production-backup
  
  # Include namespaces
  includedNamespaces:
  - production
  
  # Namespace mapping (restore to different namespace)
  namespaceMapping:
    production: production-restored
  
  # Include cluster resources
  includeClusterResources: true
  
  # Restore PVs
  restorePVs: true
  
  # Existing resource policy
  existingResourcePolicy: update  # none, update
```

### 6. Backup Hooks

Ensure application consistency (e.g., flush database buffers).

#### Pre-Backup Hook (Annotations on Pod)

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: postgres
  annotations:
    # Pre-backup hook
    pre.hook.backup.velero.io/command: '["/bin/bash", "-c", "PGPASSWORD=$POSTGRES_PASSWORD pg_dump -U postgres mydb > /tmp/backup.sql"]'
    pre.hook.backup.velero.io/timeout: 3m
    
    # Post-backup hook
    post.hook.backup.velero.io/command: '["/bin/bash", "-c", "rm /tmp/backup.sql"]'
spec:
  containers:
  - name: postgres
    image: postgres:15
    env:
    - name: POSTGRES_PASSWORD
      value: secretpassword
```

#### Backup with Hooks

```yaml
apiVersion: velero.io/v1
kind: Backup
metadata:
  name: database-backup
spec:
  includedNamespaces:
  - database
  hooks:
    resources:
    - name: postgres-backup
      includedNamespaces:
      - database
      labelSelector:
        matchLabels:
          app: postgres
      pre:
      - exec:
          command:
          - /bin/bash
          - -c
          - PGPASSWORD=$POSTGRES_PASSWORD pg_dump -U postgres mydb > /backup/dump.sql
          timeout: 5m
      post:
      - exec:
          command:
          - /bin/bash
          - -c
          - rm /backup/dump.sql
```

### 7. Persistent Volume Backups

#### Volume Snapshots (CSI)

```yaml
apiVersion: velero.io/v1
kind: VolumeSnapshotLocation
metadata:
  name: aws-snapshots
  namespace: velero
spec:
  provider: aws
  config:
    region: us-east-1
```

**Backup PVs:**
```bash
# Automatic (included by default)
velero backup create pv-backup

# Exclude PVs
velero backup create no-pv-backup --snapshot-volumes=false
```

#### Restic Integration (File-Level Backup)

For environments without snapshot support.

```bash
# Install Velero with Restic
velero install \
  --provider aws \
  --plugins velero/velero-plugin-for-aws:v1.8.0 \
  --bucket velero-backups \
  --use-restic

# Annotate pods for Restic backup
kubectl annotate pod/postgres -n database \
  backup.velero.io/backup-volumes=data
```

### 8. Multi-Cluster DR

#### Setup

**Primary Cluster:**
```bash
# Install Velero
velero install --provider aws --bucket primary-backups

# Create backup
velero backup create primary-backup
```

**DR Cluster:**
```bash
# Install Velero (same bucket!)
velero install --provider aws --bucket primary-backups

# List backups from primary
velero backup get

# Restore on DR cluster
velero restore create --from-backup primary-backup
```

#### Active-Passive Strategy

```
Primary Cluster ─────> S3 Bucket <───── DR Cluster
  (active)             (shared)         (passive)
    │                                        │
    │ regular backups                        │
    └───────────────────>                    │
                                             │
                         (disaster occurs)   │
                                             │
                                restore <────┘
                                             │
                                        Promote to
                                         active
```

### 9. BackupStorageLocation

Define where backups are stored.

```yaml
apiVersion: velero.io/v1
kind: BackupStorageLocation
metadata:
  name: aws-primary
  namespace: velero
spec:
  provider: aws
  objectStorage:
    bucket: velero-backups-primary
    prefix: production
  config:
    region: us-east-1
  accessMode: ReadWrite  # ReadWrite or ReadOnly
```

**Multiple Storage Locations:**
```bash
# Create backup to specific location
velero backup create multi-location-backup \
  --storage-location aws-secondary
```

### 10. Monitoring and Alerting

#### Check Backup Status

```bash
# List backups
velero backup get

# Backup details
velero backup describe production-backup

# Check for failures
velero backup describe production-backup --details

# Download backup logs
velero backup logs production-backup
```

#### PrometheusRule for Velero

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: velero-alerts
  namespace: monitoring
spec:
  groups:
  - name: velero
    rules:
    - alert: VeleroBackupFailure
      expr: |
        velero_backup_failure_total{schedule!=""} > 0
      for: 10m
      labels:
        severity: critical
      annotations:
        summary: "Velero backup {{ $labels.schedule }} failed"
    
    - alert: VeleroBackupPartialFailure
      expr: |
        velero_backup_partial_failure_total{schedule!=""} > 0
      for: 10m
      labels:
        severity: warning
      annotations:
        summary: "Velero backup {{ $labels.schedule }} partially failed"
    
    - alert: VeleroBackupTooOld
      expr: |
        time() - velero_backup_last_successful_timestamp{schedule!=""} > 86400
      for: 1h
      labels:
        severity: warning
      annotations:
        summary: "Velero backup {{ $labels.schedule }} hasn't run in 24h"
```

### 11. DR Testing

Regular testing is critical!

**Test Plan:**
1. **Backup Verification**: Ensure backups are completing
2. **Restore Testing**: Periodic restore to test cluster
3. **Failover Drill**: Full DR exercise
4. **Documentation**: Keep runbooks updated

**Restore Test Script:**
```bash
#!/bin/bash
set -euo pipefail

BACKUP_NAME=$1
TEST_NAMESPACE="restore-test-$(date +%s)"

echo "Creating test namespace: $TEST_NAMESPACE"
kubectl create namespace $TEST_NAMESPACE

echo "Restoring backup: $BACKUP_NAME"
velero restore create test-restore-$(date +%s) \
  --from-backup $BACKUP_NAME \
  --namespace-mappings production:$TEST_NAMESPACE

echo "Waiting for restore to complete..."
sleep 30

echo "Verifying restore..."
kubectl get all -n $TEST_NAMESPACE

echo "Cleanup test namespace"
kubectl delete namespace $TEST_NAMESPACE

echo "Restore test complete!"
```

## Hands-On Labs

### Lab 1: Velero Setup
See `labs/07-disaster-recovery/lab1-velero.md`

**Objectives:**
- Install Velero with MinIO
- Create on-demand backup
- List and describe backups
- Verify backup in object storage

### Lab 2: Backup and Restore
See `labs/07-disaster-recovery/lab2-backup-restore.md`

**Objectives:**
- Deploy stateful application
- Create backup with PV
- Simulate disaster (delete namespace)
- Restore from backup
- Verify application and data

### Lab 3: Scheduled Backups
See `labs/07-disaster-recovery/lab3-schedules.md`

**Objectives:**
- Create scheduled backup
- Configure backup retention
- Implement backup hooks
- Monitor backup health

## Quick Reference

### Common Commands

```bash
# Backups
velero backup create <name>
velero backup get
velero backup describe <name>
velero backup logs <name>
velero backup delete <name>

# Restores
velero restore create --from-backup <backup-name>
velero restore get
velero restore describe <name>
velero restore logs <name>

# Schedules
velero schedule create <name> --schedule="0 2 * * *"
velero schedule get
velero schedule describe <name>

# Locations
velero backup-location get
velero snapshot-location get

# Check Velero
kubectl logs -n velero deployment/velero
```

## Best Practices

1. **Regular Backups**: Daily minimum, hourly for critical data
2. **Test Restores**: Monthly restore tests
3. **Multiple Locations**: Geographic redundancy
4. **Retention Policy**: Balance cost vs. compliance
5. **Monitoring**: Alert on backup failures
6. **Documentation**: Maintain DR runbooks
7. **Automation**: Schedule backups, don't rely on manual
8. **Encryption**: Encrypt backups at rest
9. **Access Control**: Limit who can delete backups
10. **Version Control**: GitOps for backup configs

## Troubleshooting

### Backup Failures

```bash
# Check Velero logs
kubectl logs -n velero deployment/velero

# Describe backup
velero backup describe <name> --details

# Check backup logs
velero backup logs <name>

# Verify storage location
velero backup-location get

# Test credentials
aws s3 ls s3://velero-backups/
```

### Restore Issues

```bash
# Check restore status
velero restore describe <name> --details

# View restore logs
velero restore logs <name>

# Check for conflicts
kubectl get events -n <namespace>

# Restore with different policy
velero restore create --from-backup <backup> \
  --existing-resource-policy update
```

## Additional Resources

- [Velero Documentation](https://velero.io/docs/)
- [Kubernetes Disaster Recovery Best Practices](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#backing-up-an-etcd-cluster)
- [CNCF Disaster Recovery WG](https://github.com/cncf/tag-storage)

## Next Steps

- **Module 08: Advanced Topics** - Custom operators for backup automation

## Workshop Resources

- Sample manifests: `resources/07-disaster-recovery/`
- Automation scripts: `scripts/07-disaster-recovery/`
- Labs: `labs/07-disaster-recovery/`
