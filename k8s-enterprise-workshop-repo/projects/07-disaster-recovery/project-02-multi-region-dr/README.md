# Project 02: Multi-Region Disaster Recovery Platform

## Project Overview

Build a comprehensive multi-region disaster recovery platform with automated failover, data replication, and recovery orchestration. This project demonstrates production-grade DR strategies including active-active, active-passive, and pilot light configurations.

## Project Objectives

- Deploy multi-region Kubernetes architecture
- Implement automated cross-region replication
- Configure geo-redundant load balancing
- Set up automated failover and failback procedures
- Implement data replication strategies
- Create DR orchestration workflows
- Build region health monitoring
- Test disaster recovery scenarios

## Technologies Used

- **Kubernetes Multi-Cluster**: Cross-region deployment
- **ExternalDNS + Route53**: Global load balancing
- **Velero**: Cross-region backup/restore
- **PostgreSQL Replication**: Database DR
- **Redis Sentinel**: Cache replication
- **ArgoCD ApplicationSets**: Multi-cluster deployment
- **Cluster API**: Cluster provisioning

## Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│           Multi-Region DR Architecture                            │
└──────────────────────────────────────────────────────────────────┘

Global Layer:
┌──────────────────────────────────────────────────────────────────┐
│  Route 53 (Global DNS)                                           │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  Geo-Proximity Routing + Health Checks                     │  │
│  │  Failover: Primary → Secondary (Auto-DNS-Failover)         │  │
│  └──────────┬────────────────────────────┬────────────────────┘  │
└─────────────┼────────────────────────────┼───────────────────────┘
              │                            │
    ┌─────────▼──────────┐      ┌─────────▼──────────┐
    │  US-EAST-1         │      │  US-WEST-2         │
    │  (PRIMARY)         │◄────►│  (SECONDARY)       │
    └────────────────────┘      └────────────────────┘
              │                            │
    ┌─────────▼──────────┐      ┌─────────▼──────────┐
    │ Kubernetes Cluster │      │ Kubernetes Cluster │
    │ - 3 Master Nodes   │      │ - 3 Master Nodes   │
    │ - 5+ Worker Nodes  │      │ - 5+ Worker Nodes  │
    │                    │      │                    │
    │ Application Layer: │      │ Application Layer: │
    │ ┌────────────────┐ │      │ ┌────────────────┐ │
    │ │ Payment API    │ │      │ │ Payment API    │ │
    │ │ (Active)       │ │      │ │ (Standby)      │ │
    │ └────────────────┘ │      │ └────────────────┘ │
    │                    │      │                    │
    │ Data Layer:        │      │ Data Layer:        │
    │ ┌────────────────┐ │      │ ┌────────────────┐ │
    │ │ PostgreSQL     │─┼──────┼►│ PostgreSQL     │ │
    │ │ (Primary)      │◄┼──────┼─│ (Replica)      │ │
    │ └────────────────┘ │      │ └────────────────┘ │
    │                    │      │                    │
    │ ┌────────────────┐ │      │ ┌────────────────┐ │
    │ │ Redis Sentinel │◄┼──────┼►│ Redis Sentinel │ │
    │ │ 3 nodes        │ │      │ │ 3 nodes        │ │
    │ └────────────────┘ │      │ └────────────────┘ │
    │                    │      │                    │
    │ ┌────────────────┐ │      │ ┌────────────────┐ │
    │ │ S3 Bucket      │─┼──────┼►│ S3 Bucket      │ │
    │ │ (Primary)      │ │ Sync │ │ (Replica)      │ │
    │ └────────────────┘ │      │ └────────────────┘ │
    └────────────────────┘      └────────────────────┘

Replication Strategies:
1. Database: PostgreSQL streaming replication (< 1s lag)
2. Cache: Redis Sentinel cross-region sync
3. Storage: S3 Cross-Region Replication (CRR)
4. K8s Resources: Velero + ArgoCD sync

