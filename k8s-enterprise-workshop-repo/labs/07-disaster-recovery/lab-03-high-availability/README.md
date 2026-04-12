# Lab 03: High Availability Configuration

## Lab Overview

Implement production-grade high availability (HA) patterns for Kubernetes applications and infrastructure. This lab covers multi-zone deployments, pod disruption budgets, topology spread constraints, health checks, and control plane HA.

## Lab Objectives

- Configure multi-zone Kubernetes cluster
- Implement pod disruption budgets (PDBs)
- Use topology spread constraints
- Configure advanced health checks
- Set up HA for stateful workloads
- Implement circuit breakers and retry logic
- Deploy HA control plane components

## Prerequisites

- Kubernetes cluster (preferably multi-zone)
- kubectl configured
- Helm installed
- Basic understanding of Kubernetes scheduling

## Technologies Used

- **Kubernetes**: Core orchestration
- **HAProxy/NGINX**: Load balancing
- **etcd**: HA control plane storage
- **Patroni**: PostgreSQL HA
- **Redis Sentinel**: Redis HA

## Lab Duration

2 hours

## Lab Structure

```
lab-03-high-availability/
├── README.md
├── cluster/
│   ├── multi-zone-setup.sh
│   ├── control-plane-ha.yaml
│   └── etcd-cluster.yaml
├── workloads/
│   ├── pod-disruption-budget.yaml
│   ├── topology-spread.yaml
│   ├── health-checks.yaml
│   └── anti-affinity.yaml
├── stateful/
│   ├── postgres-ha.yaml
│   ├── redis-sentinel.yaml
│   └── etcd-operator.yaml
├── networking/
│   ├── service-mesh-ha.yaml
│   └── circuit-breaker.yaml
└── monitoring/
    └── ha-dashboard.yaml
```

## Exercise 1: Multi-Zone Cluster Configuration (25 minutes)

### Step 1: Verify Multi-Zone Setup

> **What:** Verify Multi-Zone Setup.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Check node distribution across zones
kubectl get nodes -L topology.kubernetes.io/zone

# Expected output showing nodes in different zones:
# NAME       STATUS   ZONE
# node-1     Ready    us-east-1a
# node-2     Ready    us-east-1b
# node-3     Ready    us-east-1c

# Label nodes if not already labeled
kubectl label node node-1 topology.kubernetes.io/zone=us-east-1a
kubectl label node node-2 topology.kubernetes.io/zone=us-east-1b
kubectl label node node-3 topology.kubernetes.io/zone=us-east-1c

# Verify zone labels
kubectl get nodes -L topology.kubernetes.io/zone -L topology.kubernetes.io/region
```

### Step 2: Deploy Application with Zone Distribution

> **What:** Deploy Application with Zone Distribution.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Create namespace
kubectl create namespace ha-demo

# Deploy application with topology spread constraints
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: ha-demo
spec:
  replicas: 6
  selector:
    matchLabels:
      app: web-app
  template:
    metadata:
      labels:
        app: web-app
    spec:
      # Spread pods across zones
      topologySpreadConstraints:
      - maxSkew: 1  # No more than 1 pod difference between zones
        topologyKey: topology.kubernetes.io/zone
        whenUnsatisfiable: DoNotSchedule
        labelSelector:
          matchLabels:
            app: web-app
      - maxSkew: 1  # Also spread across nodes
        topologyKey: kubernetes.io/hostname
        whenUnsatisfiable: ScheduleAnyway
        labelSelector:
          matchLabels:
            app: web-app
      
      # Anti-affinity to avoid multiple pods on same node
      affinity:
        podAntiAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 100
            podAffinityTerm:
              labelSelector:
                matchLabels:
                  app: web-app
              topologyKey: kubernetes.io/hostname
      
      containers:
      - name: web
        image: nginx:1.25
        ports:
        - containerPort: 80
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
        
        # Comprehensive health checks
        startupProbe:
          httpGet:
            path: /
            port: 80
          failureThreshold: 30
          periodSeconds: 10
        
        livenessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 0
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3
        
        readinessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 5
          periodSeconds: 5
          timeoutSeconds: 3
          failureThreshold: 2
          successThreshold: 1
EOF

# Verify pod distribution across zones
kubectl get pods -n ha-demo -o wide \
  -L topology.kubernetes.io/zone

# Should see 2 pods per zone (6 total / 3 zones)
```

