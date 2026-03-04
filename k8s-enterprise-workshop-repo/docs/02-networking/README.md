# Module 02: Kubernetes Networking

## Overview

This module covers Kubernetes networking fundamentals and advanced concepts essential for enterprise deployments. You'll learn how to expose applications, implement network segmentation, configure ingress controllers, and manage TLS certificates.

## Learning Objectives

By the end of this module, you will be able to:

- Understand Kubernetes networking model and CNI plugins
- Configure Services for different use cases
- Implement Ingress controllers with TLS termination
- Create Network Policies for micro-segmentation
- Use cert-manager for automated certificate management
- Implement advanced traffic routing patterns
- Troubleshoot networking issues

## Prerequisites

- Completed Module 01 (Foundation)
- Understanding of TCP/IP and HTTP
- Familiarity with DNS concepts
- Knowledge of TLS/SSL certificates

## Module Content

### 1. Kubernetes Networking Model

**Core Principles:**
1. Every pod gets its own IP address
2. Pods can communicate without NAT
3. Nodes can communicate with pods without NAT
4. Container sees same IP as others see it

**Network Components:**
- **CNI (Container Network Interface)**: Plugin-based networking
- **kube-proxy**: Implements Service abstraction
- **CoreDNS**: Cluster DNS service
- **Network Policies**: Pod-level firewall rules

### 2. Container Network Interface (CNI)

CNI plugins provide networking capabilities to pods.

**Popular CNI Plugins:**

| Plugin | Features | Use Case |
|--------|----------|----------|
| Calico | Network policies, BGP routing | Enterprise, hybrid cloud |
| Cilium | eBPF-based, service mesh | High performance, observability |
| Weave Net | Simple setup, encryption | Development, small clusters |
| Flannel | Lightweight, overlay network | Simple deployments |
| Canal | Calico + Flannel | Flexibility |

#### Installing Calico

```bash
# Install Calico operator
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/tigera-operator.yaml

# Install Calico custom resources
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/custom-resources.yaml

# Verify installation
kubectl get pods -n calico-system
```

**Calico Features:**
- Network Policy enforcement
- IP-in-IP or VXLAN encapsulation
- BGP routing
- Built-in monitoring

### 3. Services

Services provide stable endpoints for pod access.

#### ClusterIP (Default)
Internal access only.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: backend-service
spec:
  type: ClusterIP
  selector:
    app: backend
  ports:
  - protocol: TCP
    port: 80        # Service port
    targetPort: 8080  # Container port
```

**Use Cases:**
- Internal microservice communication
- Default service type
- No external exposure needed

#### NodePort
Exposes service on each node's static port.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: frontend-nodeport
spec:
  type: NodePort
  selector:
    app: frontend
  ports:
  - protocol: TCP
    port: 80
    targetPort: 8080
    nodePort: 30080  # 30000-32767 range
```

**Use Cases:**
- Development/testing
- Direct node access required
- No load balancer available

#### LoadBalancer
Provisions external load balancer (cloud providers).

```yaml
apiVersion: v1
kind: Service
metadata:
  name: web-loadbalancer
  annotations:
    service.beta.kubernetes.io/aws-load-balancer-type: "nlb"
spec:
  type: LoadBalancer
  selector:
    app: web
  ports:
  - protocol: TCP
    port: 80
    targetPort: 8080
```

**Use Cases:**
- Production applications
- Cloud environments
- External traffic

#### Headless Service
For direct pod access (StatefulSets).

```yaml
apiVersion: v1
kind: Service
metadata:
  name: database-headless
spec:
  clusterIP: None  # Headless
  selector:
    app: database
  ports:
  - protocol: TCP
    port: 5432
```

**Use Cases:**
- StatefulSets
- Database clusters
- Service discovery

#### ExternalName
Maps service to external DNS name.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: external-api
spec:
  type: ExternalName
  externalName: api.external-service.com
