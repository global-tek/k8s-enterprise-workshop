# Lab 02: Disaster Recovery Planning and Testing

## Lab Overview

Learn to design, implement, and test comprehensive disaster recovery (DR) plans for Kubernetes applications. This lab covers RTO/RPO requirements, multi-region strategies, DR runbooks, automated testing, and business continuity planning.

## Lab Objectives

- Define RTO/RPO requirements for applications
- Design multi-region DR architecture
- Create and test DR runbooks
- Implement automated DR testing
- Configure active-passive and active-active strategies
- Set up cross-region replication
- Perform DR drills and validate recovery procedures

## Prerequisites

- Kubernetes clusters in multiple regions (or simulated)
- Velero installed (from Lab 01)
- kubectl and cloud provider CLI
- Basic understanding of DR concepts

## Technologies Used

- **Velero**: Backup/restore automation
- **ExternalDNS**: DNS failover automation
- **K8s Multi-Cluster**: Federation/replication
- **Prometheus**: Health monitoring
- **Grafana**: DR dashboards

## Lab Duration

2 hours

## Lab Structure

```
lab-02-dr-planning-testing/
├── README.md
├── planning/
│   ├── rto-rpo-calculator.yaml
│   ├── tier-classification.yaml
│   └── dr-requirements.md
├── architectures/
│   ├── active-passive/
│   │   ├── primary-cluster.yaml
│   │   └── secondary-cluster.yaml
│   ├── active-active/
│   │   └── multi-region.yaml
│   └── backup-restore/
│       └── backup-strategy.yaml
├── runbooks/
│   ├── failover-runbook.md
│   ├── failback-runbook.md
│   └── validation-checklist.md
├── automation/
│   ├── dr-test-suite.sh
│   ├── failover-automation.sh
│   └── health-checks.yaml
└── tests/
    ├── rto-test.sh
    ├── rpo-test.sh
    └── chaos-drill.yaml
```

## Exercise 1: DR Requirements Analysis (25 minutes)

### Step 1: Define RTO and RPO Targets

> **What:** Define RTO and RPO Targets.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
# Create application tier classification
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: dr-requirements
  namespace: kube-system
data:
  tier-classification.yaml: |
    # Tier 0: Mission Critical (Revenue-generating, Customer-facing)
    tier0:
      rto: 15m        # Recovery Time Objective
      rpo: 5m         # Recovery Point Objective
      backup_frequency: 5m
      replication: active-active
      monitoring: realtime
      applications:
        - payment-service
        - authentication-service
        - order-processing
    
    # Tier 1: Business Critical (Important but not revenue-generating)
    tier1:
      rto: 1h
      rpo: 15m
      backup_frequency: 15m
      replication: active-passive
      monitoring: 1m-interval
      applications:
        - inventory-service
        - notification-service
        - reporting-service
    
    # Tier 2: Standard (Can tolerate longer downtime)
    tier2:
      rto: 4h
      rpo: 1h
      backup_frequency: 1h
      replication: backup-only
      monitoring: 5m-interval
      applications:
        - analytics-service
        - batch-jobs
        - dev-tools
    
    # Tier 3: Non-Critical (Can be rebuilt)
    tier3:
      rto: 24h
      rpo: 24h
      backup_frequency: daily
      replication: none
      monitoring: 15m-interval
      applications:
        - test-environments
        - sandbox
EOF

# Label applications by tier
kubectl label namespace production tier=tier0
kubectl label namespace inventory tier=tier1
kubectl label namespace analytics tier=tier2
```

### Step 2: Calculate Resource Requirements

> **What:** Calculate Resource Requirements.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
cat <<'EOF' > calculate-dr-resources.sh
#!/bin/bash

# Calculate DR resources needed
calculate_rto_resources() {
  local tier=$1
  local rto=$2
  
  case $rto in
    *m)  # Minutes
      echo "Hot standby required: Active-Active or Warm Standby"
      echo "Estimated cost multiplier: 1.8-2.0x"
      ;;
    *h)  # Hours
      if [ ${rto%h} -le 1 ]; then
        echo "Warm standby: Active-Passive with quick failover"
        echo "Estimated cost multiplier: 1.3-1.5x"
      else
        echo "Cold standby: Backup/Restore acceptable"
        echo "Estimated cost multiplier: 1.1x"
      fi
      ;;
  esac
}

# Example usage
calculate_rto_resources "tier0" "15m"
calculate_rto_resources "tier1" "1h"
calculate_rto_resources "tier2" "4h"
EOF

chmod +x calculate-dr-resources.sh
./calculate-dr-resources.sh
```