## Exercise 2: Pod Disruption Budgets (20 minutes)

### Step 3: Configure Pod Disruption Budgets

> **What:** Configure Pod Disruption Budgets.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Create PDB to ensure minimum availability during disruptions
cat <<EOF | kubectl apply -f -
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: web-app-pdb
  namespace: ha-demo
spec:
  minAvailable: 4  # At least 4 pods must be available
  selector:
    matchLabels:
      app: web-app
---
# Alternative: Specify max unavailable
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: web-app-pdb-max
  namespace: ha-demo
spec:
  maxUnavailable: 1  # Maximum 1 pod can be unavailable
  selector:
    matchLabels:
      app: web-app
---
# For critical services: minAvailable as percentage
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: critical-service-pdb
  namespace: ha-demo
spec:
  minAvailable: "75%"  # 75% of pods must remain
  selector:
    matchLabels:
      tier: critical
EOF

# Verify PDB status
kubectl get pdb -n ha-demo

# Test PDB by attempting drain
kubectl drain node-1 --ignore-daemonsets --delete-emptydir-data --dry-run=client
```

### Step 4: Test Controlled Disruption

> **What:** Test Controlled Disruption.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Deploy test application with PDB
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: pdb-test
  namespace: ha-demo
spec:
  replicas: 3
  selector:
    matchLabels:
      app: pdb-test
  template:
    metadata:
      labels:
        app: pdb-test
    spec:
      containers:
      - name: nginx
        image: nginx:1.25
        resources:
          requests:
            cpu: 50m
            memory: 64Mi
---
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: pdb-test
  namespace: ha-demo
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: pdb-test
EOF

# Attempt to delete pods - should be throttled by PDB
for i in $(kubectl get pods -n ha-demo -l app=pdb-test -o name); do
  kubectl delete $i -n ha-demo &
done

# Monitor PDB disruptions
kubectl get pdb pdb-test -n ha-demo -w
```

## Exercise 3: Stateful Workload HA (30 minutes)

### Step 5: Deploy HA PostgreSQL with Patroni

> **What:** Deploy HA PostgreSQL with Patroni.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Install Patroni operator for PostgreSQL HA
helm repo add postgres-operator-charts https://opensource.zalando.com/postgres-operator/charts/postgres-operator
helm repo update

helm install postgres-operator postgres-operator-charts/postgres-operator \
  --namespace postgres-operator \
  --create-namespace

# Deploy HA PostgreSQL cluster
cat <<EOF | kubectl apply -f -
apiVersion: "acid.zalan.do/v1"
kind: postgresql
metadata:
  name: ha-postgres-cluster
  namespace: ha-demo
spec:
  teamId: "ha-demo"
  volume:
    size: 10Gi
    storageClass: fast-ssd
  
  numberOfInstances: 3
  
  # Distribute across zones
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
      - matchExpressions:
        - key: topology.kubernetes.io/zone
          operator: In
          values:
          - us-east-1a
          - us-east-1b
          - us-east-1c
  
  # Pod anti-affinity
  podAntiAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
    - weight: 100
      podAffinityTerm:
        labelSelector:
          matchExpressions:
          - key: application
            operator: In
            values:
            - spilo
        topologyKey: kubernetes.io/hostname
  
  # Resource allocation
  resources:
    requests:
      cpu: 500m
      memory: 1Gi
    limits:
      cpu: 1000m
      memory: 2Gi
  
  # PostgreSQL configuration
  postgresql:
    version: "15"
    parameters:
      max_connections: "200"
      shared_buffers: "256MB"
      effective_cache_size: "1GB"
      maintenance_work_mem: "64MB"
      checkpoint_completion_target: "0.9"
      wal_buffers: "16MB"
      default_statistics_target: "100"
      random_page_cost: "1.1"
      effective_io_concurrency: "200"
  
  # Users
  users:
    app_user:
    - superuser
    - createdb
  
  databases:
    app_db: app_user
  
  # Patroni configuration
  patroni:
    ttl: 30
    loop_wait: 10
    retry_timeout: 10
    maximum_lag_on_failover: 1048576
    
  # Backup configuration
  enableLogicalBackup: true
  logicalBackupSchedule: "30 2 * * *"
EOF

# Wait for cluster to be ready
kubectl wait --for=condition=ready pod \
  -l application=spilo,cluster-name=ha-postgres-cluster \
  -n ha-demo \
  --timeout=600s

