# Project 03: Zero-Trust Network Architecture with Defense-in-Depth

## Project Overview

Implement a comprehensive zero-trust security model for a multi-tenant SaaS platform using Calico network policies, NGINX Ingress security features, and layered defense strategies.

## Scenario

You're building "TenantCloud", a multi-tenant SaaS platform that hosts isolated applications for different customers. Security requirements:

- **Complete tenant isolation**: No cross-tenant communication
- **Microsegmentation**: Granular control within each tenant
- **Defense-in-depth**: Multiple security layers (network, application, data)
- **Compliance**: Meet SOC 2, HIPAA, PCI-DSS requirements
- **Least privilege**: Services only access what they need
- **Audit logging**: Full visibility into all network flows
- **DDoS protection**: Rate limiting and connection controls
- **WAF capabilities**: Protection against common attacks

## Duration

4-5 hours

## Prerequisites

- Completed Module 02: Networking labs
- Understanding of network policy, firewall rules, zero-trust principles
- Knowledge of OWASP Top 10 vulnerabilities
- Calico CNI installed

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                     External Threats                            │
│         DDoS, SQL Injection, XSS, etc.                         │
└───────────────────────────┬────────────────────────────────────┘
                            │
                  Defense Layer 1: Edge Protection
                            │
┌───────────────────────────▼────────────────────────────────────┐
│                   NGINX Ingress + ModSecurity WAF               │
│  - Rate limiting (100 req/min per IP)                          │
│  - Geo-blocking (block certain countries)                      │
│  - Request size limits                                          │
│  - OWASP Core Rule Set                                          │
│  - mTLS client certificates                                     │
└───────────────────────────┬────────────────────────────────────┘
                            │
                  Defense Layer 2: Network Segmentation
                            │
┌───────────────────────────▼────────────────────────────────────┐
│              Calico Global Network Policies                     │
│  - Default deny all                                             │
│  - Namespace isolation (tenant boundaries)                      │
│  - Egress controls (no internet by default)                     │
└───────────────────────────┬────────────────────────────────────┘
                            │
        ┌───────────────────┼────────────────┐
        │                   │                │
        ▼                   ▼                ▼
  ┌──────────┐        ┌──────────┐    ┌──────────┐
  │ Tenant A │        │ Tenant B │    │ Tenant C │
  │Namespace │        │Namespace │    │Namespace │
  └─────┬────┘        └─────┬────┘    └─────┬────┘
        │                   │                │
        │     Defense Layer 3: Microsegmentation
        │                   │                │
  ┌─────▼──────────────────────────────────────────┐
  │     Calico Namespace Network Policies          │
  │  - Frontend → Backend (port 8080)              │
  │  - Backend → Database (port 5432)              │
  │  - Block lateral movement                      │
  └───────────────────────────────────────────────┘
        │                  │                 │
     ┌──▼──┐           ┌──▼──┐          ┌──▼──┐
     │ Web │           │ API │          │  DB │
     │ Tier│───────────► Tier│──────────► Tier│
     └─────┘           └─────┘          └─────┘
                       
                  Defense Layer 4: Application Security
     
  ┌─────────────────────────────────────────────────┐
  │  - Container security contexts                  │
  │  - Read-only root filesystems                   │
  │  - No privilege escalation                      │
  │  - AppArmor/Seccomp profiles                    │
  └─────────────────────────────────────────────────┘
```

## Project Requirements

### Security Requirements

1. **Tenant Isolation**
   - Strict namespace boundaries
   - No cross-namespace communication
   - Separate ingress per tenant
   - Isolated network ranges

2. **Microsegmentation**
   - Service-to-service policies
   - Port-level restrictions
   - Protocol enforcement

3. **Egress Controls**
   - Block internet access by default
   - Whitelist approved external services
   - DNS query restrictions

4. **Edge Protection**
   - WAF rules for OWASP Top 10
   - Rate limiting per client IP
   - Geo-blocking
   - Client certificate authentication

5. **Observability**
   - Flow logs for all denied connections
   - Audit logs for policy changes
   - Real-time traffic visualization

## Implementation Steps

### Phase 1: Foundation Setup (45 minutes)

#### Step 1: Install Calico with eBPF and Flow Logs

```bash
# If Calico not installed, install with eBPF dataplane
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.26.4/manifests/calico.yaml

