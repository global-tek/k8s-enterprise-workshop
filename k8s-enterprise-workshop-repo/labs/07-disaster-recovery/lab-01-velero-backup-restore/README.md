# Lab 01: Velero Backup and Restore

## Lab Overview

Learn to implement production-grade backup and restore strategies using Velero. This lab covers backup/restore of Kubernetes resources and persistent volumes, scheduled backups, disaster recovery scenarios, and cross-cluster migrations.

## Lab Objectives

- Install and configure Velero with S3-compatible storage
- Create on-demand and scheduled backups
- Perform partial and full cluster restores
- Backup and restore persistent volumes
- Implement cross-cluster migration
- Configure backup hooks for application consistency
- Set up backup monitoring and alerting

## Prerequisites

- Kubernetes cluster (minikube, kind, or cloud provider)
- kubectl configured
- AWS CLI (or compatible S3 provider)
- S3 bucket for backups
- Basic understanding of Kubernetes resources

## Technologies Used

- **Velero 1.12**: Backup/restore tool
- **MinIO**: S3-compatible storage (self-hosted)
- **Restic**: File-level backup for PVs
- **AWS S3**: Backup storage (production)

## Lab Duration

90 minutes

## Lab Structure

```
lab-01-velero-backup-restore/
├── README.md
├── installation/
│   ├── velero-install.sh
│   ├── minio-setup.yaml
│   └── credentials-velero
├── backups/
│   ├── namespace-backup.yaml
│   ├── scheduled-backup.yaml
│   └── hooks/
│       └── mysql-backup-hook.yaml
├── restores/
│   ├── restore-example.yaml
│   └── cross-cluster-restore.sh
└── tests/
    └── dr-test.sh
```

## Exercise 1: Install Velero (20 minutes)

### Step 1: Set Up MinIO for Local Testing

> **What:** Set Up MinIO for Local Testing.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Deploy MinIO as local S3-compatible storage
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: minio
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: minio-pvc
  namespace: minio
spec:
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 10Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: minio
  namespace: minio
spec:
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
        - /data
        - --console-address
        - ":9001"
        env:
        - name: MINIO_ROOT_USER
          value: "minio"
        - name: MINIO_ROOT_PASSWORD
          value: "minio123"
        ports:
        - containerPort: 9000
        - containerPort: 9001
        volumeMounts:
        - name: data
          mountPath: /data
      volumes:
      - name: data
        persistentVolumeClaim:
          claimName: minio-pvc
---
apiVersion: v1
kind: Service
metadata:
  name: minio
  namespace: minio
spec:
  selector:
    app: minio
  ports:
  - name: api
    port: 9000
    targetPort: 9000
  - name: console
    port: 9001
    targetPort: 9001
  type: LoadBalancer
EOF

# Wait for MinIO to be ready
kubectl wait --for=condition=ready pod -l app=minio -n minio --timeout=120s

# Create bucket using mc client
kubectl run minio-client --rm -it --restart=Never \
  --image=minio/mc \
  --command -- sh -c "
    mc alias set myminio http://minio.minio.svc.cluster.local:9000 minio minio123 && \
    mc mb myminio/velero-backups && \
    mc ls myminio
  "
```

### Step 2: Install Velero

> **What:** Install Velero.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Download Velero CLI
wget https://github.com/vmware-tanzu/velero/releases/download/v1.12.0/velero-v1.12.0-linux-amd64.tar.gz
tar -xvf velero-v1.12.0-linux-amd64.tar.gz
sudo mv velero-v1.12.0-linux-amd64/velero /usr/local/bin/

# Create credentials file for MinIO
cat <<EOF > credentials-velero
[default]
aws_access_key_id = minio
aws_secret_access_key = minio123
EOF

# Install Velero with MinIO backend
velero install \
  --provider aws \
  --plugins velero/velero-plugin-for-aws:v1.8.0 \
  --bucket velero-backups \
  --secret-file ./credentials-velero \
  --use-node-agent \
  --use-volume-snapshots=false \
  --backup-location-config region=minio,s3ForcePathStyle="true",s3Url=http://minio.minio.svc.cluster.local:9000

# Verify installation
velero version
kubectl get pods -n velero

# Expected output:
# NAME                      READY   STATUS    RESTARTS   AGE
# node-agent-xxxxx          1/1     Running   0          30s
# velero-xxxxxxxxxx-xxxxx   1/1     Running   0          30s
```

