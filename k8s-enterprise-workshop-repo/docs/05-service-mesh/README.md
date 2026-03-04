# Module 05: Service Mesh with Istio

## Overview

This module introduces service mesh concepts and hands-on implementation using Istio. You'll learn about traffic management, security features like mTLS, observability enhancements, and advanced deployment patterns like canary releases and circuit breaking.

## Learning Objectives

By the end of this module, you will be able to:

- Understand service mesh architecture and benefits
- Install and configure Istio
- Implement advanced traffic management patterns
- Enable mutual TLS (mTLS) between services
- Configure auth

orization policies
- Use Istio's observability features (Kiali, Jaeger, Grafana)
- Implement circuit breaking and fault injection
- Deploy canary and blue-green deployments
- Troubleshoot service mesh issues

## Prerequisites

- Completed Module 01 (Foundation) and Module 02 (Networking)
- Understanding of microservices architecture
- Familiarity with Kubernetes Services and Ingress
- Module 04 (Observability) recommended but not required

## Module Content

### 1. Service Mesh Fundamentals

**What is a Service Mesh?**
A dedicated infrastructure layer for handling service-to-service communication, providing:
- **Traffic Management**: Routing, load balancing, retries, timeouts
- **Security**: mTLS, authentication, authorization
- **Observability**: Metrics, logs, traces
- **Resilience**: Circuit breaking, fault injection, retries

**Architecture:**
```
┌─────────────────────────────────────┐
│         Control Plane               │
│  (istiod: discovery, config, certs) │
└───────────────┬─────────────────────┘
                │
        ┌───────┴────────┐
        │                │
┌───────▼──────┐  ┌──────▼───────┐
│   Service A  │  │   Service B  │
│  ┌────────┐  │  │  ┌────────┐  │
│  │  App   │  │  │  │  App   │  │
│  └────────┘  │  │  └────────┘  │
│  ┌────────┐  │  │  ┌────────┐  │
│  │ Envoy  │◄─┼──┼─►│ Envoy  │  │
│  │ Proxy  │  │  │  │ Proxy  │  │
│  └────────┘  │  │  └────────┘  │
└──────────────┘  └──────────────┘
    Data Plane        Data Plane
```

**Components:**
- **Envoy Proxy**: Sidecar handling traffic
- **Istiod**: Control plane managing proxies
- **Ingress Gateway**: Entry point for external traffic
- **Egress Gateway**: Exit point for external traffic (optional)

### 2. Installing Istio

#### Download and Install istioctl

```bash
# Download Istio
curl -L https://istio.io/downloadIstio | ISTIO_VERSION=1.20.2 sh -
cd istio-1.20.2

# Add to PATH
export PATH=$PWD/bin:$PATH

# Verify installation
istioctl version
```

#### Install Istio

**Demo Profile** (for learning):
```bash
# Install demo profile (includes Kiali, Jaeger, Grafana)
istioctl install --set profile=demo -y

# Verify installation
kubectl get pods -n istio-system
```

**Production Profile**:
```bash
# Install production profile
istioctl install --set profile=production -y

# Or customized
istioctl install --set profile=default \
  --set values.gateways.istio-ingressgateway.replicaCount=2 \
  --set values.pilot.autoscaleMin=2 \
  -y
```

#### Enable Sidecar Injection

```bash
# Label namespace for automatic sidecar injection
kubectl label namespace default istio-injection=enabled

# Verify label
kubectl get namespace -L istio-injection

# Restart pods to inject sidecars
kubectl rollout restart deployment -n default
```

### 3. Traffic Management

#### Gateway
Entry point for external traffic.

```yaml
apiVersion: networking.istio.io/v1beta1
kind: Gateway
metadata:
  name: app-gateway
  namespace: default
spec:
  selector:
    istio: ingressgateway
  servers:
  - port:
      number: 80
      name: http
      protocol: HTTP
    hosts:
    - "app.example.com"
  - port:
      number: 443
      name: https
      protocol: HTTPS
    tls:
      mode: SIMPLE
      credentialName: app-tls-secret
    hosts:
    - "app.example.com"
```

#### VirtualService
Routing rules for traffic.

**Basic Routing:**
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: app-route
  namespace: default
spec:
  hosts:
  - "app.example.com"
  gateways:
  - app-gateway
  http:
  - match:
    - uri:
        prefix: "/api"
    route:
    - destination:
        host: api-service
        port:
          number: 8080
  - match:
    - uri:
        prefix: "/"
    route:
    - destination:
        host: web-service
        port:
          number: 80
```

**Canary Deployment** (90% v1, 10% v2):
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews-canary
spec:
  hosts:
  - reviews
  http:
  - match:
    - headers:
        end-user:
          exact: "tester"
    route:
    - destination:
        host: reviews
        subset: v2
  - route:
    - destination:
        host: reviews
        subset: v1
      weight: 90
    - destination:
        host: reviews
        subset: v2
      weight: 10
```

**Traffic Mirroring** (shadow traffic):
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: mirror-traffic
spec:
  hosts:
  - app-service
  http:
  - route:
    - destination:
        host: app-service
        subset: v1
      weight: 100
    mirror:
      host: app-service
      subset: v2
    mirrorPercentage:
      value: 100
