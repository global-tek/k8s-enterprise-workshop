# Lab 02: Deploy Sample Application

## Objective
Deploy a complete application stack with ConfigMaps, Secrets, Services, and Horizontal Pod Autoscaling.

## Duration
45-60 minutes

## Prerequisites
- Completed Lab 01: HA Cluster Setup
- kubectl configured with cluster access
- Basic understanding of Kubernetes resources

## Learning Outcomes
- Create and manage namespaces
- Use ConfigMaps for application configuration
- Secure sensitive data with Secrets
- Expose applications with Services
- Configure Horizontal Pod Autoscaler (HPA)
- Implement health checks (liveness and readiness probes)

## Architecture

```
┌──────────────────────────────────────────┐
│         Namespace: my-app                │
│                                          │
│  ┌────────────┐                          │
│  │  Service   │ (ClusterIP)              │
│  │  my-app    │                          │
│  │  :80       │                          │
│  └─────┬──────┘                          │
│        │                                 │
│  ┌─────▼──────────────────────┐          │
│  │    Deployment (my-app)     │          │
│  │    Replicas: 2-5 (HPA)     │          │
│  └─────┬──────────────────────┘          │
│        │                                 │
│  ┌─────▼─────┐  ┌──────────┐            │
│  │   Pod 1   │  │  Pod 2   │  ...       │
│  │           │  │          │            │
│  │ ConfigMap │  │ Secret   │            │
│  │ mounted   │  │ mounted  │            │
│  └───────────┘  └──────────┘            │
└──────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Create Namespace

> **What:** Create Namespace.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


```bash
# Create namespace
kubectl create namespace my-app

# Set as default for current context
kubectl config set-context --current --namespace=my-app

# Verify
kubectl get namespaces
kubectl config view --minify | grep namespace:
```

### Step 2: Create ConfigMap

> **What:** Create ConfigMap.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


ConfigMaps store non-sensitive configuration data.

**Create from literal values:**
```bash
kubectl create configmap app-config \
  --from-literal=APP_ENV=production \
  --from-literal=APP_DEBUG=false \
  --from-literal=LOG_LEVEL=info \
  --namespace=my-app
```

**Or create from YAML:**
```yaml
# app-configmap.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
  namespace: my-app
data:
  APP_ENV: "production"
  APP_DEBUG: "false"
  LOG_LEVEL: "info"
  app.properties: |
    database.host=postgres.default.svc.cluster.local
    database.port=5432
    cache.enabled=true
    cache.ttl=300
```

```bash
kubectl apply -f app-configmap.yaml
```

**Verify ConfigMap:**
```bash
kubectl get configmap app-config -n my-app
kubectl describe configmap app-config -n my-app
```

### Step 3: Create Secret

> **What:** Create Secret.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


Secrets store sensitive data like passwords and API keys.

**Create from literal values:**
```bash
kubectl create secret generic app-secrets \
  --from-literal=DATABASE_PASSWORD=SuperSecret123 \
  --from-literal=API_KEY=abc123xyz789 \
  --namespace=my-app
```

**Or create from YAML (base64 encoded):**
```bash
# Encode values
echo -n 'SuperSecret123' | base64  # U3VwZXJTZWNyZXQxMjM=
echo -n 'abc123xyz789' | base64    # YWJjMTIzeHl6Nzg5
```

```yaml
# app-secret.yaml
apiVersion: v1
kind: Secret
metadata:
  name: app-secrets
  namespace: my-app
type: Opaque
data:
  DATABASE_PASSWORD: U3VwZXJTZWNyZXQxMjM=
  API_KEY: YWJjMTIzeHl6Nzg5
```

```bash
kubectl apply -f app-secret.yaml
```

**Verify Secret:**
```bash
kubectl get secret app-secrets -n my-app
kubectl describe secret app-secrets -n my-app

# View decoded values (be careful in production!)
kubectl get secret app-secrets -n my-app -o jsonpath='{.data.DATABASE_PASSWORD}' | base64 -d
```

### Step 4: Create Deployment

> **What:** Create Deployment.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


Create a deployment that uses the ConfigMap and Secret.

```yaml
# app-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: my-app
  namespace: my-app
  labels:
    app: my-app
    version: v1