Failover Triggers:
- Region unavailability (Route53 health check)
- Application errors (> 5% error rate for 2 minutes)
- Manual failover (runbook execution)
- Database replication lag (> 30 seconds)
```

## Duration

15-18 hours

## Project Structure

```
projects/07-disaster-recovery/project-02-multi-region-dr/
├── README.md
├── infrastructure/
│   ├── cluster-api/
│   │   ├── us-east-1-cluster.yaml
│   │   └── us-west-2-cluster.yaml
│   ├── networking/
│   │   ├── route53-config.yaml
│   │   ├── health-checks.yaml
│   │   └── geo-routing.yaml
│   └── storage/
│       └── s3-replication.yaml
├── database/
│   ├── postgres-primary.yaml
│   ├── postgres-replica.yaml
│   └── replication-config.yaml
├── applications/
│   ├── active-active/
│   │   └── global-app.yaml
│   ├── active-passive/
│   │   └── payment-service.yaml
│   └── pilot-light/
│       └── batch-processing.yaml
├── failover/
│   ├── automated-failover.yaml
│   ├── failback-workflow.yaml
│   └── validation-tests.yaml
├── monitoring/
│   ├── region-health.yaml
│   ├── replication-lag.yaml
│   └── dr-dashboard.json
└── runbooks/
    ├── region-failover.md
    ├── failback-procedure.md
    └── recovery-validation.md
```

## Implementation Steps

### Phase 1: Multi-Region Infrastructure (4 hours)

#### Step 1: Deploy Clusters with Cluster API

```bash
# Install Cluster API
clusterctl init --infrastructure aws

# Create primary cluster (US-EAST-1)
cat <<EOF | kubectl apply -f -
apiVersion: cluster.x-k8s.io/v1beta1
kind: Cluster
metadata:
  name: production-us-east-1
  namespace: default
spec:
  clusterNetwork:
    pods:
      cidrBlocks:
      - 10.100.0.0/16
    services:
      cidrBlocks:
      - 10.101.0.0/16
  controlPlaneRef:
    apiVersion: controlplane.cluster.x-k8s.io/v1beta1
    kind: KubeadmControlPlane
    name: production-us-east-1-control-plane
  infrastructureRef:
    apiVersion: infrastructure.cluster.x-k8s.io/v1beta2
    kind: AWSCluster
    name: production-us-east-1
---
apiVersion: infrastructure.cluster.x-k8s.io/v1beta2
kind: AWSCluster
metadata:
  name: production-us-east-1
  namespace: default
spec:
  region: us-east-1
  sshKeyName: production-key
  networkSpec:
    vpc:
      availabilityZoneUsageLimit: 3
      cidrBlock: 10.0.0.0/16
  bastion:
    enabled: true
---
apiVersion: controlplane.cluster.x-k8s.io/v1beta1
kind: KubeadmControlPlane
metadata:
  name: production-us-east-1-control-plane
  namespace: default
spec:
  replicas: 3
  version: v1.28.0
  machineTemplate:
    infrastructureRef:
      apiVersion: infrastructure.cluster.x-k8s.io/v1beta2
      kind: AWSMachineTemplate
      name: production-us-east-1-control-plane
---
apiVersion: infrastructure.cluster.x-k8s.io/v1beta2
kind: AWSMachineTemplate
metadata:
  name: production-us-east-1-control-plane
  namespace: default
spec:
  template:
    spec:
      instanceType: t3.xlarge
      iamInstanceProfile: control-plane.cluster-api-provider-aws.sigs.k8s.io
      sshKeyName: production-key
---
# Worker nodes
apiVersion: cluster.x-k8s.io/v1beta1
kind: MachineDeployment
metadata:
  name: production-us-east-1-workers
  namespace: default
spec:
  clusterName: production-us-east-1
  replicas: 5
  selector:
    matchLabels:
      cluster.x-k8s.io/cluster-name: production-us-east-1
  template:
    spec:
      clusterName: production-us-east-1
      version: v1.28.0
      bootstrap:
        configRef:
          apiVersion: bootstrap.cluster.x-k8s.io/v1beta1
          kind: KubeadmConfigTemplate
          name: production-us-east-1-worker
      infrastructureRef:
        apiVersion: infrastructure.cluster.x-k8s.io/v1beta2
        kind: AWSMachineTemplate
        name: production-us-east-1-worker