```

**Use Cases:**
- External service integration
- Migration scenarios
- Service abstraction

### 4. Ingress

Ingress manages external HTTP(S) access to services.

#### Ingress Controller Options

| Controller | Features | Best For |
|------------|----------|----------|
| NGINX | Highly configurable, mature | General purpose |
| Traefik | Auto-discovery, modern | Cloud-native apps |
| HAProxy | High performance | Heavy traffic |
| Contour | Envoy-based, dynamic | Service mesh integration |
| Kong | API gateway features | API management |

#### Installing NGINX Ingress

```bash
# Using Helm
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

helm install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --set controller.replicaCount=2 \
  --set controller.metrics.enabled=true
```

#### Basic Ingress

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: basic-ingress
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: app.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: frontend-service
            port:
              number: 80
```

#### Ingress with TLS

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: tls-ingress
  annotations:
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - secure.example.com
    secretName: tls-secret
  rules:
  - host: secure.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: secure-service
            port:
              number: 443
```

#### Path-Based Routing

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: path-routing
spec:
  rules:
  - host: example.com
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: api-service
            port:
              number: 8080
      - path: /web
        pathType: Prefix
        backend:
          service:
            name: web-service
            port:
              number: 80
```

#### Canary Deployments with Ingress

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: canary-ingress
  annotations:
    nginx.ingress.kubernetes.io/canary: "true"
    nginx.ingress.kubernetes.io/canary-weight: "20"  # 20% traffic
spec:
  ingressClassName: nginx
  rules:
  - host: app.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: app-v2-service
            port:
              number: 80
```

### 5. cert-manager

Automates TLS certificate management.

#### Installation

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.14.0/cert-manager.yaml

# Verify installation
kubectl get pods -n cert-manager
```

#### ClusterIssuer (Let's Encrypt Staging)

```yaml
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-staging
spec:
  acme:
    server: https://acme-staging-v02.api.letsencrypt.org/directory
    email: admin@example.com
    privateKeySecretRef:
      name: letsencrypt-staging-key
    solvers:
    - http01:
        ingress:
          class: nginx
```

#### ClusterIssuer (Let's Encrypt Production)

```yaml
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: admin@example.com
    privateKeySecretRef:
      name: letsencrypt-prod-key
    solvers:
    - http01:
        ingress:
          class: nginx
```

#### Certificate Resource

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: example-com-cert
  namespace: default
spec:
  secretName: example-com-tls
  issuerRef:
    name: letsencrypt-prod
    kind: ClusterIssuer
  dnsNames:
  - example.com
  - www.example.com
```

### 6. Network Policies

Network Policies control pod-to-pod traffic.

#### Default Deny All Ingress

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: production
spec:
  podSelector: {}  # Applies to all pods
  policyTypes:
  - Ingress
```

#### Allow from Specific Namespace

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-from-ingress-namespace
  namespace: application
spec:
  podSelector:
    matchLabels:
      app: web
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: ingress-nginx
    ports:
    - protocol: TCP
      port: 8080
```

#### Allow Between Tiers

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: frontend-to-backend
  namespace: application
spec:
  podSelector:
    matchLabels:
      tier: backend
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          tier: frontend
    ports:
    - protocol: TCP
      port: 8080
```

#### Allow DNS (Egress)

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns-egress
  namespace: application
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          name: kube-system
    - podSelector:
        matchLabels:
          k8s-app: kube-dns
    ports:
    - protocol: UDP
      port: 53
```

#### Allow External HTTPS

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-external-https
  namespace: application
spec:
  podSelector:
    matchLabels:
      app: api-client
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector: {}  # Any namespace
    ports:
    - protocol: TCP
      port: 443
  - ports:  # DNS
    - protocol: UDP
      port: 53
```

#### Database Isolation

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: database-isolation
  namespace: database
spec:
  podSelector:
    matchLabels:
      app: postgres
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: application
    - podSelector:
        matchLabels:
          tier: backend
    ports:
    - protocol: TCP
      port: 5432
  egress:  # Allow DNS only
  - to:
    - namespaceSelector:
        matchLabels:
          name: kube-system
    ports:
    - protocol: UDP
      port: 53
