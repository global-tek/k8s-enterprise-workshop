# Project 01: Production-Ready Web Application with Complete Networking Stack

## Project Overview

Deploy a complete three-tier web application (frontend, backend, database) with production-grade networking using all components from Module 02: Calico CNI, NGINX Ingress, MetalLB, External DNS, and network policies.

## Scenario

You are deploying an e-commerce platform called "CloudMart" that requires:
- High availability across multiple replicas
- External access via custom domain
- Load balancing for services
- Automated DNS management
- Zero-trust network segmentation
- TLS/SSL termination
- Rate limiting and security controls

## Duration

3-4 hours

## Prerequisites

- Completed all Module 02 labs
- KinD or similar Kubernetes cluster
- Domain name or ability to use local DNS (for testing)
- Understanding of network policies and ingress routing

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                     Internet / External Users                   │
└───────────────────────────┬────────────────────────────────────┘
                            │
                            │ HTTPS (cloudmart.example.com)
                            │
┌───────────────────────────▼────────────────────────────────────┐
│                      External DNS                               │
│               (Automatic A/CNAME records)                       │
└───────────────────────────┬────────────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────────────┐
│                      MetalLB LoadBalancer                       │
│                   (IP: 172.18.255.200/201)                      │
└───────────────────────────┬────────────────────────────────────┘
                            │
┌───────────────────────────▼────────────────────────────────────┐
│                    NGINX Ingress Controller                     │
│  - TLS termination                                              │
│  - Path-based routing                                           │
│  - Rate limiting                                                │
│  - Headers/rewrites                                             │
└───────────────────────────┬────────────────────────────────────┘
                            │
        ┌───────────────────┼───────────────────┐
        │                   │                   │
        ▼                   ▼                   ▼
┌──────────────┐    ┌──────────────┐    ┌──────────────┐
│   Frontend   │    │   Backend    │    │   Admin UI   │
│   Service    │    │   Service    │    │   Service    │
│   (3 pods)   │    │   (3 pods)   │    │   (2 pods)   │
└──────┬───────┘    └──────┬───────┘    └──────────────┘
       │                   │
       │  Allowed by       │  Allowed by
       │  NetworkPolicy    │  NetworkPolicy
       │                   │
       │                   ▼
       │           ┌──────────────┐
       └──────────►│   Database   │
                   │   Service    │
                   │   (StatefulSet)│
                   └──────────────┘
                   
┌────────────────────────────────────────────────────────────────┐
│              Calico Network Policies (Zero-Trust)               │
│                                                                 │
│  1. Frontend → Backend (port 8080 only)                        │
│  2. Backend → Database (port 5432 only)                        │
│  3. Admin UI → Database (read-only port 5433)                  │
│  4. Block all other traffic                                    │
└────────────────────────────────────────────────────────────────┘
```

## Project Requirements

### Functional Requirements

1. **Frontend Service**
   - React/Vue application serving static content
   - Accessible via `cloudmart.example.com`
   - HTTPS with valid certificate
   - 3 replicas for high availability

2. **Backend API Service**
   - RESTful API for business logic
   - Accessible via `cloudmart.example.com/api`
   - Only frontend can communicate with backend
   - 3 replicas with load balancing

3. **Database**
   - PostgreSQL StatefulSet
   - Only backend can write to database
   - Admin UI has read-only access
   - Persistent storage

4. **Admin Interface**
   - Accessible via `admin.cloudmart.example.com`
   - Restricted to specific IP ranges
   - Basic authentication

5. **Network Security**
   - Zero-trust network policies
   - No pod-to-pod traffic except explicitly allowed
   - Default deny all ingress/egress

### Non-Functional Requirements

1. **High Availability**: Minimum 3 replicas for stateless services
2. **Performance**: Response time < 200ms for API calls
3. **Security**: All external traffic via HTTPS with TLS 1.2+
4. **DNS**: Automatic DNS record creation
5. **Observability**: All services expose /metrics endpoint

## Implementation Steps

### Phase 1: Infrastructure Setup (30 minutes)

#### Step 1: Create Project Namespace and Labels

```bash
# Create namespace
kubectl create namespace cloudmart

# Label for Calico network policies
kubectl label namespace cloudmart network-policy=enabled

# Add resource quotas
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: cloudmart-quota
  namespace: cloudmart
spec:
  hard:
    requests.cpu: "10"
    requests.memory: 20Gi
    persistentvolumeclaims: "5"
    services.loadbalancers: "2"
EOF
```

#### Step 2: Create TLS Certificates

```bash
# Generate self-signed certificate (for testing)
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout cloudmart-tls.key \
  -out cloudmart-tls.crt \
  -subj "/CN=cloudmart.example.com/O=CloudMart"

openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout admin-tls.key \
  -out admin-tls.crt \
  -subj "/CN=admin.cloudmart.example.com/O=CloudMart"

# Create Kubernetes secrets
kubectl create secret tls cloudmart-tls-secret \
  --cert=cloudmart-tls.crt \
  --key=cloudmart-tls.key \
  -n cloudmart

kubectl create secret tls admin-tls-secret \
  --cert=admin-tls.crt \
  --key=admin-tls.key \
  -n cloudmart

# Create basic auth for admin
htpasswd -c auth admin
kubectl create secret generic admin-auth \
  --from-file=auth \
  -n cloudmart
```

### Phase 2: Database Deployment (30 minutes)

#### Step 3: Deploy PostgreSQL StatefulSet

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: postgres-config
  namespace: cloudmart
data:
  POSTGRES_DB: cloudmart
  POSTGRES_USER: cloudmart
---
apiVersion: v1
kind: Secret
metadata:
  name: postgres-secret
  namespace: cloudmart
type: Opaque
stringData:
  POSTGRES_PASSWORD: supersecurepassword123
---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: cloudmart
  labels:
    app: postgres
    tier: database
spec:
  ports:
  - port: 5432
    name: postgres
  clusterIP: None
  selector:
    app: postgres
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgres
  namespace: cloudmart
spec:
  serviceName: postgres
  replicas: 1
  selector:
    matchLabels:
      app: postgres
      tier: database
  template:
    metadata:
      labels:
        app: postgres
        tier: database
    spec:
      containers:
      - name: postgres
        image: postgres:14
        ports:
        - containerPort: 5432
          name: postgres
        envFrom:
        - configMapRef:
            name: postgres-config
        - secretRef:
            name: postgres-secret
        volumeMounts:
        - name: postgres-storage
          mountPath: /var/lib/postgresql/data
        resources:
          requests:
            cpu: 500m
            memory: 1Gi
          limits:
            cpu: 1000m
            memory: 2Gi
  volumeClaimTemplates:
  - metadata:
      name: postgres-storage
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 10Gi
EOF

# Wait for database
kubectl wait --for=condition=ready pod -l app=postgres -n cloudmart --timeout=300s
```

### Phase 3: Backend API Deployment (45 minutes)

#### Step 4: Deploy Backend Service

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: backend-config
  namespace: cloudmart
data:
  DATABASE_URL: "postgresql://cloudmart:supersecurepassword123@postgres:5432/cloudmart"
  API_PORT: "8080"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: cloudmart
  labels:
    app: backend
    tier: api
spec:
  replicas: 3
  selector:
    matchLabels:
      app: backend
      tier: api
  template:
    metadata:
      labels:
        app: backend
        tier: api
    spec:
      containers:
      - name: backend
        image: your-registry/cloudmart-backend:v1.0
        # For demo, use generic API image
        # image: kennethreitz/httpbin
        ports:
        - containerPort: 8080
          name: http
        envFrom:
        - configMapRef:
            name: backend-config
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
          initialDelaySeconds: 10
          periodSeconds: 5
        resources:
          requests:
            cpu: 200m
            memory: 256Mi
          limits:
            cpu: 500m
            memory: 512Mi
---
apiVersion: v1
kind: Service
metadata:
  name: backend
  namespace: cloudmart
  labels:
    app: backend
    tier: api
spec:
  selector:
    app: backend
    tier: api
  ports:
  - port: 8080
    targetPort: 8080
    name: http
  type: ClusterIP
EOF

kubectl wait --for=condition=ready pod -l app=backend -n cloudmart --timeout=300s
```

### Phase 4: Frontend Deployment (45 minutes)

#### Step 5: Deploy Frontend Application

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: frontend-config
  namespace: cloudmart
data:
  BACKEND_URL: "http://backend:8080"
  APP_NAME: "CloudMart E-Commerce"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: cloudmart
  labels:
    app: frontend
    tier: web
spec:
  replicas: 3
  selector:
    matchLabels:
      app: frontend
      tier: web
  template:
    metadata:
      labels:
        app: frontend
        tier: web
    spec:
      containers:
      - name: frontend
        image: nginx:alpine
        ports:
        - containerPort: 80
          name: http
        volumeMounts:
        - name: nginx-config
          mountPath: /etc/nginx/conf.d
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 250m
            memory: 256Mi
      volumes:
      - name: nginx-config
        configMap:
          name: frontend-nginx-config
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: frontend-nginx-config
  namespace: cloudmart
data:
  default.conf: |
    server {
      listen 80;
      server_name cloudmart.example.com;
      
      location / {
        root /usr/share/nginx/html;
        index index.html;
        try_files \$uri \$uri/ /index.html;
      }
      
      location /api/ {
        proxy_pass http://backend:8080/;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
      }
    }
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  namespace: cloudmart
  labels:
    app: frontend
    tier: web
spec:
  selector:
    app: frontend
    tier: web
  ports:
  - port: 80
    targetPort: 80
    name: http
  type: ClusterIP
EOF

kubectl wait --for=condition=ready pod -l app=frontend -n cloudmart --timeout=300s
```