# Enable flow logs
kubectl patch felixconfiguration default --type='merge' -p '{"spec":{"flowLogsEnableHostEndpoint":true,"flowLogsEnableNetworkPolicy":true}}'

# Verify Calico
kubectl get pods -n calico-system
calicoctl get nodes
```

#### Step 2: Create Global Default-Deny Policy

```bash
cat <<EOF | calicoctl apply -f -
apiVersion: projectcalico.org/v3
kind: GlobalNetworkPolicy
metadata:
  name: global-default-deny
spec:
  order: 1000
  selector: all()
  types:
  - Ingress
  - Egress
  # Deny all traffic by default
---
apiVersion: projectcalico.org/v3
kind: GlobalNetworkPolicy
metadata:
  name: allow-dns
spec:
  order: 100
  selector: all()
  types:
  - Egress
  egress:
  # Allow DNS queries to kube-dns
  - action: Allow
    protocol: UDP
    destination:
      selector: k8s-app == "kube-dns"
      ports:
      - 53
---
apiVersion: projectcalico.org/v3
kind: GlobalNetworkPolicy
metadata:
  name: allow-kubelet-health-checks
spec:
  order: 50
  selector: all()
  types:
  - Ingress
  ingress:
  # Allow kubelet probes
  - action: Allow
    protocol: TCP
    source:
      nets:
      - 0.0.0.0/0  # Kubelet uses node IP
    destination:
      ports:
      - 10250-10260  # Kubelet ports
EOF
```

### Phase 2: Multi-Tenant Infrastructure (60 minutes)

#### Step 3: Deploy Three Isolated Tenants

```bash
# Function to create tenant namespace with labels
create_tenant() {
  TENANT=$1
  
  cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: tenant-$TENANT
  labels:
    tenant: $TENANT
    network-policy: enforced
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: tenant-quota
  namespace: tenant-$TENANT
spec:
  hard:
    pods: "50"
    requests.cpu: "10"
    requests.memory: "20Gi"
    persistentvolumeclaims: "10"
EOF
}

# Create tenants
create_tenant acme
create_tenant globex
create_tenant initech
```

#### Step 4: Implement Namespace Isolation

```bash
cat <<EOF | calicoctl apply -f -
apiVersion: projectcalico.org/v3
kind: GlobalNetworkPolicy
metadata:
  name: tenant-isolation
spec:
  order: 200
  selector: has(tenant)
  types:
  - Ingress
  - Egress
  ingress:
  # Only allow traffic from same tenant
  - action: Allow
    source:
      selector: tenant == global.tenant
  egress:
  # Only allow traffic to same tenant
  - action: Allow
    destination:
      selector: tenant == global.tenant
  # Allow egress to kube-system for DNS
  - action: Allow
    destination:
      namespaceSelector: kubernetes.io/metadata.name == "kube-system"
EOF
```

### Phase 3: Deploy Three-Tier Application per Tenant (60 minutes)

#### Step 5: Deploy Complete Stack for Tenant ACME

```bash
cat <<EOF | kubectl apply -f -
# Database (Tier 3)
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: database
  namespace: tenant-acme
  labels:
    tenant: acme
    tier: database
    app: postgres