---
apiVersion: infrastructure.cluster.x-k8s.io/v1beta2
kind: AWSMachineTemplate
metadata:
  name: production-us-east-1-worker
  namespace: default
spec:
  template:
    spec:
      instanceType: t3.2xlarge
      iamInstanceProfile: nodes.cluster-api-provider-aws.sigs.k8s.io
      sshKeyName: production-key
EOF

# Create secondary cluster (US-WEST-2) - similar structure
# (Abbreviated for brevity - full implementation would include complete US-WEST-2 cluster)
```

#### Step 2: Configure Global Load Balancing

```bash
# Install ExternalDNS on both clusters
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ServiceAccount
metadata:
  name: external-dns
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: external-dns
rules:
- apiGroups: [""]
  resources: ["services", "endpoints", "pods"]
  verbs: ["get", "watch", "list"]
- apiGroups: ["extensions", "networking.k8s.io"]
  resources: ["ingresses"]
  verbs: ["get", "watch", "list"]
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["list"]
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: external-dns
  namespace: kube-system
spec:
  selector:
    matchLabels:
      app: external-dns
  template:
    metadata:
      labels:
        app: external-dns
    spec:
      serviceAccountName: external-dns
      containers:
      - name: external-dns
        image: registry.k8s.io/external-dns/external-dns:v0.14.0
        args:
        - --source=service
        - --source=ingress
        - --domain-filter=example.com
        - --provider=aws
        - --aws-zone-type=public
        - --registry=txt
        - --txt-owner-id=production-cluster
        - --policy=sync
        - --log-level=info
        env:
        - name: AWS_DEFAULT_REGION
          value: us-east-1  # Change per region
EOF

# Configure Route53 health checks and failover
cat <<EOF > route53-config.json
{
  "Changes": [
    {
      "Action": "CREATE",
      "ResourceRecordSet": {
        "Name": "api.example.com",
        "Type": "A",
        "SetIdentifier": "US-EAST-1-Primary",
        "Failover": "PRIMARY",
        "TTL": 60,
        "ResourceRecords": [
          {"Value": "PRIMARY_LB_IP"}
        ],
        "HealthCheckId": "primary-health-check-id"
      }
    },
    {
      "Action": "CREATE",
      "ResourceRecordSet": {
        "Name": "api.example.com",
        "Type": "A",
        "SetIdentifier": "US-WEST-2-Secondary",
        "Failover": "SECONDARY",
        "TTL": 60,
        "ResourceRecords": [
          {"Value": "SECONDARY_LB_IP"}
        ]
      }
    }
  ]
}
EOF

# Create health checks
aws route53 create-health-check --health-check-config \
  Type=HTTPS,ResourcePath=/health,FullyQualifiedDomainName=api-us-east-1.example.com,Port=443,RequestInterval=30,FailureThreshold=3

aws route53 create-health-check --health-check-config \
  Type=HTTPS,ResourcePath=/health,FullyQualifiedDomainName=api-us-west-2.example.com,Port=443,RequestInterval=30,FailureThreshold=3
```

### Phase 2: Database Replication (4 hours)

#### Step 3: Deploy PostgreSQL with Streaming Replication

```bash
# Primary PostgreSQL (US-EAST-1)
cat <<EOF | kubectl apply -f - --context us-east-1
apiVersion: v1
kind: ConfigMap
metadata:
  name: postgres-primary-config
  namespace: database
data:
  postgresql.conf: |
    listen_addresses = '*'
    max_connections = 200
    shared_buffers = 2GB
    effective_cache_size = 6GB
    maintenance_work_mem = 512MB
    
    # Replication settings
    wal_level = replica
    max_wal_senders = 5
    wal_keep_size = 1GB
    hot_standby = on
    
    # Performance
    synchronous_commit = remote_apply  # Ensure data safety
    
  pg_hba.conf: |
    # TYPE  DATABASE        USER            ADDRESS                 METHOD
    local   all             all                                     trust
    host    all             all             0.0.0.0/0               md5
    host    replication     replicator      0.0.0.0/0               md5
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgres-primary
  namespace: database