# Check cluster status
kubectl get postgresql -n ha-demo
kubectl get pods -n ha-demo -l application=spilo

# Test failover by deleting master pod
MASTER_POD=$(kubectl get pods -n ha-demo \
  -l application=spilo,cluster-name=ha-postgres-cluster,spilo-role=master \
  -o name)
kubectl delete $MASTER_POD -n ha-demo

# Watch automatic failover
kubectl get pods -n ha-demo -l application=spilo -w
```

### Step 6: Deploy HA Redis with Sentinel

> **What:** Deploy HA Redis with Sentinel.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Deploy Redis with Sentinel for HA
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update

helm install redis-ha bitnami/redis \
  --namespace ha-demo \
  --set architecture=replication \
  --set sentinel.enabled=true \
  --set sentinel.quorum=2 \
  --set master.persistence.size=8Gi \
  --set replica.replicaCount=3 \
  --set replica.persistence.size=8Gi \
  --set sentinel.downAfterMilliseconds=5000 \
  --set sentinel.failoverTimeout=10000 \
  --set topologySpreadConstraints[0].maxSkew=1 \
  --set topologySpreadConstraints[0].topologyKey=topology.kubernetes.io/zone \
  --set topologySpreadConstraints[0].whenUnsatisfiable=DoNotSchedule

# Verify Redis cluster
kubectl get pods -n ha-demo -l app.kubernetes.io/name=redis

# Test Redis Sentinel failover
MASTER_POD=$(kubectl get pods -n ha-demo \
  -l app.kubernetes.io/component=master \
  -o name)

# Get master info before deletion
kubectl exec -n ha-demo $MASTER_POD -- redis-cli INFO replication

# Delete master to trigger failover
kubectl delete $MASTER_POD -n ha-demo

# Watch Sentinel elect new master
kubectl logs -n ha-demo -l app.kubernetes.io/component=sentinel -f --tail=50
```

## Exercise 4: Advanced Health Checks (20 minutes)

### Step 7: Implement Comprehensive Health Checks

> **What:** Implement Comprehensive Health Checks.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: health-check-demo
  namespace: ha-demo
spec:
  replicas: 3
  selector:
    matchLabels:
      app: health-check-demo
  template:
    metadata:
      labels:
        app: health-check-demo
    spec:
      containers:
      - name: app
        image: hashicorp/http-echo:latest
        args:
        - "-text=Healthy"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
        
        # Startup probe - for slow-starting apps
        startupProbe:
          httpGet:
            path: /
            port: 8080
          failureThreshold: 30  # 30 * 10s = 5 minutes max startup
          periodSeconds: 10
          timeoutSeconds: 3
        
        # Liveness probe - restart if unhealthy
        livenessProbe:
          httpGet:
            path: /
            port: 8080
            httpHeaders:
            - name: X-Liveness-Check
              value: "true"
          initialDelaySeconds: 0  # Startup probe handles initial delay
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3  # Restart after 30s of failures
          successThreshold: 1
        
        # Readiness probe - remove from service if not ready
        readinessProbe:
          httpGet:
            path: /
            port: 8080
            httpHeaders:
            - name: X-Readiness-Check
              value: "true"
          initialDelaySeconds: 5
          periodSeconds: 5
          timeoutSeconds: 3
          failureThreshold: 2  # Remove after 10s of failures
          successThreshold: 1  # Add back after 1 success
        
        resources:
          requests:
            cpu: 50m
            memory: 64Mi
          limits:
            cpu: 100m
            memory: 128Mi
---
# Advanced health check with exec probe
apiVersion: apps/v1
kind: Deployment
metadata:
  name: exec-health-check
  namespace: ha-demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: exec-health-check
  template:
    metadata:
      labels:
        app: exec-health-check
    spec:
      containers:
      - name: app
        image: busybox:latest
        command:
        - sh
        - -c
        - |
          # Create health check file on startup
          touch /tmp/healthy
          # Keep container running
          while true; do sleep 30; done
        
        livenessProbe:
          exec:
            command:
            - sh
            - -c
            - |
              # Check if health file exists and is recent
              if [ -f /tmp/healthy ]; then
                if [ $(($(date +%s) - $(stat -c %Y /tmp/healthy))) -lt 300 ]; then
                  exit 0
                fi
              fi
              exit 1
          initialDelaySeconds: 10
          periodSeconds: 10
        
        readinessProbe:
          exec:
            command:
            - test
            - -f
            - /tmp/healthy
          initialDelaySeconds: 5
          periodSeconds: 5