### Step 3: Configure AWS S3 for Production (Optional)

> **What:** Configure AWS S3 for Production (Optional).
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# For production, use AWS S3
velero install \
  --provider aws \
  --plugins velero/velero-plugin-for-aws:v1.8.0 \
  --bucket velero-backups-prod \
  --secret-file ./aws-credentials \
  --backup-location-config region=us-east-1 \
  --snapshot-location-config region=us-east-1 \
  --use-node-agent

# Create IAM policy for Velero
cat <<EOF > velero-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ec2:DescribeVolumes",
        "ec2:DescribeSnapshots",
        "ec2:CreateTags",
        "ec2:CreateVolume",
        "ec2:CreateSnapshot",
        "ec2:DeleteSnapshot"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:DeleteObject",
        "s3:PutObject",
        "s3:AbortMultipartUpload",
        "s3:ListMultipartUploadParts"
      ],
      "Resource": "arn:aws:s3:::velero-backups-prod/*"
    },
    {
      "Effect": "Allow",
      "Action": "s3:ListBucket",
      "Resource": "arn:aws:s3:::velero-backups-prod"
    }
  ]
}
EOF

aws iam create-policy --policy-name VeleroBackupPolicy --policy-document file://velero-policy.json
```

## Exercise 2: Create Backups (25 minutes)

### Step 4: Deploy Sample Application

> **What:** Deploy Sample Application.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Create namespace with sample app
kubectl create namespace demo-app

# Deploy stateful MySQL application
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: mysql-pvc
  namespace: demo-app
spec:
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 5Gi
---
apiVersion: v1
kind: Secret
metadata:
  name: mysql-secret
  namespace: demo-app
type: Opaque
stringData:
  mysql-root-password: rootpassword123
  mysql-password: userpassword123
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mysql
  namespace: demo-app
spec:
  selector:
    matchLabels:
      app: mysql
  template:
    metadata:
      labels:
        app: mysql
      annotations:
        backup.velero.io/backup-volumes: mysql-data
    spec:
      containers:
      - name: mysql
        image: mysql:8.0
        env:
        - name: MYSQL_ROOT_PASSWORD
          valueFrom:
            secretKeyRef:
              name: mysql-secret
              key: mysql-root-password
        - name: MYSQL_DATABASE
          value: sampledb
        - name: MYSQL_USER
          value: user
        - name: MYSQL_PASSWORD
          valueFrom:
            secretKeyRef:
              name: mysql-secret
              key: mysql-password
        ports:
        - containerPort: 3306
        volumeMounts:
        - name: mysql-data
          mountPath: /var/lib/mysql
      volumes:
      - name: mysql-data
        persistentVolumeClaim:
          claimName: mysql-pvc
---
apiVersion: v1
kind: Service
metadata:
  name: mysql
  namespace: demo-app
spec:
  selector:
    app: mysql
  ports:
  - port: 3306
    targetPort: 3306
EOF

# Wait for MySQL to be ready
kubectl wait --for=condition=ready pod -l app=mysql -n demo-app --timeout=180s

# Add sample data
kubectl exec -n demo-app deployment/mysql -- mysql -uroot -prootpassword123 -e "
CREATE TABLE sampledb.users (
  id INT AUTO_INCREMENT PRIMARY KEY,
  username VARCHAR(50),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO sampledb.users (username) VALUES ('alice'), ('bob'), ('charlie');
"

# Verify data
kubectl exec -n demo-app deployment/mysql -- mysql -uroot -prootpassword123 -e "SELECT * FROM sampledb.users;"
```

### Step 5: Create On-Demand Backup

> **What:** Create On-Demand Backup.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Backup entire namespace
velero backup create demo-app-backup \
  --include-namespaces demo-app \
  --wait

# Check backup status
velero backup describe demo-app-backup

# List all backups
velero backup get