```

### 7. Advanced Networking Patterns

#### Rate Limiting

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: rate-limited
  annotations:
    nginx.ingress.kubernetes.io/limit-rps: "10"
    nginx.ingress.kubernetes.io/limit-connections: "20"
spec:
  # ... ingress spec
```

#### Session Affinity

```yaml
apiVersion: v1
kind: Service
metadata:
  name: sticky-service
spec:
  sessionAffinity: ClientIP
  sessionAffinityConfig:
    clientIP:
      timeoutSeconds: 3600
  # ... rest of spec
```

#### Custom Headers

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: custom-headers
  annotations:
    nginx.ingress.kubernetes.io/configuration-snippet: |
      more_set_headers "X-Frame-Options: DENY";
      more_set_headers "X-Content-Type-Options: nosniff";
spec:
  # ... ingress spec
```

### 8. DNS in Kubernetes

**Service DNS Format:**
```
<service-name>.<namespace>.svc.cluster.local
```

**Pod DNS Format:**
```
<pod-ip-with-dashes>.<namespace>.pod.cluster.local
```

**Examples:**
```bash
# From a pod in the same namespace
curl http://backend-service

# From a pod in different namespace
curl http://backend-service.production

# Fully qualified domain name
curl http://backend-service.production.svc.cluster.local
```

### 9. Service Mesh Preview

While service mesh is covered in Module 05, understand its networking role:

- **Advanced traffic management** (canary, mirroring)
- **mTLS** between services
- **Circuit breaking** and retries
- **Observability** (distributed tracing)

## Hands-On Labs

### Lab 1: Services and Networking
See `labs/02-networking/lab1-services.md`

**Objectives:**
- Deploy multi-tier application
- Configure different Service types
- Test internal and external connectivity

### Lab 2: Ingress Configuration
See `labs/02-networking/lab2-ingress.md`

**Objectives:**
- Install NGINX Ingress Controller
- Configure path-based routing
- Implement TLS with cert-manager
- Test canary deployments

### Lab 3: Network Policies
See `labs/02-networking/lab3-network-policies.md`

**Objectives:**
- Deploy application tiers
- Implement default-deny policy
- Allow specific traffic flows
- Test connectivity and isolation

## Quick Reference

### Service Commands

```bash
# List services
kubectl get svc -A

# Describe service
kubectl describe svc <service-name>

# Get service endpoints
kubectl get endpoints <service-name>

# Test service from pod
kubectl run test-pod --image=curlimages/curl -it --rm -- sh
# Inside pod: curl http://service-name
```

### Ingress Commands

```bash
# List ingresses
kubectl get ingress -A

# Describe ingress
kubectl describe ingress <ingress-name>

# Get ingress address
kubectl get ingress <ingress-name> -o jsonpath='{.status.loadBalancer.ingress[0].ip}'

# View ingress controller logs
kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller
```

### Network Policy Commands

```bash
# List network policies
kubectl get networkpolicies -A

# Describe network policy
kubectl describe networkpolicy <policy-name>

# Test connectivity
kubectl run test-pod --image=busybox -it --rm -- wget -O- http://service-name
```

### cert-manager Commands

```bash
# List certificates
kubectl get certificates -A

# Describe certificate
kubectl describe certificate <cert-name>

# Check certificate readiness
kubectl get certificate <cert-name> -o jsonpath='{.status.conditions[0].message}'