spec:
  serviceName: postgres-primary
  replicas: 1
  selector:
    matchLabels:
      app: postgres
      role: primary
  template:
    metadata:
      labels:
        app: postgres
        role: primary
    spec:
      containers:
      - name: postgres
        image: postgres:15
        env:
        - name: POSTGRES_PASSWORD
          valueFrom:
            secretKeyRef:
              name: postgres-secret
              key: password
        - name: POSTGRES_REPLICATION_PASSWORD
          valueFrom:
            secretKeyRef:
              name: postgres-secret
              key: replication-password
        - name: PGDATA
          value: /var/lib/postgresql/data/pgdata
        ports:
        - containerPort: 5432
        volumeMounts:
        - name: data
          mountPath: /var/lib/postgresql/data
        - name: config
          mountPath: /etc/postgresql
        command:
        - bash
        - -c
        - |
          # Initialize replication user
          docker-entrypoint.sh postgres &
          sleep 10
          psql -U postgres -c "CREATE USER replicator WITH REPLICATION ENCRYPTED PASSWORD '${POSTGRES_REPLICATION_PASSWORD}';"
          wait
      volumes:
      - name: config
        configMap:
          name: postgres-primary-config
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 100Gi
      storageClassName: gp3
---
apiVersion: v1
kind: Service
metadata:
  name: postgres-primary
  namespace: database
spec:
  selector:
    app: postgres
    role: primary
  ports:
  - port: 5432
    targetPort: 5432
  type: LoadBalancer
  annotations:
    service.beta.kubernetes.io/aws-load-balancer-type: "nlb"
    service.beta.kubernetes.io/aws-load-balancer-cross-zone-load-balancing-enabled: "true"
EOF

# Replica PostgreSQL (US-WEST-2)
cat <<EOF | kubectl apply -f - --context us-west-2
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgres-replica
  namespace: database