# View backup details
velero backup logs demo-app-backup
```

### Step 6: Create Scheduled Backups

> **What:** Create Scheduled Backups.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Create daily backup schedule
velero schedule create daily-backup \
  --schedule="0 2 * * *" \
  --include-namespaces demo-app \
  --ttl 168h

# Create hourly backup for critical namespaces
cat <<EOF | kubectl apply -f -
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: critical-apps-hourly
  namespace: velero
spec:
  schedule: "0 * * * *"
  template:
    includedNamespaces:
    - production
    - database
    includeClusterResources: true
    ttl: 72h0m0s
    snapshotVolumes: true
---
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: full-cluster-weekly
  namespace: velero
spec:
  schedule: "0 0 * * 0"  # Every Sunday at midnight
  template:
    includeClusterResources: true
    ttl: 720h0m0s  # 30 days
EOF

# List schedules
velero schedule get

# Trigger scheduled backup manually
velero backup create --from-schedule daily-backup
```

### Step 7: Backup with Pre/Post Hooks

> **What:** Backup with Pre/Post Hooks.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Add backup hooks to MySQL deployment
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mysql
  namespace: demo-app
spec:
  template:
    metadata:
      annotations:
        # Pre-backup: Flush MySQL tables
        pre.hook.backup.velero.io/command: '["/bin/bash", "-c", "mysql -uroot -p\$MYSQL_ROOT_PASSWORD -e \"FLUSH TABLES WITH READ LOCK;\""]'
        pre.hook.backup.velero.io/timeout: 30s
        
        # Post-backup: Unlock tables
        post.hook.backup.velero.io/command: '["/bin/bash", "-c", "mysql -uroot -p\$MYSQL_ROOT_PASSWORD -e \"UNLOCK TABLES;\""]'
        post.hook.backup.velero.io/timeout: 10s
        
        # Mark volumes for backup
        backup.velero.io/backup-volumes: mysql-data
EOF

# Create backup with hooks
velero backup create mysql-consistent-backup \
  --include-namespaces demo-app \
  --wait

# Verify hooks were executed
velero backup logs mysql-consistent-backup | grep -i hook
```

## Exercise 3: Restore Operations (25 minutes)

### Step 8: Simulate Disaster and Restore

> **What:** Simulate Disaster and Restore.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Simulate disaster - delete namespace
kubectl delete namespace demo-app --wait=true

# Verify namespace is deleted
kubectl get namespace demo-app
# Error: namespaces "demo-app" not found

# Restore from backup
velero restore create demo-app-restore \
  --from-backup demo-app-backup \
  --wait

# Check restore status
velero restore describe demo-app-restore

# Verify data is restored
kubectl get all -n demo-app
kubectl exec -n demo-app deployment/mysql -- mysql -uroot -prootpassword123 -e "SELECT * FROM sampledb.users;"
```

### Step 9: Partial Restore

> **What:** Partial Restore.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Restore only specific resources
velero restore create partial-restore \
  --from-backup demo-app-backup \
  --include-resources persistentvolumeclaims,persistentvolumes

# Restore with label selector
velero restore create labeled-restore \
  --from-backup demo-app-backup \
  --selector app=mysql

# Restore to different namespace
velero restore create namespace-mapping \
  --from-backup demo-app-backup \
  --namespace-mappings demo-app:demo-app-staging
```

### Step 10: Cross-Cluster Migration

> **What:** Cross-Cluster Migration.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# On source cluster: Create backup
velero backup create migration-backup \
  --include-namespaces demo-app \
  --wait

# On target cluster: Install Velero pointing to same S3 bucket
velero install \
  --provider aws \
  --plugins velero/velero-plugin-for-aws:v1.8.0 \
  --bucket velero-backups \
  --secret-file ./credentials-velero \
  --use-node-agent \
  --backup-location-config region=minio,s3ForcePathStyle="true",s3Url=http://minio.minio.svc.cluster.local:9000

# On target cluster: List available backups
velero backup get

# On target cluster: Restore
velero restore create migration-restore \
  --from-backup migration-backup \
  --wait

# Verify migration
kubectl get all -n demo-app
```

## Exercise 4: Advanced Backup Strategies (20 minutes)

### Step 11: Backup with Filters

> **What:** Backup with Filters.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Backup excluding certain resources
velero backup create filtered-backup \
  --include-namespaces demo-app \
  --exclude-resources configmaps,secrets

# Backup with resource filtering
cat <<EOF | kubectl apply -f -
apiVersion: velero.io/v1
kind: Backup
metadata:
  name: selective-backup
  namespace: velero