```

**Retries and Timeouts:**
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: app-resilience
spec:
  hosts:
  - app-service
  http:
  - route:
    - destination:
        host: app-service
    retries:
      attempts: 3
      perTryTimeout: 2s
      retryOn: "5xx,reset,connect-failure,refused-stream"
    timeout: 10s
```

#### DestinationRule
Traffic policies for service versions.

```yaml
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: reviews-destination
spec:
  host: reviews
  trafficPolicy:
    loadBalancer:
      simple: LEAST_REQUEST  # or ROUND_ROBIN, RANDOM, PASSTHROUGH
    connectionPool:
      tcp:
        maxConnections: 100
      http:
        http1MaxPendingRequests: 50
        http2MaxRequests: 100
        maxRequestsPerConnection: 2
    outlierDetection:
      consecutive5xxErrors: 5
      interval: 30s
      baseEjectionTime: 30s
      maxEjectionPercent: 50
  subsets:
  - name: v1
    labels:
      version: v1
  - name: v2
    labels:
      version: v2
    trafficPolicy:
      connectionPool:
        tcp:
          maxConnections: 50
```

### 4. Security

#### Mutual TLS (mTLS)

**PeerAuthentication** - Enable mTLS:
```yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: istio-system
spec:
  mtls:
    mode: STRICT  # STRICT, PERMISSIVE, or DISABLE
```

**Namespace-specific:**
```yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: namespace-policy
  namespace: production
spec:
  mtls:
    mode: STRICT
  portLevelMtls:
    8080:
      mode: DISABLE  # Legacy service without mTLS
```

#### Authorization Policies

**Default Deny All:**
```yaml
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: deny-all
  namespace: default
spec:
  {}  # Empty spec = deny all
```

**Allow Specific Paths:**
```yaml
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-public-paths
  namespace: default
spec:
  selector:
    matchLabels:
      app: web
  action: ALLOW
  rules:
  - to:
    - operation:
        paths:
        - "/health"
        - "/metrics"
        - "/public/*"
```

**L7 Authorization (HTTP Headers):**
```yaml
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: require-jwt
spec:
  selector:
    matchLabels:
      app: api
  action: ALLOW
  rules:
  - from:
    - source:
        requestPrincipals: ["*"]
    to:
    - operation:
        paths: ["/api/*"]
```

**Namespace-based Access:**
```yaml
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-from-frontend-ns
  namespace: backend
spec:
  action: ALLOW
  rules:
  - from:
    - source:
        namespaces: ["frontend"]
```

#### JWT Authentication

**RequestAuthentication:**
```yaml
apiVersion: security.istio.io/v1beta1
kind: RequestAuthentication
metadata:
  name: jwt-authentication
  namespace: default
spec:
  selector:
    matchLabels:
      app: api
  jwtRules:
  - issuer: "https://auth.example.com"
    jwksUri: "https://auth.example.com/.well-known/jwks.json"
    audiences:
    - "api.example.com"
```

### 5. Observability

#### Kiali Dashboard

**Access Kiali:**
```bash
# Port-forward to Kiali
kubectl port-forward -n istio-system svc/kiali 20001:20001

# Open browser: http://localhost:20001
```

**Kiali Features:**
- Service topology visualization
- Traffic flow analysis
- Configuration validation
- Distributed tracing integration

#### Jaeger Tracing

**Access Jaeger:**
```bash
kubectl port-forward -n istio-system svc/tracing 16686:80
```

#### Prometheus Metrics

Istio exports metrics to Prometheus:
```promql
# Request rate by service
sum(rate(istio_requests_total[5m])) by (destination_service_name)

# Error rate
sum(rate(istio_requests_total{response_code=~"5.."}[5m])) by (destination_service_name)

# Latency P95
histogram_quantile(0.95, sum(rate(istio_request_duration_milliseconds_bucket[5m])) by (le, destination_service_name))
```

#### Grafana Dashboards

**Access Grafana:**
```bash
kubectl port-forward -n istio-system svc/grafana 3000:3000
```

**Pre-built Dashboards:**
- Istio Mesh Dashboard
- Istio Service Dashboard
- Istio Workload Dashboard
- Istio Performance Dashboard

### 6. Advanced Patterns

#### Circuit Breaking

```yaml
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: circuit-breaker
spec:
  host: backend-service
  trafficPolicy:
    connectionPool:
      tcp:
        maxConnections: 100
      http:
        http1MaxPendingRequests: 10
        http2MaxRequests: 100
        maxRequestsPerConnection: 2
    outlierDetection:
      consecutive5xxErrors: 5
      interval: 10s
      baseEjectionTime: 30s
      maxEjectionPercent: 50
      minHealthPercent: 40
```

#### Fault Injection

**Delay Injection:**
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: fault-injection-delay
spec:
  hosts:
  - reviews
  http:
  - fault:
      delay:
        percentage:
          value: 10.0
        fixedDelay: 5s
    route:
    - destination:
        host: reviews