# List issuers
kubectl get clusterissuers
kubectl get issuers -A
```

## Best Practices

### Service Best Practices

1. **Use ClusterIP by default** - Expose externally only when needed
2. **Name ports** - Makes service definitions clearer
3. **Use headless services** - For StatefulSets and service discovery
4. **Set session affinity carefully** - Can lead to imbalanced load
5. **Monitor endpoints** - Ensure pods are registered

### Ingress Best Practices

1. **Use TLS everywhere** - Automate with cert-manager
2. **Implement rate limiting** - Protect against abuse
3. **Use separate ingress resources** - One per application
4. **Configure timeouts** - Adjust for your application needs
5. **Enable metrics** - Monitor ingress controller performance
6. **Use canary annotations** - For gradual rollouts

### Network Policy Best Practices

1. **Start with default-deny** - Then explicitly allow required traffic
2. **Use namespace labels** - Simplify policy rules
3. **Test thoroughly** - Policies can break applications
4. **Document policies** - Explain the security rationale
5. **Use tools** - Calico/Cilium provide enhanced policies
6. **Monitor violations** - Log denied connections

### TLS/Certificate Best Practices

1. **Use staging first** - Test with Let's Encrypt staging
2. **Automate renewal** - cert-manager handles this
3. **Use ClusterIssuers** - Available to all namespaces
4. **Set reasonable timeouts** - For ACME challenges
5. **Monitor certificate expiry** - Set up alerts
6. **Use DNS-01 for wildcards** - When needed

## Troubleshooting

### Service Issues

**Problem**: Service not resolving or accessible

```bash
# Check service exists
kubectl get svc <service-name>

# Check endpoints populated
kubectl get endpoints <service-name>

# Verify selector matches pods
kubectl get pods -l <selector>

# Test DNS resolution
kubectl run test --image=busybox -it --rm -- nslookup <service-name>

# Test connectivity
kubectl run test --image=curlimages/curl -it --rm -- curl http://<service-name>
```

### Ingress Issues

**Problem**: Ingress not routing traffic

```bash
# Check ingress resource
kubectl describe ingress <ingress-name>

# View ingress controller logs
kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller

# Verify backend service exists
kubectl get svc <backend-service>

# Check ingress class
kubectl get ingressclass

# Test backend directly
kubectl port-forward svc/<service-name> 8080:80
```

### Network Policy Issues

**Problem**: Pods can't communicate

```bash
# List policies affecting pod
kubectl get networkpolicies -n <namespace>

# Describe policy
kubectl describe networkpolicy <policy-name>

# Check pod labels match policy selectors
kubectl get pods --show-labels

# Temporarily remove policy to test
kubectl delete networkpolicy <policy-name>

# Check CNI supports network policies
kubectl get pods -n kube-system | grep calico
```

### cert-manager Issues

**Problem**: Certificate not issuing

```bash
# Check certificate status
kubectl describe certificate <cert-name>

# Check certificate request
kubectl get certificaterequest

# View cert-manager logs
kubectl logs -n cert-manager -l app=cert-manager

# Check ACME challenge
kubectl get challenges

# Verify DNS/HTTP reachability for ACME
curl http://<domain>/.well-known/acme-challenge/test
```

## Common Networking Scenarios

### Multi-Tier Application

```
[Internet] → [Load Balancer] → [Ingress] → [Frontend Pods]
                                                ↓
                                          [Backend Pods]
                                                ↓
                                          [Database Pods]
```

**Network Policies Needed:**
1. Allow Ingress → Frontend
2. Allow Frontend → Backend
3. Allow Backend → Database
4. Deny all other traffic

### Microservices Architecture

```
[API Gateway] → [Service A] → [Service B]
                     ↓
               [Service C] → [Database]
```

**Considerations:**
- Service discovery via DNS
- Load balancing via Services
- Circuit breaking (service mesh)
- Observability and tracing

## Additional Resources

- [Kubernetes Networking Guide](https://kubernetes.io/docs/concepts/cluster-administration/networking/)
- [NGINX Ingress Controller](https://kubernetes.github.io/ingress-nginx/)
- [cert-manager Documentation](https://cert-manager.io/docs/)
- [Calico Network Policies](https://docs.tigera.io/calico/latest/network-policy/)
- [CNI Plugins](https://www.cni.dev/)

## Next Steps

After completing this module, proceed to:
- **Module 03: Security** - Pod Security, secrets management
- **Module 04: Observability** - Network monitoring and tracing
- **Module 05: Service Mesh** - Advanced traffic management with Istio

## Workshop Resources

- Sample manifests: `resources/02-networking/`
- Automation scripts: `scripts/02-networking/`
- Hands-on labs: `labs/02-networking/`
- Projects: `projects/02-networking/`