spec:
  serviceName: postgres-replica
  replicas: 1
  selector:
    matchLabels:
      app: postgres
      role: replica
  template:
    metadata:
      labels:
        app: postgres
        role: replica
    spec:
      containers:
      - name: postgres
        image: postgres:15
        env:
        - name: POSTGRES_PASSWORD
          valueFrom:
            secretKeyRef:
              name: postgres-secret
              key: password
        - name: PRIMARY_HOST
          value: "PRIMARY_LB_DNS"  # From US-EAST-1 service
        - name: POSTGRES_REPLICATION_PASSWORD
          valueFrom:
            secretKeyRef:
              name: postgres-secret
              key: replication-password
        - name: PGDATA
          value: /var/lib/postgresql/data/pgdata
        ports:
        - containerPort: 5432
        volumeMounts:
        - name: data
          mountPath: /var/lib/postgresql/data
        command:
        - bash
        - -c
        - |
          #!/bin/bash
          set -e
          
          # If data directory is empty, perform base backup
          if [ ! -s "\$PGDATA/PG_VERSION" ]; then
            echo "Initializing replica from primary..."
            rm -rf \$PGDATA/*
            
            PGPASSWORD=\$POSTGRES_REPLICATION_PASSWORD pg_basebackup \
              -h \$PRIMARY_HOST \
              -D \$PGDATA \
              -U replicator \
              -v \
              -P \
              -X stream \
              -R
          fi
          
          # Start PostgreSQL
          exec docker-entrypoint.sh postgres
      volumes: []
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 100Gi
      storageClassName: gp3
EOF
```

#### Step 4: Monitor Replication Lag

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: replication-monitor
  namespace: database
data:
  monitor.sh: |
    #!/bin/bash
    while true; do
      # Check replication lag
      LAG=\$(psql -h postgres-primary -U postgres -c "SELECT EXTRACT(EPOCH FROM (now() - pg_last_xact_replay_timestamp())) AS lag;" -t)
      
      echo "Replication lag: \${LAG}s"
      
      # Alert if lag > 30 seconds
      if (( \$(echo "\$LAG > 30" | bc -l) )); then
        echo "WARNING: Replication lag exceeds 30 seconds!"
        # Send alert
        curl -X POST https://hooks.slack.com/... \
          -d '{"text":"Replication lag: '"$LAG"'s"}'
      fi
      
      sleep 10
    done
---
apiVersion: batch/v1
kind: CronJob
metadata:
  name: replication-lag-check
  namespace: database
spec:
  schedule: "* * * * *"  # Every minute
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: monitor
            image: postgres:15
            command: ["/bin/bash", "/scripts/monitor.sh"]
            volumeMounts:
            - name: script
              mountPath: /scripts
          volumes:
          - name: script
            configMap:
              name: replication-monitor
          restartPolicy: OnFailure
EOF
```

### Phase 3: Application Deployment Patterns (3 hours)

#### Step 5: Active-Passive Deployment

```bash
# Deploy to primary region only
cat <<EOF | kubectl apply -f - --context us-east-1
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-api
  namespace: production
  labels:
    region: us-east-1
    role: primary
spec:
  replicas: 5
  selector:
    matchLabels:
      app: payment-api
  template:
    metadata:
      labels:
        app: payment-api
    spec:
      containers:
      - name: api
        image: payment-api:v1.0.0
        env:
        - name: DATABASE_URL
          value: "postgresql://postgres-primary:5432/payments"
        - name: REGION
          value: "us-east-1"
        - name: ROLE
          value: "primary"
        ports:
        - containerPort: 8080
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
          limits:
            cpu: 1000m
            memory: 1Gi
---
apiVersion: v1
kind: Service
metadata:
  name: payment-api
  namespace: production
  annotations:
    external-dns.alpha.kubernetes.io/hostname: api.example.com
    external-dns.alpha.kubernetes.io/ttl: "60"
spec:
  selector:
    app: payment-api
  ports:
  - port: 80
    targetPort: 8080
  type: LoadBalancer
EOF

# Deploy standby to secondary region (0 replicas)
cat <<EOF | kubectl apply -f - --context us-west-2
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-api
  namespace: production
  labels:
    region: us-west-2
    role: secondary
spec:
  replicas: 0  # Standby - scaled to 0
  selector:
    matchLabels:
      app: payment-api
  template:
    metadata:
      labels:
        app: payment-api
    spec:
      containers:
      - name: api
        image: payment-api:v1.0.0
        env:
        - name: DATABASE_URL
          value: "postgresql://postgres-replica:5432/payments"
        - name: REGION
          value: "us-west-2"
        - name: ROLE
          value: "secondary"
        ports:
        - containerPort: 8080
EOF
```

### Phase 4: Automated Failover (4 hours)

#### Step 6: Create Failover Workflow

```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: WorkflowTemplate
metadata:
  name: region-failover
  namespace: disaster-recovery
spec:
  entrypoint: failover
  arguments:
    parameters:
    - name: from-region
      value: us-east-1
    - name: to-region
      value: us-west-2
    - name: namespace
      value: production
  
  templates:
  - name: failover
    steps:
    # Step 1: Health check primary region
    - - name: check-primary-health
        template: health-check
        arguments:
          parameters:
          - name: region
            value: "{{workflow.parameters.from-region}}"
    
    # Step 2: Verify secondary region readiness
    - - name: verify-secondary
        template: verify-region
        arguments:
          parameters:
          - name: region
            value: "{{workflow.parameters.to-region}}"
    
    # Step 3: Promote database replica
    - - name: promote-database
        template: promote-db
        arguments:
          parameters:
          - name: region
            value: "{{workflow.parameters.to-region}}"
    
    # Step 4: Scale down primary applications
    - - name: scale-down-primary
        template: scale-deployment
        arguments:
          parameters:
          - name: context
            value: "{{workflow.parameters.from-region}}"
          - name: replicas
            value: "0"
    
    # Step 5: Scale up secondary applications
    - - name: scale-up-secondary
        template: scale-deployment
        arguments:
          parameters:
          - name: context
            value: "{{workflow.parameters.to-region}}"
          - name: replicas
            value: "5"
    
    # Step 6: Update DNS (Route53 will auto-failover based on health checks)
    - - name: verify-dns
        template: check-dns
    
    # Step 7: Validate failover
    - - name: validate
        template: validate-failover
        arguments:
          parameters:
          - name: region
            value: "{{workflow.parameters.to-region}}"
    
    # Step 8: Notify stakeholders
    - - name: notify
        template: send-notification
        arguments:
          parameters:
          - name: status
            value: "{{steps.validate.outputs.result}}"
  
  # Template definitions
  - name: health-check
    inputs:
      parameters:
      - name: region
    script:
      image: curlimages/curl:latest
      command: [sh]
      source: |
        HEALTH_URL="https://api-{{inputs.parameters.region}}.example.com/health"
        if curl -f -m 5 "$HEALTH_URL"; then
          echo "healthy"
        else
          echo "unhealthy"
        fi
  
  - name: verify-region
    inputs:
      parameters:
      - name: region
    script:
      image: bitnami/kubectl:latest
      command: [bash]
      source: |
        kubectl --context {{inputs.parameters.region}} get nodes
        kubectl --context {{inputs.parameters.region}} get pods -n production
  
  - name: promote-db
    inputs:
      parameters:
      - name: region
    script:
      image: postgres:15
      command: [bash]
      source: |
        #!/bin/bash
        set -euo pipefail
        
        echo "Promoting database replica to primary..."
        
        # Connect to replica and promote
        psql -h postgres-replica.database.svc.cluster.local -U postgres -c "SELECT pg_promote();"
        
        # Wait for promotion
        sleep 10
        
        # Verify it's now a primary
        ROLE=$(psql -h postgres-replica.database.svc.cluster.local -U postgres -t -c "SELECT pg_is_in_recovery();")
        if [ "$ROLE" == " f" ]; then
          echo "Database promoted successfully"
        else
          echo "Database promotion failed"
          exit 1
        fi
  
  - name: scale-deployment
    inputs:
      parameters:
      - name: context
      - name: replicas
    script:
      image: bitnami/kubectl:latest
      command: [bash]
      source: |
        kubectl --context {{inputs.parameters.context}} scale deployment payment-api \
          -n production \
          --replicas={{inputs.parameters.replicas}}
        
        if [ "{{inputs.parameters.replicas}}" != "0" ]; then
          kubectl --context {{inputs.parameters.context}} wait \
            --for=condition=available deployment/payment-api \
            -n production \
            --timeout=300s
        fi
  
  - name: check-dns
    script:
      image: amazon/aws-cli:latest
      command: [bash]
      source: |
        # DNS failover happens automatically via Route53 health checks
        # Just verify the configuration
        aws route53 get-health-check-status --health-check-id $PRIMARY_HEALTH_CHECK_ID
  
  - name: validate-failover
    inputs:
      parameters:
      - name: region
    script:
      image: curlimages/curl:latest
      command: [sh]
      source: |
        # Test application endpoint
        for i in {1..10}; do
          if curl -f https://api.example.com/health; then
            echo "SUCCESS"
            exit 0
          fi
          sleep 5
        done
        echo "FAILED"
        exit 1
  
  - name: send-notification
    inputs:
      parameters:
      - name: status
    script:
      image: curlimages/curl:latest
      command: [sh]
      source: |
        curl -X POST https://hooks.slack.com/services/YOUR/WEBHOOK/URL \
          -H 'Content-Type: application/json' \
          -d '{
            "text": "Failover to {{workflow.parameters.to-region}}: {{inputs.parameters.status}}",
            "attachments": [{
              "color": "{{inputs.parameters.status == SUCCESS && green || red}}",
              "fields": [
                {"title": "From Region", "value": "{{workflow.parameters.from-region}}"},
                {"title": "To Region", "value": "{{workflow.parameters.to-region}}"},
                {"title": "Status", "value": "{{inputs.parameters.status}}"}
              ]
            }]
          }'
EOF
```

#### Step 7: Automated Failover Trigger

```bash
# Create alerting rule to trigger failover
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: region-failover-trigger
  namespace: disaster-recovery
spec:
  groups:
  - name: disaster-recovery
    interval: 30s
    rules:
    - alert: RegionDown
      expr: up{job="kubernetes-apiservers",region="us-east-1"} == 0
      for: 2m
      labels:
        severity: critical
        action: failover
      annotations:
        summary: "Primary region down"
        description: "US-EAST-1 region unavailable for 2 minutes"
        runbook_url: "https://runbooks.example.com/region-failover"
    
    - alert: HighErrorRate
      expr: |
        rate(http_requests_total{code=~"5..",region="us-east-1"}[5m]) / 
        rate(http_requests_total{region="us-east-1"}[5m]) > 0.05
      for: 2m
      labels:
        severity: critical
        action: failover
      annotations:
        summary: "High error rate in primary region"
        description: "Error rate > 5% for 2 minutes"
---
# Alertmanager webhook receiver to trigger failover
apiVersion: v1
kind: ConfigMap
metadata:
  name: alertmanager-config
  namespace: monitoring
data:
  alertmanager.yml: |
    receivers:
    - name: 'failover-webhook'
      webhook_configs:
      - url: 'http://argo-server.argo.svc.cluster.local:2746/api/v1/workflows/disaster-recovery/submit'
        send_resolved: false
        http_config:
          bearer_token: 'ARGO_API_TOKEN'
    
    route:
      receiver: 'default'
      routes:
      - match:
          action: failover
        receiver: 'failover-webhook'
        continue: true
EOF
```

## Validation

```bash
# Test end-to-end DR failover
cat <<'EOF' > test-dr-failover.sh
#!/bin/bash
set -euo pipefail

echo "=== Multi-Region DR Failover Test ==="

# 1. Verify both regions are healthy
echo "Checking region health..."
curl -f https://api-us-east-1.example.com/health
curl -f https://api-us-west-2.example.com/health

# 2. Check database replication
echo "Verifying database replication..."
kubectl exec -n database postgres-replica-0 --context us-west-2 -- \
  psql -U postgres -c "SELECT pg_last_wal_replay_lsn();"

# 3. Trigger failover workflow
echo "Initiating failover..."
argo submit -n disaster-recovery \
  --from workflowtemplate/region-failover \
  --parameter from-region=us-east-1 \
  --parameter to-region=us-west-2

# 4. Monitor failover progress
WORKFLOW=$(argo list -n disaster-recovery -o name | head -1)
argo watch $WORKFLOW -n disaster-recovery

# 5. Validate failover
echo "Validating failover..."
sleep 30
curl -f https://api.example.com/health

# 6. Test failback
echo "Testing failback..."
argo submit -n disaster-recovery \
  --from workflowtemplate/region-failover \
  --parameter from-region=us-west-2 \
  --parameter to-region=us-east-1

echo "✓ DR failover test complete"
EOF

chmod +x test-dr-failover.sh
./test-dr-failover.sh
```

## Key Learnings

1. **Multi-region architecture** - Geographic redundancy
2. **Automated failover** - Workflow-based orchestration
3. **Database replication** - Streaming replication with promotion
4. **DNS failover** - Route53 health-based routing
5. **Testing** - Regular DR drills
6. **Monitoring** - Cross-region observability
7. **RTO/RPO** - Sub-minute failover capability

## References

- [AWS Multi-Region Architecture](https://aws.amazon.com/solutions/implementations/multi-region-infrastructure-deployment/)
- [PostgreSQL Replication](https://www.postgresql.org/docs/current/warm-standby.html)
- [Route53 Failover](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/dns-failover.html)