## Exercise 2: Active-Passive DR Setup (30 minutes)

### Step 3: Deploy Active-Passive Architecture

> **What:** Deploy Active-Passive Architecture.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
# Primary cluster (active)
cat <<EOF | kubectl apply -f - --context primary-cluster
apiVersion: v1
kind: Namespace
metadata:
  name: payment-service
  labels:
    tier: tier0
    region: us-east-1
    role: primary
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-api
  namespace: payment-service
spec:
  replicas: 3
  selector:
    matchLabels:
      app: payment-api
  template:
    metadata:
      labels:
        app: payment-api
      annotations:
        backup.velero.io/backup-volumes: data
    spec:
      containers:
      - name: api
        image: payment-api:v1.0.0
        env:
        - name: DATABASE_URL
          value: "postgresql://primary-db.us-east-1.rds.amazonaws.com:5432/payments"
        - name: REGION
          value: "us-east-1"
        - name: ROLE
          value: "primary"
        ports:
        - containerPort: 8080
        livenessProbe:
          httpGet:
            path: /health
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: 8080
          initialDelaySeconds: 5
          periodSeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: payment-api
  namespace: payment-service
  annotations:
    external-dns.alpha.kubernetes.io/hostname: api.payments.example.com
spec:
  selector:
    app: payment-api
  ports:
  - port: 80
    targetPort: 8080
  type: LoadBalancer
EOF

# Secondary cluster (passive - standby)
cat <<EOF | kubectl apply -f - --context secondary-cluster
apiVersion: v1
kind: Namespace
metadata:
  name: payment-service
  labels:
    tier: tier0
    region: us-west-2
    role: secondary
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-api
  namespace: payment-service
spec:
  replicas: 0  # Standby - 0 replicas until failover
  selector:
    matchLabels:
      app: payment-api
  template:
    metadata:
      labels:
        app: payment-api
      annotations:
        backup.velero.io/backup-volumes: data
    spec:
      containers:
      - name: api
        image: payment-api:v1.0.0
        env:
        - name: DATABASE_URL
          value: "postgresql://replica-db.us-west-2.rds.amazonaws.com:5432/payments"
        - name: REGION
          value: "us-west-2"
        - name: ROLE
          value: "secondary"
        ports:
        - containerPort: 8080
        livenessProbe:
          httpGet:
            path: /health
            port: 8080
          initialDelaySeconds: 30
          periodSeconds: 10
---
apiVersion: v1
kind: Service
metadata:
  name: payment-api
  namespace: payment-service
spec:
  selector:
    app: payment-api
  ports:
  - port: 80
    targetPort: 8080
  type: LoadBalancer
EOF
```

### Step 4: Configure Automated Backup Replication

> **What:** Configure Automated Backup Replication.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
# Schedule continuous backups on primary
cat <<EOF | kubectl apply -f - --context primary-cluster
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: tier0-continuous
  namespace: velero
spec:
  schedule: "*/5 * * * *"  # Every 5 minutes for Tier 0
  template:
    includedNamespaces:
    - payment-service
    labelSelector:
      matchLabels:
        tier: tier0
    includeClusterResources: false
    ttl: 24h0m0s
    storageLocation: default
---
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: tier1-frequent
  namespace: velero
spec:
  schedule: "*/15 * * * *"  # Every 15 minutes for Tier 1
  template:
    labelSelector:
      matchLabels:
        tier: tier1
    ttl: 72h0m0s
EOF

# Verify backups are accessible from secondary
kubectl config use-context secondary-cluster
velero backup get | grep payment-service
```

## Exercise 3: DR Runbook Creation (20 minutes)

### Step 5: Create Failover Runbook

> **What:** Create Failover Runbook.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
cat <<'EOF' > failover-runbook.md
# Disaster Recovery Failover Runbook