EOF
```

### Step 8: Configure gRPC Health Checks

> **What:** Configure gRPC Health Checks.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: grpc-service
  namespace: ha-demo
spec:
  replicas: 3
  selector:
    matchLabels:
      app: grpc-service
  template:
    metadata:
      labels:
        app: grpc-service
    spec:
      containers:
      - name: grpc-app
        image: grpcui/grpcui:latest
        ports:
        - name: grpc
          containerPort: 9090
        
        # gRPC liveness probe
        livenessProbe:
          grpc:
            port: 9090
            service: grpc.health.v1.Health
          initialDelaySeconds: 10
          periodSeconds: 10
        
        # gRPC readiness probe
        readinessProbe:
          grpc:
            port: 9090
          initialDelaySeconds: 5
          periodSeconds: 5
EOF
```

## Exercise 5: Control Plane HA (25 minutes)

### Step 9: Configure HA etcd Cluster

> **What:** Configure HA etcd Cluster.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Deploy external etcd cluster for control plane HA
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: etcd
  namespace: kube-system
spec:
  serviceName: etcd
  replicas: 3
  selector:
    matchLabels:
      app: etcd
  template:
    metadata:
      labels:
        app: etcd
    spec:
      # Anti-affinity to spread across nodes
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchLabels:
                app: etcd
            topologyKey: kubernetes.io/hostname
      
      containers:
      - name: etcd
        image: quay.io/coreos/etcd:v3.5.9
        ports:
        - name: client
          containerPort: 2379
        - name: peer
          containerPort: 2380
        env:
        - name: ETCD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: ETCD_INITIAL_CLUSTER
          value: "etcd-0=http://etcd-0.etcd:2380,etcd-1=http://etcd-1.etcd:2380,etcd-2=http://etcd-2.etcd:2380"
        - name: ETCD_INITIAL_CLUSTER_STATE
          value: "new"
        - name: ETCD_INITIAL_CLUSTER_TOKEN
          value: "etcd-cluster"
        - name: ETCD_LISTEN_CLIENT_URLS
          value: "http://0.0.0.0:2379"
        - name: ETCD_LISTEN_PEER_URLS
          value: "http://0.0.0.0:2380"
        - name: ETCD_ADVERTISE_CLIENT_URLS
          value: "http://$(ETCD_NAME).etcd:2379"
        - name: ETCD_INITIAL_ADVERTISE_PEER_URLS
          value: "http://$(ETCD_NAME).etcd:2380"
        - name: ETCD_DATA_DIR
          value: "/var/lib/etcd"
        volumeMounts:
        - name: data
          mountPath: /var/lib/etcd
        
        livenessProbe:
          exec:
            command:
            - etcdctl
            - endpoint
            - health
          initialDelaySeconds: 30
          periodSeconds: 10
        
        readinessProbe:
          exec:
            command:
            - etcdctl
            - endpoint
            - health
          initialDelaySeconds: 10
          periodSeconds: 5
  
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 10Gi
---
apiVersion: v1
kind: Service
metadata:
  name: etcd
  namespace: kube-system
spec:
  clusterIP: None  # Headless service
  selector:
    app: etcd
  ports:
  - name: client
    port: 2379
  - name: peer
    port: 2380
EOF

# Verify etcd cluster health
kubectl exec -n kube-system etcd-0 -- etcdctl \
  --endpoints=http://etcd-0.etcd:2379,http://etcd-1.etcd:2379,http://etcd-2.etcd:2379 \
  endpoint health

kubectl exec -n kube-system etcd-0 -- etcdctl \
  --endpoints=http://etcd-0.etcd:2379 \
  member list
```

### Step 10: Deploy HA Load Balancer

> **What:** Deploy HA Load Balancer.
> **Why:** This adds zone spread and workload budgets before you test service continuity.


```bash
# Deploy HAProxy for API server load balancing
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: haproxy-config
  namespace: kube-system
data:
  haproxy.cfg: |
    global
      log stdout local0
      maxconn 4096
    
    defaults
      mode tcp
      log global
      option tcplog
      option dontlognull
      timeout connect 5000ms
      timeout client 50000ms
      timeout server 50000ms
    
    frontend kube-apiserver
      bind *:6443
      default_backend kube-apiserver-backend
    
    backend kube-apiserver-backend
      balance roundrobin
      option httpchk GET /healthz
      http-check expect status 200
      server master-1 master-1:6443 check
      server master-2 master-2:6443 check
      server master-3 master-3:6443 check
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: haproxy-lb
  namespace: kube-system