### Phase 5: Network Policies (30 minutes)

#### Step 6: Implement Zero-Trust Network Policies

```bash
cat <<EOF | kubectl apply -f -
# Default deny all ingress
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: cloudmart
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
# Allow ingress from NGINX Ingress Controller to frontend
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-ingress-to-frontend
  namespace: cloudmart
spec:
  podSelector:
    matchLabels:
      app: frontend
      tier: web
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
    ports:
    - protocol: TCP
      port: 80
---
# Allow frontend to backend
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-frontend-to-backend
  namespace: cloudmart
spec:
  podSelector:
    matchLabels:
      app: backend
      tier: api
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: frontend
          tier: web
    ports:
    - protocol: TCP
      port: 8080
---
# Allow backend to database
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-backend-to-database
  namespace: cloudmart
spec:
  podSelector:
    matchLabels:
      app: postgres
      tier: database
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: backend
          tier: api
    ports:
    - protocol: TCP
      port: 5432
---
# Allow DNS queries
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns-egress
  namespace: cloudmart
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          name: kube-system
    ports:
    - protocol: UDP
      port: 53
EOF
```

### Phase 6: Ingress Configuration (30 minutes)

#### Step 7: Create Ingress Resources with MetalLB

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: cloudmart-ingress
  namespace: cloudmart
  annotations:
    external-dns.alpha.kubernetes.io/hostname: cloudmart.example.com
    metallb.universe.tf/address-pool: default
spec:
  type: LoadBalancer
  loadBalancerIP: 172.18.255.200
  selector:
    app.kubernetes.io/name: ingress-nginx
  ports:
  - name: http
    port: 80
    targetPort: 80
  - name: https
    port: 443
    targetPort: 443
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: cloudmart-ingress
  namespace: cloudmart
  annotations:
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
    nginx.ingress.kubernetes.io/force-ssl-redirect: "true"
    nginx.ingress.kubernetes.io/rate-limit: "100"
    nginx.ingress.kubernetes.io/limit-rps: "10"
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - cloudmart.example.com
    secretName: cloudmart-tls-secret
  rules:
  - host: cloudmart.example.com
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: backend
            port:
              number: 8080
      - path: /
        pathType: Prefix
        backend:
          service:
            name: frontend
            port:
              number: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: admin-ingress
  namespace: cloudmart
  annotations:
    nginx.ingress.kubernetes.io/auth-type: basic
    nginx.ingress.kubernetes.io/auth-secret: admin-auth
    nginx.ingress.kubernetes.io/auth-realm: 'Authentication Required - Admin Access'
    nginx.ingress.kubernetes.io/whitelist-source-range: "10.0.0.0/8,172.16.0.0/12"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - admin.cloudmart.example.com
    secretName: admin-tls-secret
  rules:
  - host: admin.cloudmart.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: backend
            port:
              number: 8080