spec:
  serviceName: database
  replicas: 1
  selector:
    matchLabels:
      tenant: acme
      tier: database
      app: postgres
  template:
    metadata:
      labels:
        tenant: acme
        tier: database
        app: postgres
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 999
        fsGroup: 999
      containers:
      - name: postgres
        image: postgres:14-alpine
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop: ["ALL"]
        env:
        - name: POSTGRES_DB
          value: acmedb
        - name: POSTGRES_PASSWORD
          value: securepassword
        - name: PGDATA
          value: /var/lib/postgresql/data/pgdata
        ports:
        - containerPort: 5432
          name: postgres
        volumeMounts:
        - name: data
          mountPath: /var/lib/postgresql/data
        - name: tmp
          mountPath: /tmp
        - name: run
          mountPath: /var/run/postgresql
        resources:
          requests:
            cpu: 250m
            memory: 512Mi
          limits:
            cpu: 500m
            memory: 1Gi
      volumes:
      - name: tmp
        emptyDir: {}
      - name: run
        emptyDir: {}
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
  name: database
  namespace: tenant-acme
  labels:
    tenant: acme
    tier: database
spec:
  clusterIP: None
  selector:
    tenant: acme
    tier: database
  ports:
  - port: 5432
    targetPort: 5432
---
# Backend API (Tier 2)
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: tenant-acme
  labels:
    tenant: acme
    tier: backend
spec:
  replicas: 3
  selector:
    matchLabels:
      tenant: acme
      tier: backend
  template:
    metadata:
      labels:
        tenant: acme
        tier: backend
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 1000
        fsGroup: 1000
      containers:
      - name: api
        image: kennethreitz/httpbin
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop: ["ALL"]
        ports:
        - containerPort: 8080
          name: http
        volumeMounts:
        - name: tmp
          mountPath: /tmp
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 200m
            memory: 256Mi
      volumes:
      - name: tmp
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: backend
  namespace: tenant-acme
  labels:
    tenant: acme
    tier: backend
spec:
  selector:
    tenant: acme
    tier: backend
  ports:
  - port: 8080
    targetPort: 8080
---
# Frontend (Tier 1)
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: tenant-acme
  labels:
    tenant: acme
    tier: frontend
spec:
  replicas: 3
  selector:
    matchLabels:
      tenant: acme
      tier: frontend
  template:
    metadata:
      labels:
        tenant: acme
        tier: frontend
    spec:
      securityContext:
        runAsNonRoot: true
        runAsUser: 101
        fsGroup: 101
      containers:
      - name: nginx
        image: nginx:alpine
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop: ["ALL"]
            add: ["NET_BIND_SERVICE"]
        ports:
        - containerPort: 8080
          name: http
        volumeMounts:
        - name: nginx-cache
          mountPath: /var/cache/nginx
        - name: nginx-run
          mountPath: /var/run
        - name: tmp
          mountPath: /tmp
        resources:
          requests:
            cpu: 50m
            memory: 64Mi
          limits:
            cpu: 100m
            memory: 128Mi
      volumes:
      - name: nginx-cache
        emptyDir: {}
      - name: nginx-run
        emptyDir: {}
      - name: tmp
        emptyDir: {}
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  namespace: tenant-acme
  labels:
    tenant: acme
    tier: frontend
spec:
  selector:
    tenant: acme
    tier: frontend
  ports:
  - port: 8080
    targetPort: 8080
EOF

# Wait for deployment
kubectl wait --for=condition=ready pod -l tenant=acme -n tenant-acme --timeout=300s
```

### Phase 4: Microsegmentation Policies (45 minutes)

#### Step 6: Create Tier-Specific Network Policies

```bash
cat <<EOF | kubectl apply -f -
# Frontend can only talk to backend
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: frontend-policy
  namespace: tenant-acme
spec:
  podSelector:
    matchLabels:
      tier: frontend
  policyTypes:
  - Ingress
  - Egress
  ingress:
  # Allow from ingress controller
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
    ports:
    - protocol: TCP
      port: 8080
  egress:
  # Allow to backend only
  - to:
    - podSelector:
        matchLabels:
          tier: backend
    ports:
    - protocol: TCP
      port: 8080
  # Allow DNS
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
---
# Backend can only talk to database
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: backend-policy
  namespace: tenant-acme