## Prerequisites
- [ ] Incident declared by incident commander
- [ ] DR team assembled
- [ ] Communication channels open (Slack #incident-response)
- [ ] Stakeholders notified

## Pre-Failover Checks

### 1. Assess Primary Region Status
```bash
# Check primary cluster health
kubectl --context primary-cluster get nodes
kubectl --context primary-cluster get pods --all-namespaces

# Check if primary is truly down (not transient)
curl -f https://api.payments.example.com/health || echo "Primary DOWN"
```

### 2. Verify Secondary Region Readiness
```bash
# Check secondary cluster health
kubectl --context secondary-cluster get nodes
kubectl --context secondary-cluster get pods --all-namespaces

# Verify latest backup is available
velero backup get --context secondary-cluster | head -5
```

### 3. Check Data Replication Status
```bash
# Verify database replica lag
psql -h replica-db.us-west-2.rds.amazonaws.com -U admin -c "
  SELECT NOW() - pg_last_xact_replay_timestamp() AS replication_lag;
"

# Acceptable lag: < 30 seconds for Tier 0
```

## Failover Execution

### Step 1: Stop Primary (if accessible)

> **What:** Stop Primary (if accessible).
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.

```bash
# Scale down primary deployments to prevent split-brain
kubectl --context primary-cluster scale deployment payment-api \
  --replicas=0 -n payment-service
```

### Step 2: Promote Secondary Database

> **What:** Promote Secondary Database.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.

```bash
# Promote RDS replica to primary
aws rds promote-read-replica \
  --db-instance-identifier replica-db-us-west-2 \
  --region us-west-2

# Wait for promotion to complete
aws rds wait db-instance-available \
  --db-instance-identifier replica-db-us-west-2 \
  --region us-west-2
```

### Step 3: Restore Application State

> **What:** Restore Application State.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.

```bash
# Get latest backup
LATEST_BACKUP=$(velero backup get --context secondary-cluster \
  -l tier=tier0 -o name | head -1)

# Restore (if needed - most resources should already exist)
velero restore create failover-restore \
  --from-backup $LATEST_BACKUP \
  --context secondary-cluster

# Scale up secondary deployment
kubectl --context secondary-cluster scale deployment payment-api \
  --replicas=3 -n payment-service
```

### Step 4: Update DNS

> **What:** Update DNS.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.

```bash
# Update DNS to point to secondary region
# (ExternalDNS should auto-update, or manual change)
aws route53 change-resource-record-sets \
  --hosted-zone-id Z1234567890ABC \
  --change-batch '{
    "Changes": [{
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "api.payments.example.com",
        "Type": "CNAME",
        "TTL": 60,
        "ResourceRecords": [{"Value": "lb.us-west-2.elb.amazonaws.com"}]
      }
    }]
  }'
```

### Step 5: Validation

> **What:** Validation.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.

```bash
# Test application endpoint
curl -f https://api.payments.example.com/health

# Verify data integrity
kubectl --context secondary-cluster exec -n payment-service \
  deployment/payment-api -- ./verify-data.sh

# Check metrics
curl https://api.payments.example.com/metrics | grep payment_total
```

## Post-Failover

- [ ] Monitor error rates and latency
- [ ] Verify all integrations working
- [ ] Update status page
- [ ] Document lessons learned
- [ ] Plan failback when primary region recovers

## Rollback (if failover unsuccessful)
```bash
# Revert DNS
aws route53 change-resource-record-sets --hosted-zone-id Z1234567890ABC ...

# Scale down secondary
kubectl --context secondary-cluster scale deployment payment-api --replicas=0

# Restore primary
kubectl --context primary-cluster scale deployment payment-api --replicas=3
```

## Timeline
- T+0: Incident declaration
- T+5: Pre-checks complete
- T+10: Failover initiated
- T+15: Validation complete
- T+20: Monitoring stabilized

**Target RTO: 15 minutes**
**Target RPO: 5 minutes**
EOF
```

### Step 6: Create Automated Failover Script

> **What:** Create Automated Failover Script.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
cat <<'EOF' > failover-automation.sh
#!/bin/bash
set -euo pipefail

PRIMARY_CONTEXT="primary-cluster"
SECONDARY_CONTEXT="secondary-cluster"
NAMESPACE="payment-service"

log() {
  echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"
}

# Check if primary is healthy
check_primary_health() {
  log "Checking primary cluster health..."
  if kubectl --context "$PRIMARY_CONTEXT" get nodes &>/dev/null; then
    if curl -sf https://api.payments.example.com/health &>/dev/null; then
      return 0
    fi
  fi
  return 1
}

# Execute failover
execute_failover() {
  log "=== INITIATING FAILOVER ==="
  
  # 1. Scale down primary (if accessible)
  log "Scaling down primary..."
  kubectl --context "$PRIMARY_CONTEXT" scale deployment payment-api \
    --replicas=0 -n "$NAMESPACE" || log "Primary not accessible"
  
  # 2. Restore latest backup to secondary
  log "Restoring latest backup..."
  LATEST_BACKUP=$(velero backup get --context "$SECONDARY_CONTEXT" \
    -l tier=tier0 -o name | head -1)
  velero restore create "failover-$(date +%s)" \
    --from-backup "$LATEST_BACKUP" \
    --context "$SECONDARY_CONTEXT" \
    --wait
  
  # 3. Scale up secondary
  log "Scaling up secondary..."
  kubectl --context "$SECONDARY_CONTEXT" scale deployment payment-api \
    --replicas=3 -n "$NAMESPACE"
  
  # 4. Wait for secondary to be ready
  log "Waiting for secondary pods..."
  kubectl --context "$SECONDARY_CONTEXT" wait \
    --for=condition=ready pod \
    -l app=payment-api \
    -n "$NAMESPACE" \
    --timeout=300s
  
  # 5. Validate
  log "Validating failover..."
  sleep 10  # Allow DNS propagation
  if curl -sf https://api.payments.example.com/health; then
    log "✓ Failover successful"
    return 0
  else
    log "✗ Failover validation failed"
    return 1
  fi
}

# Main
if ! check_primary_health; then
  log "Primary region unhealthy - executing failover"
  execute_failover
else
  log "Primary region healthy - no action needed"
fi
EOF

chmod +x failover-automation.sh
```

## Exercise 4: DR Testing and Validation (30 minutes)

### Step 7: Automated RTO/RPO Testing

> **What:** Automated RTO/RPO Testing.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
cat <<'EOF' > rto-rpo-test.sh
#!/bin/bash
set -euo pipefail

NAMESPACE="payment-service"
PRIMARY="primary-cluster"
SECONDARY="secondary-cluster"

log() {
  echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"
}

# Test RTO (Recovery Time Objective)
test_rto() {
  log "=== Testing RTO ==="
  
  # Record start time
  START_TIME=$(date +%s)
  
  # Simulate disaster (scale down primary)
  log "Simulating disaster..."
  kubectl --context "$PRIMARY" scale deployment payment-api \
    --replicas=0 -n "$NAMESPACE"
  
  # Execute failover
  log "Executing failover..."
  ./failover-automation.sh
  
  # Wait for service to be healthy
  until curl -sf https://api.payments.example.com/health; do
    sleep 1
  done
  
  # Calculate RTO
  END_TIME=$(date +%s)
  RTO=$((END_TIME - START_TIME))
  
  log "✓ RTO measured: ${RTO}s"
  log "Target RTO: 900s (15 minutes)"
  
  if [ $RTO -lt 900 ]; then
    log "✓ RTO target MET"
    return 0
  else
    log "✗ RTO target MISSED"
    return 1
  fi
}

# Test RPO (Recovery Point Objective)
test_rpo() {
  log "=== Testing RPO ==="
  
  # Create test transaction
  TRANSACTION_ID=$(uuidgen)
  TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
  
  log "Creating test transaction: $TRANSACTION_ID at $TIMESTAMP"
  kubectl --context "$PRIMARY" exec -n "$NAMESPACE" deployment/payment-api -- \
    curl -X POST http://localhost:8080/transactions \
    -d "{\"id\":\"$TRANSACTION_ID\",\"timestamp\":\"$TIMESTAMP\"}"
  
  # Wait for backup
  sleep 30  # Backup frequency is 5m, but test with short wait
  
  # Trigger manual backup
  velero backup create "rpo-test-$(date +%s)" \
    --include-namespaces "$NAMESPACE" \
    --context "$PRIMARY" \
    --wait
  
  # Restore to secondary
  LATEST_BACKUP=$(velero backup get --context "$SECONDARY" -o name | head -1)
  velero restore create "rpo-test-restore" \
    --from-backup "$LATEST_BACKUP" \
    --context "$SECONDARY" \
    --wait
  
  # Check if transaction exists in secondary
  log "Verifying transaction in secondary..."
  kubectl --context "$SECONDARY" exec -n "$NAMESPACE" deployment/payment-api -- \
    curl -s http://localhost:8080/transactions/"$TRANSACTION_ID" | grep -q "$TRANSACTION_ID"
  
  if [ $? -eq 0 ]; then
    log "✓ RPO target MET - Transaction found in backup"
    return 0
  else
    log "✗ RPO target MISSED - Transaction lost"
    return 1
  fi
}

# Run tests
test_rto
test_rpo

log "=== DR Testing Complete ==="
EOF

chmod +x rto-rpo-test.sh
```

### Step 8: Chaos Engineering for DR

> **What:** Chaos Engineering for DR.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
# Install LitmusChaos for DR testing
kubectl apply -f https://litmuschaos.github.io/litmus/litmus-operator-v2.14.0.yaml

# Create DR chaos experiment
cat <<EOF | kubectl apply -f -
apiVersion: litmuschaos.io/v1alpha1
kind: ChaosEngine
metadata:
  name: dr-region-failure
  namespace: payment-service
spec:
  engineState: 'active'
  appinfo:
    appns: 'payment-service'
    applabel: 'app=payment-api'
    appkind: 'deployment'
  chaosServiceAccount: litmus-admin
  experiments:
  - name: pod-delete
    spec:
      components:
        env:
        - name: TOTAL_CHAOS_DURATION
          value: '60'
        - name: CHAOS_INTERVAL
          value: '10'
        - name: FORCE
          value: 'false'
  
  # Simulate entire region failure
  - name: node-drain
    spec:
      components:
        env:
        - name: TARGET_NODES
          value: 'all'
        - name: NODE_LABEL
          value: 'region=us-east-1'
EOF

# Monitor chaos experiment
kubectl describe chaosengine dr-region-failure -n payment-service
```

### Step 9: Create DR Dashboard

> **What:** Create DR Dashboard.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: dr-dashboard
  namespace: monitoring
data:
  dashboard.json: |
    {
      "title": "Disaster Recovery Dashboard",
      "panels": [
        {
          "title": "Primary Region Health",
          "targets": [{
            "expr": "up{region=\"us-east-1\",job=\"kubernetes-apiservers\"}"
          }],
          "alert": {
            "conditions": [{
              "evaluator": {"type": "lt", "params": [1]},
              "query": {"params": ["A", "5m", "now"]}
            }],
            "name": "Primary Region Down",
            "handler": 1,
            "executionErrorState": "alerting",
            "frequency": "1m",
            "for": "2m",
            "notifications": [{"uid": "slack-alerts"}]
          }
        },
        {
          "title": "Backup Lag",
          "targets": [{
            "expr": "time() - velero_backup_last_successful_timestamp"
          }],
          "thresholds": [
            {"value": 300, "color": "yellow"},
            {"value": 600, "color": "red"}
          ]
        },
        {
          "title": "RTO Compliance",
          "targets": [{
            "expr": "histogram_quantile(0.95, failover_duration_seconds_bucket)"
          }],
          "thresholds": [{"value": 900, "color": "red"}]
        },
        {
          "title": "Cross-Region Latency",
          "targets": [{
            "expr": "http_request_duration_seconds{path=\"/health\",region=\"us-west-2\"}"
          }]
        }
      ]
    }
EOF
```

## Exercise 5: DR Drill Automation (15 minutes)

### Step 10: Scheduled DR Drills

> **What:** Scheduled DR Drills.
> **Why:** This defines RTO and RPO targets before you build disaster recovery runbooks.


```bash
# Create quarterly DR drill CronJob
cat <<EOF | kubectl apply -f -
apiVersion: batch/v1
kind: CronJob
metadata:
  name: dr-drill
  namespace: kube-system
spec:
  schedule: "0 2 1 */3 *"  # First day of quarter at 2 AM
  jobTemplate:
    spec:
      template:
        spec:
          serviceAccountName: dr-drill
          containers:
          - name: drill
            image: bitnami/kubectl:latest
            command:
            - /bin/bash
            - -c
            - |
              #!/bin/bash
              set -euo pipefail
              
              echo "=== Starting DR Drill ==="
              
              # 1. Create test namespace
              kubectl create namespace dr-drill-test
              
              # 2. Deploy test application
              kubectl create deployment test-app \
                --image=nginx \
                --replicas=2 \
                -n dr-drill-test
              
              # 3. Create backup
              velero backup create dr-drill-backup \
                --include-namespaces dr-drill-test \
                --wait
              
              # 4. Delete namespace
              kubectl delete namespace dr-drill-test --wait=true
              
              # 5. Restore
              velero restore create dr-drill-restore \
                --from-backup dr-drill-backup \
                --wait
              
              # 6. Validate
              kubectl wait --for=condition=ready pod \
                -l app=test-app \
                -n dr-drill-test \
                --timeout=300s
              
              # 7. Cleanup
              kubectl delete namespace dr-drill-test
              velero backup delete dr-drill-backup --confirm
              
              echo "✓ DR Drill Complete"
          restartPolicy: OnFailure
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: dr-drill
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: dr-drill
subjects:
- kind: ServiceAccount
  name: dr-drill
  namespace: kube-system
roleRef:
  kind: ClusterRole
  name: cluster-admin
  apiGroup: rbac.authorization.k8s.io
EOF
```

## Validation

```bash
# Run comprehensive DR test
./rto-rpo-test.sh

# Verify backup schedules
velero schedule get

# Test failover automation
./failover-automation.sh

# Generate DR report
cat <<'EOF' > dr-report.sh
#!/bin/bash

echo "=== Disaster Recovery Compliance Report ==="
echo
echo "RTO Targets:"
kubectl get cm dr-requirements -n kube-system -o jsonpath='{.data.tier-classification\.yaml}' | grep rto

echo
echo "Recent Backups:"
velero backup get | head -10

echo
echo "Backup Success Rate (last 24h):"
SUCCESS=$(velero backup get -o json | jq '[.items[] | select(.status.phase == "Completed")] | length')
TOTAL=$(velero backup get -o json | jq '.items | length')
echo "$SUCCESS/$TOTAL ($(( SUCCESS * 100 / TOTAL ))%)"

echo
echo "DR Drill Results:"
kubectl logs -n kube-system job/dr-drill --tail=50
EOF

chmod +x dr-report.sh
./dr-report.sh
```

## Key Learnings

1. **RTO/RPO targets** - Define based on business impact
2. **Tiered approach** - Different strategies per application tier
3. **Automated failover** - Scripted procedures for consistency
4. **Regular testing** - Quarterly drills to validate DR plans
5. **Runbook discipline** - Documented procedures for incidents
6. **Monitoring** - Track backup lag and failover times
7. **Chaos engineering** - Proactive failure testing

## Troubleshooting

**RTO target missed:**
- Review failover automation for bottlenecks
- Consider active-active instead of active-passive
- Pre-warm secondary cluster resources

**RPO target missed:**
- Increase backup frequency
- Implement continuous replication
- Use database-native replication

**Failover failed:**
- Check secondary cluster capacity
- Verify DNS propagation settings
- Test database promotion process

## Cleanup

```bash
# Remove DR test resources
kubectl delete namespace dr-drill-test
kubectl delete cronjob dr-drill -n kube-system
```

## References

- [AWS Disaster Recovery](https://docs.aws.amazon.com/whitepapers/latest/disaster-recovery-workloads-on-aws/disaster-recovery-options-in-the-cloud.html)
- [Kubernetes DR Best Practices](https://kubernetes.io/docs/tasks/administer-cluster/cluster-management/)
- [Velero DR Strategies](https://velero.io/docs/main/disaster-case/)