spec:
  replicas: 2
  selector:
    matchLabels:
      app: my-app
  template:
    metadata:
      labels:
        app: my-app
        version: v1
    spec:
      containers:
      - name: app
        image: nginx:alpine
        ports:
        - containerPort: 80
          name: http
        
        # Environment variables from ConfigMap
        env:
        - name: APP_ENV
          valueFrom:
            configMapKeyRef:
              name: app-config
              key: APP_ENV
        - name: LOG_LEVEL
          valueFrom:
            configMapKeyRef:
              name: app-config
              key: LOG_LEVEL
        
        # Environment variables from Secret
        - name: DATABASE_PASSWORD
          valueFrom:
            secretKeyRef:
              name: app-secrets
              key: DATABASE_PASSWORD
        - name: API_KEY
          valueFrom:
            secretKeyRef:
              name: app-secrets
              key: API_KEY
        
        # Mount ConfigMap as file
        volumeMounts:
        - name: config-volume
          mountPath: /etc/config
          readOnly: true
        
        # Resource limits and requests
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
        
        # Liveness probe
        livenessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 15
          periodSeconds: 10
          timeoutSeconds: 5
          failureThreshold: 3
        
        # Readiness probe
        readinessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 5
          periodSeconds: 5
          timeoutSeconds: 3
          successThreshold: 1
          failureThreshold: 3
      
      volumes:
      - name: config-volume
        configMap:
          name: app-config
          items:
          - key: app.properties
            path: app.properties
```

```bash
kubectl apply -f app-deployment.yaml

# Watch deployment rollout
kubectl rollout status deployment/my-app -n my-app