EOF
```

### Phase 7: Testing and Validation (45 minutes)

#### Step 8: Test Network Connectivity

```bash
# Test frontend → backend connectivity (should succeed)
FRONTEND_POD=$(kubectl get pod -n cloudmart -l app=frontend -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n cloudmart $FRONTEND_POD -- wget -qO- http://backend:8080/health

# Test frontend → database connectivity (should FAIL - blocked by policy)
kubectl exec -n cloudmart $FRONTEND_POD -- nc -zv postgres 5432 || echo "Blocked as expected ✓"

# Test backend → database connectivity (should succeed)
BACKEND_POD=$(kubectl get pod -n cloudmart -l app=backend -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n cloudmart $BACKEND_POD -- nc -zv postgres 5432
```

#### Step 9: Test Ingress Access

```bash
# Get LoadBalancer IP
LB_IP=$(kubectl get svc -n cloudmart cloudmart-ingress -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Add to /etc/hosts for testing
echo "$LB_IP cloudmart.example.com admin.cloudmart.example.com" | sudo tee -a /etc/hosts

# Test HTTPS access
curl -k https://cloudmart.example.com

# Test API endpoint
curl -k https://cloudmart.example.com/api/health

# Test admin with basic auth
curl -k -u admin:password https://admin.cloudmart.example.com
```

#### Step 10: Validate External DNS (if configured)

```bash
# Check External DNS created records
kubectl logs -n kube-system -l app.kubernetes.io/name=external-dns

# Verify DNS resolution
dig cloudmart.example.com
dig admin.cloudmart.example.com
```

## Project Deliverables

### Required Documentation

1. **Architecture Diagram** - Visual representation of complete system
2. **Network Policy Documentation** - Explanation of all traffic flows
3. **Deployment Guide** - Step-by-step deployment instructions
4. **Testing Results** - Evidence of successful deployment and testing
5. **Troubleshooting Guide** - Common issues and solutions

### Code Deliverables

1. All YAML manifests organized by component
2. Deployment scripts (bash/make)
3. Cleanup scripts
4. Test scripts

### Validation Criteria

- [ ] All pods running (frontend: 3, backend: 3, database: 1)
- [ ] Application accessible via HTTPS
- [ ] Network policies enforcing zero-trust
- [ ] LoadBalancer has external IP
- [ ] DNS records created (if External DNS configured)
- [ ] TLS certificates valid
- [ ] Rate limiting working on Ingress
- [ ] Admin interface requires authentication
- [ ] Database only accessible from backend
- [ ] Metrics endpoints accessible

## Advanced Challenges

### Challenge 1: Add Caching Layer

Deploy Redis between frontend and backend:
- Update network policies
- Configure backend to use Redis
- Monitor cache hit rates

### Challenge 2: Implement Blue-Green Deployment

- Deploy v2 of backend alongside v1
- Split traffic 90/10 using Ingress weights
- Monitor error rates
- Complete cutover to v2

### Challenge 3: Multi-Region Setup

- Deploy identical stack in second cluster
- Configure K8GB for geographic load balancing
- Test failover between regions

### Challenge 4: Add Web Application Firewall

- Deploy ModSecurity with NGINX Ingress
- Configure OWASP Core Rule Set
- Test SQL injection protection

## Troubleshooting Guide

### Issue: Pods not communicating

**Symptoms**: Connection timeouts between services

**Diagnosis**:
```bash
# Check network policies
kubectl get networkpolicies -n cloudmart

# Test connectivity from pod
kubectl exec -n cloudmart <pod> -- nc -zv <service> <port>

# Check Calico policies
calicoctl get networkpolicy -n cloudmart -o wide
```

**Solution**: Verify network policy allows traffic, check pod labels match policy selectors

### Issue: Ingress not working

**Symptoms**: 404 or connection refused

**Diagnosis**:
```bash
# Check ingress configuration
kubectl describe ingress -n cloudmart

# View NGINX Ingress controller logs
kubectl logs -n ingress-nginx -l app.kubernetes.io/name=ingress-nginx

# Test backend directly
kubectl port-forward -n cloudmart svc/frontend 8080:80
```

**Solution**: Verify host matches, check TLS secret exists, ensure backend service is ready

### Issue: LoadBalancer stuck in Pending

**Symptoms**: External IP shows `<pending>`

**Diagnosis**:
```bash
# Check MetalLB
kubectl get pods -n metallb-system
kubectl logs -n metallb-system -l app=metallb

# Check IP pool
kubectl get ipaddresspool -n metallb-system
```

**Solution**: Verify MetalLB installed, check IP pool configuration, ensure IPs available

## Cleanup

```bash
# Delete all resources
kubectl delete namespace cloudmart

# Remove DNS entries from /etc/hosts
sudo sed -i.bak '/cloudmart.example.com/d' /etc/hosts

# Clean up certificates
rm -f cloudmart-tls.* admin-tls.* auth
```

## Key Learnings

1. **Layered Security**: Network policies provide defense-in-depth
2. **Service Mesh vs Ingress**: Understanding when to use each
3. **High Availability**: Multiple replicas and health checks critical
4. **Infrastructure as Code**: All configuration in version control
5. **Testing**: Automated testing validates network policies
6. **DNS Automation**: External DNS reduces manual overhead
7. **Load Balancing**: MetalLB enables cloud-like behavior on-prem
8. **TLS Management**: Proper certificate handling essential

## Next Steps

- Integrate with Module 03 (Security): Add OPA policies, Vault for secrets
- Add Module 04 (Observability): Prometheus metrics, distributed tracing
- Implement CI/CD pipeline for automated deployments
- Add disaster recovery procedures

## References

- [Module 02 Labs](../../labs/02-networking/)
- [Calico Network Policy Guide](https://docs.projectcalico.org/security/kubernetes-network-policy)
- [NGINX Ingress Annotations](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/)
- [MetalLB Configuration](https://metallb.universe.tf/configuration/)
