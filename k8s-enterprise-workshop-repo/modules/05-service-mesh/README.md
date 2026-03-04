# Module 05: Service Mesh (Istio)

## Overview

Master service mesh concepts and implementation with Istio for advanced traffic management, security, and observability.

## Learning Objectives

- Understand service mesh architecture and use cases
- Deploy and configure Istio
- Implement advanced traffic routing and splitting
- Configure mutual TLS for service-to-service encryption
- Set up authorization policies
- Monitor mesh with Kiali and Jaeger
- Implement circuit breakers and resilience patterns

## Architecture

```
┌─────────────────────────────────────────────────────┐
│              Istio Control Plane                    │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐          │
│  │  istiod  │  │  Kiali   │  │  Jaeger  │          │
│  └──────────┘  └──────────┘  └──────────┘          │
└────────────┬────────────────────────────────────────┘
             │ Configuration
             │
┌────────────▼────────────────────────────────────────┐
│              Data Plane (Envoy Sidecars)            │
│                                                     │
│  ┌─────────────────┐       ┌─────────────────┐    │
│  │ App Container   │       │ App Container   │    │
│  │                 │       │                 │    │
│  │  ┌─────────┐    │       │  ┌─────────┐    │    │
│  │  │ Service │    │◄─────►│  │ Service │    │    │
│  │  │   A     │    │ mTLS  │  │   B     │    │    │
│  │  └─────────┘    │       │  └─────────┘    │    │
│  │       ▲         │       │       ▲         │    │
│  │       │         │       │       │         │    │
│  │  ┌────▼─────┐  │       │  ┌────▼─────┐  │    │
│  │  │  Envoy   │  │       │  │  Envoy   │  │    │
│  │  │  Proxy   │  │       │  │  Proxy   │  │    │
│  │  └──────────┘  │       │  └──────────┘  │    │
│  │  Pod A          │       │  Pod B          │    │
│  └─────────────────┘       └─────────────────┘    │
└─────────────────────────────────────────────────────┘
```

## Key Concepts

### 1. Traffic Management

**VirtualService** - Define routing rules:
```yaml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
  - reviews
  http:
  - match:
    - headers:
        end-user:
          exact: jason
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

**DestinationRule** - Configure load balancing, connection pooling:
```yaml
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: reviews
spec:
  host: reviews
  trafficPolicy:
    loadBalancer:
      consistentHash:
        httpHeaderName: user
    connectionPool:
      tcp:
        maxConnections: 100
      http:
        http1MaxPendingRequests: 50
        http2MaxRequests: 100
    outlierDetection:
      consecutiveErrors: 5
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
```

### 2. Security

**Peer Authentication** (mTLS):
```yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: production
spec:
  mtls:
    mode: STRICT  # STRICT, PERMISSIVE, or DISABLE
```

**Authorization Policy**:
```yaml
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: frontend-policy
  namespace: production
spec:
  selector:
    matchLabels:
      app: api
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/frontend"]
    to:
    - operation:
        methods: ["GET", "POST"]
        paths: ["/api/*"]
    when:
    - key: request.headers[x-api-version]
      values: ["v1"]
```

### 3. Resilience Patterns

**Circuit Breaker**:
```yaml
trafficPolicy:
  outlierDetection:
    consecutiveErrors: 5
    interval: 30s
    baseEjectionTime: 30s
    maxEjectionPercent: 50
    minHealthPercent: 50
```

**Retry and Timeout**:
```yaml
http:
- route:
  - destination:
      host: ratings
  retries:
    attempts: 3
    perTryTimeout: 2s
    retryOn: 5xx,reset,connect-failure
  timeout: 10s
```

## Labs

1. **[Lab 01: Install Istio](../../labs/05-service-mesh/lab-01-install)** - Deploy Istio
2. **[Lab 02: Traffic Management](../../labs/05-service-mesh/lab-02-traffic)** - Canary deployments
3. **[Lab 03: mTLS](../../labs/05-service-mesh/lab-03-mtls)** - Secure communication
4. **[Lab 04: Authorization](../../labs/05-service-mesh/lab-04-authz)** - Fine-grained access
5. **[Lab 05: Observability](../../labs/05-service-mesh/lab-05-observability)** - Kiali and Jaeger

## Projects

1. **[Microservices Platform](../../projects/05-service-mesh/project-01-microservices)** - Full mesh deployment
2. **[Zero-Trust Service Mesh](../../projects/05-service-mesh/project-02-zero-trust)** - Complete security
3. **[Multi-Cluster Mesh](../../projects/05-service-mesh/project-03-multi-cluster)** - Cross-cluster communication

## Next Steps

Proceed to **[Module 06: GitOps](../06-gitops/README.md)** for automated deployments.

---

**Service mesh: Because microservices need help communicating.**