spec:
  replicas: 2
  selector:
    matchLabels:
      app: haproxy-lb
  template:
    metadata:
      labels:
        app: haproxy-lb
    spec:
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
          - labelSelector:
              matchLabels:
                app: haproxy-lb
            topologyKey: kubernetes.io/hostname
      
      containers:
      - name: haproxy
        image: haproxy:2.8-alpine
        ports:
        - containerPort: 6443
        volumeMounts:
        - name: config
          mountPath: /usr/local/etc/haproxy
        
        livenessProbe:
          tcpSocket:
            port: 6443
          periodSeconds: 10
        
        readinessProbe:
          tcpSocket:
            port: 6443
          periodSeconds: 5
      
      volumes:
      - name: config
        configMap:
          name: haproxy-config
---
apiVersion: v1
kind: Service
metadata:
  name: haproxy-lb
  namespace: kube-system
spec:
  selector:
    app: haproxy-lb
  ports:
  - port: 6443
    targetPort: 6443
  type: LoadBalancer
EOF
```

## Validation

```bash
# Check pod distribution across zones
kubectl get pods -n ha-demo -o wide \
  -L topology.kubernetes.io/zone | \
  awk '{print $NF}' | sort | uniq -c

# Verify PDBs are protecting workloads
kubectl get pdb -n ha-demo

# Test HA by cordoning nodes
kubectl cordon node-1
kubectl get pods -n ha-demo -w

# Test database failover
kubectl delete pod -n ha-demo ha-postgres-cluster-0

# Monitor automatic recovery
kubectl get pods -n ha-demo -l application=spilo -w

# Generate HA compliance report
cat <<'EOF' > ha-report.sh
#!/bin/bash

echo "=== High Availability Report ==="
echo
echo "Pod Distribution:"
kubectl get pods -n ha-demo -o wide | awk '{print $7}' | sort | uniq -c

echo
echo "Pod Disruption Budgets:"
kubectl get pdb -n ha-demo

echo
echo "Health Check Status:"
for deploy in $(kubectl get deploy -n ha-demo -o name); do
  echo "$deploy:"
  kubectl get $deploy -n ha-demo -o jsonpath='{.status.conditions[?(@.type=="Available")].status}'
  echo
done

echo
echo "StatefulSet Status:"
kubectl get statefulset -n ha-demo
EOF

chmod +x ha-report.sh
./ha-report.sh
```

## Key Learnings

1. **Zone distribution** - Spread across failure domains
2. **Pod disruption budgets** - Protect during maintenance
3. **Topology spread** - Even distribution across topology
4. **Health checks** - Startup, liveness, readiness probes
5. **Stateful HA** - Patroni for PostgreSQL, Sentinel for Redis
6. **Anti-affinity** - Avoid single points of failure
7. **Control plane HA** - Multiple masters, etcd cluster

## Troubleshooting

**Pods not spreading across zones:**
```bash
# Check node labels
kubectl get nodes -L topology.kubernetes.io/zone

# Review topology spread constraints
kubectl describe pod <pod-name> | grep -A 10 "Topology Spread Constraints"
```

**PDB blocking operations:**
```bash
# Check PDB status
kubectl get pdb -n ha-demo -o yaml

# Temporarily delete PDB (emergency only)
kubectl delete pdb <pdb-name> -n ha-demo
```

**Database failover not working:**
```bash
# Check Patroni/Sentinel logs
kubectl logs -n ha-demo <pod-name> --tail=100

# Verify quorum requirements
kubectl exec -n ha-demo <sentinel-pod> -- redis-cli SENTINEL ckquorum mymaster
```

## Cleanup

```bash
kubectl delete namespace ha-demo
helm uninstall postgres-operator -n postgres-operator
helm uninstall redis-ha -n ha-demo
```

## References

- [Pod Disruption Budgets](https://kubernetes.io/docs/concepts/workloads/pods/disruptions/)
- [Topology Spread Constraints](https://kubernetes.io/docs/concepts/scheduling-eviction/topology-spread-constraints/)
- [Patroni Documentation](https://patroni.readthedocs.io/)
- [Redis Sentinel](https://redis.io/docs/management/sentinel/)