# Check pods
kubectl get pods -n my-app -o wide
```

### Step 5: Verify Configuration

> **What:** Verify Configuration.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


```bash
# Check environment variables in pod
POD=$(kubectl get pod -n my-app -l app=my-app -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n my-app $POD -- env | grep -E 'APP_|LOG_|DATABASE_|API_'

# Check mounted config file
kubectl exec -n my-app $POD -- cat /etc/config/app.properties

# Test liveness probe endpoint
kubectl exec -n my-app $POD -- wget -O- http://localhost:80/
```

### Step 6: Create Service

> **What:** Create Service.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


Expose the application internally.

```yaml
# app-service.yaml
apiVersion: v1
kind: Service
metadata:
  name: my-app
  namespace: my-app
  labels:
    app: my-app
spec:
  type: ClusterIP
  selector:
    app: my-app
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
    name: http
  sessionAffinity: None
```

```bash
kubectl apply -f app-service.yaml

# Verify service
kubectl get service my-app -n my-app
kubectl describe service my-app -n my-app

# Check endpoints
kubectl get endpoints my-app -n my-app
```

### Step 7: Test Service Connectivity

> **What:** Test Service Connectivity.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


```bash
# Test from within cluster
kubectl run test-pod --rm -it --image=busybox --namespace=my-app -- sh

# Inside the pod, test service:
wget -qO- http://my-app.my-app.svc.cluster.local

# Or test DNS resolution
nslookup my-app.my-app.svc.cluster.local

# Exit the test pod
exit
```

### Step 8: Configure Horizontal Pod Autoscaler

> **What:** Configure Horizontal Pod Autoscaler.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


HPA automatically scales pods based on CPU/memory usage.

**Install metrics-server (if not already installed):**
```bash
# Check if metrics-server exists
kubectl get deployment -n kube-system | grep metrics-server

# If not found, install it
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Patch for Kind (insecure TLS)
kubectl patch deployment metrics-server -n kube-system --type='json' \
  -p='[{"op": "add", "path": "/spec/template/spec/containers/0/args/-", "value": "--kubelet-insecure-tls"}]'

# Wait for it to be ready
kubectl wait --for=condition=available --timeout=300s deployment/metrics-server -n kube-system

# Verify it's working
kubectl top nodes
```

**Create HPA:**
```yaml
# app-hpa.yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: my-app-hpa
  namespace: my-app
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: my-app
  minReplicas: 2
  maxReplicas: 5
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 50  # Lower threshold for demo with nginx
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 300
      policies:
      - type: Percent
        value: 50
        periodSeconds: 60
    scaleUp:
      stabilizationWindowSeconds: 0
      policies:
      - type: Percent
        value: 100
        periodSeconds: 30
      - type: Pods
        value: 2
        periodSeconds: 30
      selectPolicy: Max
```

```bash
kubectl apply -f app-hpa.yaml

# Check HPA status
kubectl get hpa my-app-hpa -n my-app
kubectl describe hpa my-app-hpa -n my-app

# Watch HPA (updates every 15s)
kubectl get hpa my-app-hpa -n my-app --watch
```

### Step 9: Test Autoscaling

> **What:** Test Autoscaling.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


**Generate load to trigger scaling:**
```bash
# Create multiple load generators for sufficient CPU load
kubectl run load-generator-1 --image=busybox --namespace=my-app -- \
  /bin/sh -c "while true; do wget -q -O- http://my-app.my-app.svc.cluster.local; done"

kubectl run load-generator-2 --image=busybox --namespace=my-app -- \
  /bin/sh -c "while true; do wget -q -O- http://my-app.my-app.svc.cluster.local; done"

kubectl run load-generator-3 --image=busybox --namespace=my-app -- \
  /bin/sh -c "while true; do wget -q -O- http://my-app.my-app.svc.cluster.local; done"

# For more aggressive load, use parallel requests:
kubectl run load-generator-4 --image=busybox --namespace=my-app -- \
  /bin/sh -c "while true; do wget -q -O- http://my-app & wget -q -O- http://my-app & wget -q -O- http://my-app & wait; done"
```

**Note:** nginx is very efficient, so you need multiple load generators to reach the CPU threshold. For production workloads with more CPU-intensive applications, fewer load generators would be needed.

**In another terminal, watch scaling:**
```bash
# Watch HPA
kubectl get hpa my-app-hpa -n my-app --watch

# Watch pods
kubectl get pods -n my-app --watch

# Check resource usage
kubectl top pods -n my-app
```

**Stop load generation:**
```bash
# Delete load generators
kubectl delete pod load-generator-1 load-generator-2 load-generator-3 load-generator-4 -n my-app

# Watch scale-down (takes ~5 minutes due to stabilizationWindowSeconds)
kubectl get hpa my-app-hpa -n my-app --watch
```

**Understanding HPA behavior:**
- **Scale-up**: Happens quickly when CPU > threshold (within 30-60s)
- **Scale-down**: Delayed by 5 minutes (300s stabilizationWindowSeconds) to prevent flapping
- **CPU %**: Calculated as `(current usage / requested resources) * 100`
- Example: Pod using 50m CPU with 100m request = 50% utilization

### Step 10: Update Application Configuration

> **What:** Update Application Configuration.
> **Why:** This builds the application stack that later exercises will configure with ConfigMaps, Secrets, Services, and autoscaling.


**Update ConfigMap:**
```bash
kubectl edit configmap app-config -n my-app
# Change LOG_LEVEL from "info" to "debug"
```

**Rolling restart to pick up changes:**
```bash
kubectl rollout restart deployment/my-app -n my-app
kubectl rollout status deployment/my-app -n my-app

# Verify change
POD=$(kubectl get pod -n my-app -l app=my-app -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n my-app $POD -- env | grep LOG_LEVEL
```

## Validation

Verify the following:

- [ ] Namespace `my-app` exists
- [ ] ConfigMap `app-config` contains correct values
- [ ] Secret `app-secrets` exists (values encrypted at rest)
- [ ] Deployment `my-app` has 2 running pods
- [ ] Pods have environment variables from ConfigMap and Secret
- [ ] ConfigMap file is mounted at `/etc/config/app.properties`
- [ ] Service `my-app` routes traffic to pods
- [ ] Service is accessible from within cluster
- [ ] HPA is configured with min=2, max=5 replicas
- [ ] HPA responds to load by scaling up
- [ ] Pods scale down after load decreases

## Cleanup

```bash
# Delete all resources in namespace
kubectl delete namespace my-app

# Or delete individually
kubectl delete hpa my-app-hpa -n my-app
kubectl delete service my-app -n my-app
kubectl delete deployment my-app -n my-app
kubectl delete configmap app-config -n my-app
kubectl delete secret app-secrets -n my-app
kubectl delete namespace my-app
```

## Troubleshooting

### Issue: Pods not starting
```bash
# Check pod status
kubectl describe pod <pod-name> -n my-app

# Check events
kubectl get events -n my-app --sort-by='.lastTimestamp'

# Check logs
kubectl logs <pod-name> -n my-app
```

### Issue: ConfigMap/Secret not mounted
```bash
# Verify ConfigMap exists
kubectl get configmap app-config -n my-app

# Check volume mounts
kubectl describe pod <pod-name> -n my-app | grep -A 10 Mounts

# Check inside pod
kubectl exec -n my-app <pod-name> -- ls -la /etc/config
```

### Issue: Service not routing traffic
```bash
# Check service endpoints
kubectl get endpoints my-app -n my-app

# Verify pod labels match service selector
kubectl get pods -n my-app --show-labels
kubectl describe service my-app -n my-app | grep Selector

# Check pod IPs match endpoints
kubectl get pods -n my-app -o wide
```

### Issue: HPA not scaling
```bash
# Check if metrics-server is installed and running
kubectl get deployment -n kube-system | grep metrics-server
kubectl get pods -n kube-system -l k8s-app=metrics-server

# Test metrics collection
kubectl top nodes
kubectl top pods -n my-app

# Check HPA status
kubectl describe hpa my-app-hpa -n my-app

# Verify resource requests are set (required for HPA)
kubectl get deployment my-app -n my-app -o yaml | grep -A 5 resources

# Check metrics-server logs if not working
kubectl logs -n kube-system -l k8s-app=metrics-server
```

**If HPA shows metrics but doesn't scale:**
```bash
# Check current utilization vs threshold
kubectl get hpa my-app-hpa -n my-app
# Example: cpu: 45%/70% means 45% usage vs 70% threshold (won't scale)

# For demo purposes with nginx, lower the threshold:
kubectl patch hpa my-app-hpa -n my-app --type='json' \
  -p='[{"op": "replace", "path": "/spec/metrics/0/resource/target/averageUtilization", "value": 30}]'

# Or increase load generation (create more load-generator pods)
```

**Key points:**
- HPA calculates: `utilization = (current_usage / requested_resources) * 100`
- nginx is very efficient - needs aggressive load or lower threshold for demos
- Production apps (APIs, databases) typically use higher thresholds (70-80%)

## Best Practices

1. **Namespaces**: Use namespaces to isolate environments (dev, staging, prod)
2. **ConfigMaps**: Store non-sensitive configuration; update via rolling restart
3. **Secrets**: Use for sensitive data; consider external secret managers (Vault)
4. **Labels**: Use consistent labeling scheme (`app`, `version`, `environment`)
5. **Health Checks**: Always implement liveness and readiness probes
6. **Resource Limits**: Set requests and limits to prevent resource starvation
7. **HPA**: Start conservative (70% CPU), tune based on metrics
8. **Monitoring**: Use `kubectl top` and Prometheus for resource monitoring

## Key Takeaways

1. **ConfigMaps** store configuration as environment variables or mounted files
2. **Secrets** are base64-encoded but not encrypted by default
3. **Services** provide stable endpoints for pods with matching labels
4. **HPA** requires resource requests to calculate utilization percentages
5. **Health probes** prevent traffic to unhealthy pods
6. **Rolling updates** ensure zero-downtime deployments

## Additional Challenges

1. **Multi-container pod**: Add a sidecar container for logging
2. **Init containers**: Use init container to wait for dependency
3. **NodePort service**: Expose service externally
4. **ConfigMap from file**: Create ConfigMap from `application.yaml` file
5. **Memory-based HPA**: Create HPA that scales on memory instead of CPU

## Next Lab

Proceed to **[Lab 03: Resource Management](../lab-03-resource-management)** to learn about Resource Quotas and Limit Ranges.

---

**Questions?** Review the [module documentation](../../docs/01-foundation/README.md) or consult the [troubleshooting guide](../../docs/TROUBLESHOOTING.md).