spec:
  includedNamespaces:
  - demo-app
  - production
  
  # Include only specific resources
  includedResources:
  - deployments
  - services
  - persistentvolumeclaims
  - persistentvolumes
  
  # Exclude by label
  labelSelector:
    matchExpressions:
    - key: backup
      operator: NotIn
      values:
      - exclude
  
  # Storage location
  storageLocation: default
  volumeSnapshotLocations:
  - default
  
  ttl: 720h0m0s
EOF
```

### Step 12: Backup Monitoring

> **What:** Backup Monitoring.
> **Why:** This sets up backup storage and Velero before you capture and restore resources.


```bash
# Create ServiceMonitor for Prometheus
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: velero-metrics
  namespace: velero
  labels:
    app: velero
spec:
  selector:
    app.kubernetes.io/name: velero
  ports:
  - name: metrics
    port: 8085
    targetPort: 8085
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: velero
  namespace: velero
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
  name: velero-alerts
  namespace: velero
spec:
  groups:
  - name: velero
    interval: 30s
    rules:
    - alert: VeleroBackupFailed
      expr: velero_backup_failure_total > 0
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "Velero backup failed"
        description: "Backup {{ \$labels.schedule }} has failed"
    
    - alert: VeleroBackupNotRunning
      expr: time() - velero_backup_last_successful_timestamp{schedule!=""} > 86400
      for: 1h
      labels:
        severity: warning
      annotations:
        summary: "Velero scheduled backup not running"
        description: "Scheduled backup {{ \$labels.schedule }} hasn't run in 24 hours"
EOF
```

## Validation

```bash
# Run comprehensive DR test
cat <<'EOF' > dr-test.sh
#!/bin/bash
set -euo pipefail

echo "=== Disaster Recovery Test ==="

# 1. Create test data
echo "Creating test data..."
kubectl create namespace dr-test
kubectl create deployment nginx --image=nginx --replicas=3 -n dr-test
kubectl wait --for=condition=ready pod -l app=nginx -n dr-test --timeout=120s

# 2. Backup
echo "Creating backup..."
velero backup create dr-test-backup --include-namespaces dr-test --wait

# 3. Verify backup
echo "Verifying backup..."
velero backup describe dr-test-backup | grep -q "Phase: Completed" || exit 1

# 4. Simulate disaster
echo "Simulating disaster (deleting namespace)..."
kubectl delete namespace dr-test --wait=true

# 5. Restore
echo "Restoring from backup..."
velero restore create dr-test-restore --from-backup dr-test-backup --wait

# 6. Verify restore
echo "Verifying restore..."
kubectl wait --for=condition=ready pod -l app=nginx -n dr-test --timeout=120s
[[ $(kubectl get deployment nginx -n dr-test -o jsonpath='{.status.readyReplicas}') -eq 3 ]] || exit 1

echo "✓ DR test passed!"
kubectl delete namespace dr-test
EOF

chmod +x dr-test.sh
./dr-test.sh
```

## Key Learnings

1. **Velero installation** - MinIO for testing, S3 for production
2. **Backup strategies** - On-demand, scheduled, filtered
3. **Persistent volumes** - Node-agent for file-level backup
4. **Backup hooks** - Pre/post hooks for consistency
5. **Restore operations** - Full, partial, cross-cluster
6. **Monitoring** - Prometheus metrics and alerts
7. **DR testing** - Automated validation scripts

## Troubleshooting

**Backup stuck in "InProgress":**
```bash
velero backup logs <backup-name>
kubectl logs -n velero deployment/velero
```

**Restore failing:**
```bash
velero restore logs <restore-name>
# Check for resource conflicts
kubectl get events -n <namespace> --sort-by='.lastTimestamp'
```

**Volume snapshots not working:**
```bash
# Use node-agent instead
velero install --use-node-agent
# Annotate pods for volume backup
kubectl annotate pod/<pod-name> backup.velero.io/backup-volumes=<volume-name>
```

## Cleanup

```bash
# Delete backups
velero backup delete --all --confirm

# Uninstall Velero
kubectl delete namespace velero

# Delete MinIO
kubectl delete namespace minio
```

## References

- [Velero Documentation](https://velero.io/docs/)
- [Backup Hooks](https://velero.io/docs/v1.12/backup-hooks/)
- [Restic Integration](https://velero.io/docs/v1.12/file-system-backup/)