spec:
  podSelector:
    matchLabels:
      tier: backend
  policyTypes:
  - Ingress
  - Egress
  ingress:
  # Allow from frontend only
  - from:
    - podSelector:
        matchLabels:
          tier: frontend
    ports:
    - protocol: TCP
      port: 8080
  egress:
  # Allow to database only
  - to:
    - podSelector:
        matchLabels:
          tier: database
    ports:
    - protocol: TCP
      port: 5432
  # Allow DNS
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
---
# Database allows backend only
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: database-policy
  namespace: tenant-acme
spec:
  podSelector:
    matchLabels:
      tier: database
  policyTypes:
  - Ingress
  - Egress
  ingress:
  # Allow from backend only
  - from:
    - podSelector:
        matchLabels:
          tier: backend
    ports:
    - protocol: TCP
      port: 5432
  egress:
  # Allow DNS only
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
EOF
```

### Phase 5: Egress Controls (30 minutes)

#### Step 7: Whitelist External Services

```bash
cat <<EOF | calicoctl apply -f -
# Only allow egress to approved external services
apiVersion: projectcalico.org/v3
kind: NetworkPolicy
metadata:
  name: allow-approved-external
  namespace: tenant-acme
spec:
  order: 500
  selector: tier == "backend"
  types:
  - Egress
  egress:
  # Allow to specific external IPs (e.g., payment processor)
  - action: Allow
    protocol: TCP
    destination:
      nets:
      - 203.0.113.0/24  # Example: Payment gateway
      ports:
      - 443
  # Allow to specific domains via DNS
  - action: Allow
    protocol: TCP
    destination:
      domains:
      - "*.stripe.com"
      - "*.paypal.com"
      ports:
      - 443
---
# Block all other egress
apiVersion: projectcalico.org/v3
kind: NetworkPolicy
metadata:
  name: deny-other-egress
  namespace: tenant-acme
spec:
  order: 1000
  selector: all()
  types:
  - Egress
  egress:
  # Explicit deny (logged)
  - action: Deny
    destination:
      nets:
      - 0.0.0.0/0
EOF
```

### Phase 6: WAF and Edge Security (60 minutes)

#### Step 8: Deploy NGINX Ingress with ModSecurity

```bash
# Enable ModSecurity in NGINX Ingress ConfigMap
kubectl patch configmap ingress-nginx-controller \
  -n ingress-nginx \
  --type merge \
  -p '{"data":{"enable-modsecurity":"true","enable-owasp-modsecurity-crs":"true"}}'

# Restart ingress controller
kubectl rollout restart deployment ingress-nginx-controller -n ingress-nginx
```

#### Step 9: Create Secure Ingress with Multiple Protections

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: secure-ingress
  namespace: tenant-acme
  annotations:
    # Rate limiting
    nginx.ingress.kubernetes.io/limit-rps: "10"
    nginx.ingress.kubernetes.io/limit-connections: "20"
    nginx.ingress.kubernetes.io/limit-rpm: "100"
    
    # Request size limits
    nginx.ingress.kubernetes.io/proxy-body-size: "1m"
    
    # Security headers
    nginx.ingress.kubernetes.io/configuration-snippet: |
      more_set_headers "X-Frame-Options: DENY";
      more_set_headers "X-Content-Type-Options: nosniff";
      more_set_headers "X-XSS-Protection: 1; mode=block";
      more_set_headers "Referrer-Policy: strict-origin-when-cross-origin";
      more_set_headers "Content-Security-Policy: default-src 'self'";
    
    # ModSecurity WAF
    nginx.ingress.kubernetes.io/enable-modsecurity: "true"
    nginx.ingress.kubernetes.io/enable-owasp-core-rules: "true"
    nginx.ingress.kubernetes.io/modsecurity-snippet: |
      SecRuleEngine On
      SecRequestBodyLimit 1048576
      SecRule REQUEST_HEADERS:User-Agent "@contains bot" "id:1,phase:1,deny,status:403"
    
    # Geo-blocking (block specific countries)
    nginx.ingress.kubernetes.io/server-snippet: |
      if ($geoip_country_code ~ (CN|RU|KP)) {
        return 403;
      }
    
    # Client certificate authentication
    nginx.ingress.kubernetes.io/auth-tls-secret: "tenant-acme/client-ca"
    nginx.ingress.kubernetes.io/auth-tls-verify-client: "optional"
    nginx.ingress.kubernetes.io/auth-tls-verify-depth: "1"
    
    # Whitelist IPs
    nginx.ingress.kubernetes.io/whitelist-source-range: "10.0.0.0/8,172.16.0.0/12,192.168.0.0/16"
    
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - acme.tenantcloud.com
    secretName: acme-tls
  rules:
  - host: acme.tenantcloud.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: frontend
            port:
              number: 8080
EOF
```