```

**Abort Injection:**
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: fault-injection-abort
spec:
  hosts:
  - reviews
  http:
  - fault:
      abort:
        percentage:
          value: 5.0
        httpStatus: 500
    route:
    - destination:
        host: reviews
```

#### Traffic Shifting (Progressive Rollout)

**Step 1: 100% to v1**
```yaml
spec:
  http:
  - route:
    - destination:
        host: reviews
        subset: v1
      weight: 100
```

**Step 2: 50/50 split**
```yaml
spec:
  http:
  - route:
    - destination:
        host: reviews
        subset: v1
      weight: 50
    - destination:
        host: reviews
        subset: v2
      weight: 50
```

**Step 3: 100% to v2**
```yaml
spec:
  http:
  - route:
    - destination:
        host: reviews
        subset: v2
      weight: 100
```

### 7.  BookInfo Sample Application

Deploy Istio's sample application:

```bash
# Deploy BookInfo
kubectl apply -f samples/bookinfo/platform/kube/bookinfo.yaml

# Create Gateway and VirtualService
kubectl apply -f samples/bookinfo/networking/bookinfo-gateway.yaml

# Get ingress IP
export INGRESS_HOST=$(kubectl -n istio-system get service istio-ingressgateway \
  -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Access application
curl http://$INGRESS_HOST/productpage
```

### 8. Multi-Cluster Service Mesh

**Benefits:**
- High availability across clusters
- Geographic distribution
- Migration scenarios
- Blast radius reduction

**Architecture Options:**
- Single control plane
- Multiple control planes (federation)
- Multi-primary
- Primary-remote

## Hands-On Labs

### Lab 1: Istio Installation
See `labs/05-service-mesh/lab1-install.md`

**Objectives:**
- Install Istio with demo profile
- Enable sidecar injection
- Deploy BookInfo application
- Explore Kiali dashboard

### Lab 2: Traffic Management
See `labs/05-service-mesh/lab2-traffic.md`

**Objectives:**
- Configure Gateway and VirtualService
- Implement canary deployment
- Test traffic mirroring
- Configure retries and timeouts

### Lab 3: Security with mTLS
See `labs/05-service-mesh/lab3-security.md`

**Objectives:**
- Enable STRICT mTLS
- Create authorization policies
- Test service-to-service authentication
- Implement JWT authentication

## Quick Reference

### istioctl Commands

```bash
# Install Istio
istioctl install --set profile=demo -y

# Verify installation
istioctl verify-install

# Check proxy status
istioctl proxy-status

# Analyze configuration
istioctl analyze

# Get proxy configuration
istioctl proxy-config routes <pod-name>

# Enable debug logging
istioctl proxy-config log <pod-name> --level debug

# Uninstall Istio
istioctl uninstall --purge -y
```

### Debugging

```bash
# Check sidecar injection
kubectl get pod <pod-name> -o jsonpath='{.spec.containers[*].name}'

# View Envoy logs
kubectl logs <pod-name> -c istio-proxy

# Check configuration
istioctl analyze -n default

# Describe VirtualService
kubectl describe virtualservice <name>

# Get metrics
kubectl exec <pod-name> -c istio-proxy -- curl localhost:15000/stats
```

## Best Practices

1. **Start Simple**: Use demo profile for learning, production for prod
2. **Gradual Adoption**: Enable sidecar injection per namespace
3. **mTLS**: Start with PERMISSIVE, then STRICT
4. **Traffic Management**: Test canary with small percentages
5. **Observability**: Use Kiali for visualization
6. **Performance**: Monitor proxy resource usage
7. **Security**: Default deny, explicit allow

## Troubleshooting

### Sidecar Not Injected

```bash
# Check namespace label
kubectl get namespace -L istio-injection

# Manually inject
istioctl kube-inject -f deployment.yaml | kubectl apply -f -

# Check injection webhook
kubectl get mutatingwebhookconfiguration
```

### Service Not Accessible

```bash
# Check Gateway
kubectl get gateway

# Check VirtualService
kubectl get virtualservice

# Analyze config
istioctl analyze

# Check ingress logs
kubectl logs -n istio-system -l app=istio-ingressgateway
```

### mTLS Issues

```bash
# Check PeerAuthentication
kubectl get peerauthentication -A

# Check mTLS status
istioctl authn tls-check <pod-name>

# View certificate
kubectl exec <pod-name> -c istio-proxy -- \
  openssl s_client -showcerts -connect <service>:443
```

## Additional Resources

- [Istio Documentation](https://istio.io/latest/docs/)
- [Istio Best Practices](https://istio.io/latest/docs/ops/best-practices/)
- [Envoy Proxy Documentation](https://www.envoyproxy.io/docs)
- [Service Mesh Patterns](https://www.oreilly.com/library/view/istio-up-and/9781492043775/)

## Next Steps

- **Module 06: GitOps** - Deploy Istio resources with GitOps
- **Module 07: Disaster Recovery** - Multi-cluster mesh for DR

## Workshop Resources

- Sample manifests: `resources/05-service-mesh/`
- Automation scripts: `scripts/05-service-mesh/`
- Labs: `labs/05-service-mesh/`