### Phase 7: Monitoring and Visibility (45 minutes)

#### Step 10: Enable Calico Flow Logs

```bash
# Create flow log aggregator
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: flow-log-collector
  namespace: calico-system
spec:
  selector:
    matchLabels:
      app: flow-logs
  template:
    metadata:
      labels:
        app: flow-logs
    spec:
      containers:
      - name: collector
        image: busybox
        command: ["/bin/sh"]
        args:
        - -c
        - |
          tail -f /var/log/calico/flowlogs/* | while read line; do
            echo "\$(date) \$line"
          done
        volumeMounts:
        - name: flowlogs
          mountPath: /var/log/calico/flowlogs
      volumes:
      - name: flowlogs
        hostPath:
          path: /var/log/calico/flowlogs
EOF
```

#### Step 11: View Denied Connections

```bash
# View flow logs for denied connections
kubectl logs -n calico-system -l app=flow-logs -f | grep DENY

# Use calicoctl to view policy effects
calicoctl get networkPolicy --namespace=tenant-acme -o yaml

# Check policy hit counts
calicoctl get policy --namespace=tenant-acme -o wide
```

### Phase 8: Testing and Validation (60 minutes)

#### Step 12: Test Tenant Isolation

```bash
# Try to access another tenant's service (should FAIL)
ACME_POD=$(kubectl get pod -n tenant-acme -l tier=frontend -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n tenant-acme $ACME_POD -- wget -T 5 -qO- http://frontend.tenant-globex:8080 || echo "Blocked ✓"

# Test within same tenant (should SUCCEED)
kubectl exec -n tenant-acme $ACME_POD -- wget -T 5 -qO- http://backend:8080 && echo "Allowed ✓"
```

#### Step 13: Test Microsegmentation

```bash
# Frontend → Backend (should SUCCEED)
kubectl exec -n tenant-acme $ACME_POD -- nc -zv backend 8080

# Frontend → Database (should FAIL)
kubectl exec -n tenant-acme $ACME_POD -- nc -zv database 5432 || echo "Blocked ✓"

# Backend → Database (should SUCCEED)
BACKEND_POD=$(kubectl get pod -n tenant-acme -l tier=backend -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n tenant-acme $BACKEND_POD -- nc -zv database 5432
```

#### Step 14: Test WAF Protection

```bash
# Get Ingress IP
INGRESS_IP=$(kubectl get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Test SQL injection (should be BLOCKED by ModSecurity)
curl -H "Host: acme.tenantcloud.com" \
  "http://$INGRESS_IP/?id=1' OR '1'='1"

# Test XSS (should be BLOCKED)
curl -H "Host: acme.tenantcloud.com" \
  "http://$INGRESS_IP/?q=<script>alert('xss')</script>"

# Test rate limiting
for i in {1..20}; do
  curl -H "Host: acme.tenantcloud.com" http://$INGRESS_IP/
done
# Should see 429 Too Many Requests after limit
```

#### Step 15: Test Egress Controls

```bash
# Try to access unapproved external site (should FAIL)
kubectl exec -n tenant-acme $BACKEND_POD -- wget -T 5 -qO- https://www.google.com || echo "Blocked ✓"

# Access approved external service (should SUCCEED if configured)
kubectl exec -n tenant-acme $BACKEND_POD -- wget -T 5 -qO- https://api.stripe.com || echo "Check approved list"
```

## Project Deliverables

### Required Documentation

1. **Zero-Trust Architecture Diagram**
2. **Network Policy Reference Guide**
3. **Threat Model Document**
4. **Security Test Results**
5. **Compliance Mapping** (SOC 2, HIPAA controls)
6. **Incident Response Playbook**

### Code Deliverables

1. Global network policies (Calico)
2. Namespace network policies  
3. Ingress configurations with security annotations
4. Monitoring and alerting rules
5. Deployment automation scripts

### Validation Criteria

- [ ] Global default-deny policy active
- [ ] Tenant isolation verified (no cross-namespace traffic)
- [ ] Microsegmentation working (tier-to-tier controls)
- [ ] Egress controls blocking unauthorized traffic
- [ ] WAF blocking common attack patterns
- [ ] Rate limiting enforced
- [ ] Flow logs capturing denied connections
- [ ] Security headers present in responses
- [ ] Client certificate validation working
- [ ] All containers non-root with read-only filesystem

## Advanced Challenges

### Challenge 1: Implement Service Mesh Security

- Deploy Istio or Linkerd
- Enable mTLS between all services
- Compare with network policy approach

### Challenge 2: Add Runtime Threat Detection

- Integrate Falco for runtime security
- Detect suspicious behavior (crypto mining, reverse shells)
- Automate response (kill pod, block IP)

### Challenge 3: Build Compliance Dashboard

- Extract all security controls
- Map to compliance frameworks
- Generate audit reports

### Challenge 4: Implement Encryption in Transit

- Deploy cert-manager
- Auto-rotate certificates
- Enforce TLS 1.3 everywhere

## Troubleshooting Guide

### Issue: Legitimate traffic blocked

**Diagnosis**:
```bash
# Check flow logs
kubectl logs -n calico-system -l app=flow-logs --tail=100 | grep DENY

# View policy evaluation order
calicoctl get policy -o yaml | grep order
```

**Solution**: Policies evaluated by order. Lower order = higher priority. Ensure allow rules have lower order than deny rules.

### Issue: WAF false positives

**Diagnosis**:
```bash
# Check ModSecurity logs
kubectl logs -n ingress-nginx -l app.kubernetes.io/name=ingress-nginx | grep ModSecurity

# View blocked requests
kubectl logs -n ingress-nginx -l app.kubernetes.io/name=ingress-nginx | grep "denied"
```

**Solution**: Tune ModSecurity rules, add exceptions for known good patterns

### Issue: Performance degradation

**Diagnosis**:
```bash
# Check network policy overhead
calicoctl get felixconfiguration default -o yaml | grep -A5 iptables
```

**Solution**: Use eBPF dataplane for better performance, reduce policy complexity

## Cleanup

```bash
# Delete tenants
kubectl delete namespace tenant-acme tenant-globex tenant-initech

# Remove global policies
calicoctl delete globalnetworkpolicy global-default-deny
calicoctl delete globalnetworkpolicy tenant-isolation

# Reset Ingress config
kubectl delete configmap ingress-nginx-controller -n ingress-nginx
```

## Key Learnings

1. **Defense-in-depth**: Multiple security layers essential
2. **Zero-trust**: Never trust, always verify
3. **Least privilege**: Minimal access reduces blast radius
4. **Policy order matters**: Understand evaluation logic
5. **Testing critical**: Validate policies don't** break legitimate traffic
6. **Observability**: Must see what's blocked and why
7. **Balance**: Security vs usability tradeoff

## Next Steps

- Integrate with Module 03 (Security): Add OPA for admission control
- Add Module 04 (Observability): Security-focused dashboards
- Implement automated policy generation from traffic analysis
- Deploy service mesh for application-layer security

## References

- [Calico Network Policy Guide](https://docs.tigera.io/calico/latest/network-policy/)
- [NGINX Ingress Security](https://kubernetes.github.io/ingress-nginx/user-guide/tls/)
- [ModSecurity Core Rule Set](https://owasp.org/www-project-modsecurity-core-rule-set/)
- [Zero Trust Architecture (NIST)](https://www.nist.gov/publications/zero-trust-architecture)
