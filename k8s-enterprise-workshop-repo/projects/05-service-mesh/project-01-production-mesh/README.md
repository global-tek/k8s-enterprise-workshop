# Project 01: Production-Ready Service Mesh Implementation

## Project Overview

Deploy a complete, production-ready service mesh infrastructure using Istio to manage a multi-tier e-commerce application. Implement traffic management, security policies, observability, and resilience patterns across all microservices with proper staging, canary deployments, and disaster recovery capabilities.

## Project Objectives

- Deploy Istio control plane with high availability
- Implement multi-environment strategy (dev, staging, production)
- Configure intelligent traffic routing with canary deployments
- Enforce zero-trust security with mTLS and authorization policies
- Integrate observability stack (Prometheus, Grafana, Kiali, Jaeger)
- Implement circuit breakers and fault injection for resilience
- Configure ingress/egress gateways with TLS termination
- Set up monitoring, alerting, and SLO tracking
- Document runbooks and disaster recovery procedures

## Technologies Used

- **Istio 1.20**: Service mesh control and data plane
- **Kubernetes 1.28+**: Container orchestration
- **Envoy**: Sidecar proxy
- **Prometheus/Grafana**: Metrics and dashboards
- **Kiali**: Service mesh visualization
- **Jaeger**: Distributed tracing
- **Cert-Manager**: Certificate management
- **External DNS**: DNS automation
- **Bookinfo + Custom App**: Sample applications

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│        Production Service Mesh Architecture                  │
└─────────────────────────────────────────────────────────────┘

                    External Traffic
                          │
                          ▼
                ┌─────────────────┐
                │  Cloud Load     │
                │  Balancer       │
                └────────┬────────┘
                         │
         ┌───────────────┼───────────────┐
         │               │               │
    ┌────▼────┐    ┌────▼────┐    ┌────▼────┐
    │ Ingress │    │ Ingress │    │ Ingress │
    │Gateway 1│    │Gateway 2│    │Gateway 3│
    │ (HA)    │    │ (HA)    │    │ (HA)    │
    └────┬────┘    └────┬────┘    └────┬────┘
         │               │               │
         └───────────────┼───────────────┘
                         │
              Istio Virtual Services
                         │
         ┌───────────────┼───────────────┐
         │               │               │
    ┌────▼─────┐   ┌────▼─────┐   ┌────▼─────┐
    │ Frontend │   │   API    │   │  Admin   │
    │ (React)  │   │ Gateway  │   │  Portal  │
    │ v1: 90%  │   │          │   │          │
    │ v2: 10%  │   │          │   │          │
    └────┬─────┘   └────┬─────┘   └────┬─────┘
         │               │               │
         └───────────────┼───────────────┘
                         │
         ┌───────────────┼───────────────┐
         │               │               │
    ┌────▼─────┐   ┌────▼─────┐   ┌────▼─────┐
    │  Orders  │   │ Products │   │  Users   │
    │  Service │   │ Service  │   │ Service  │
    └────┬─────┘   └────┬─────┘   └────┬─────┘
         │               │               │
         └───────────────┼───────────────┘
                         │
         ┌───────────────┼───────────────┐
         │               │               │
    ┌────▼─────┐   ┌────▼─────┐   ┌────▼─────┐
    │Inventory │   │ Payment  │   │ Shipping │
    │ Service  │   │ Service  │   │ Service  │
    └────┬─────┘   └────┬─────┘   └────┬─────┘
         │               │               │
         └───────────────┼───────────────┘
                         │
              External Services (Egress)
                         │
         ┌───────────────┼───────────────┐
         │               │               │
    ┌────▼─────┐   ┌────▼─────┐   ┌────▼─────┐
    │Stripe API│   │Twilio API│   │AWS S3    │
    └──────────┘   └──────────┘   └──────────┘

Control Plane (istio-system):
┌────────────┐  ┌────────────┐  ┌────────────┐
│  Istiod 1  │  │  Istiod 2  │  │  Istiod 3  │
│    (HA)    │  │    (HA)    │  │    (HA)    │
└────────────┘  └────────────┘  └────────────┘

Observability Stack:
┌───────────┬───────────┬───────────┬───────────┐
│Prometheus │  Grafana  │   Kiali   │  Jaeger   │
└───────────┴───────────┴───────────┴───────────┘
```

## Duration

8-12 hours

## Project Structure

```
projects/05-service-mesh/project-01-production-mesh/
├── README.md
├── infrastructure/
│   ├── istio/
│   │   ├── control-plane-ha.yaml
│   │   ├── ingress-gateway.yaml
│   │   ├── egress-gateway.yaml
│   │   └── mesh-config.yaml
│   ├── observability/
│   │   ├── prometheus-rules.yaml
│   │   ├── grafana-dashboards/
│   │   ├── kiali-config.yaml
│   │   └── jaeger-config.yaml
│   └── certificates/
│       ├── cert-manager.yaml
│       └── certificates.yaml
├── applications/
│   ├── frontend/
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   └── virtualservice.yaml
│   ├── orders/
│   ├── products/
│   ├── users/
│   ├── inventory/
│   ├── payment/
│   └── shipping/
├── traffic-management/
│   ├── gateways/
│   │   ├── ingress-gateway.yaml
│   │   └── egress-gateway.yaml
│   ├── virtualservices/
│   ├── destinationrules/
│   └── canary-deployments/
│       ├── frontend-canary.yaml
│       └── rollout-strategy.md
├── security/
│   ├── mtls/
│   │   ├── mesh-mtls-strict.yaml
│   │   └── namespace-policies.yaml
│   ├── authorization/
│   │   ├── deny-all.yaml
│   │   ├── service-rbac.yaml
│   │   └── jwt-policies.yaml
│   └── certificates/
├── resilience/
│   ├── circuit-breakers.yaml
│   ├── retries.yaml
│   ├── timeouts.yaml
│   └── outlier-detection.yaml
└── docs/
    ├── architecture.md
    ├── runbooks/
    │   ├── traffic-routing.md
    │   ├── canary-rollback.md
    │   ├── mtls-troubleshooting.md
    │   └── incident-response.md
    ├── disaster-recovery.md
    └── slo-definitions.md
```

## Implementation Steps

### Phase 1: Infrastructure Setup (2 hours)

#### Step 1: Deploy High-Availability Istio Control Plane

```bash
# Create istio-system namespace
kubectl create namespace istio-system

# Install Istio with HA configuration
cat <<EOF > istio-ha-config.yaml
apiVersion: install.istio.io/v1alpha1
kind: IstioOperator
metadata:
  namespace: istio-system
  name: istio-production
spec:
  profile: production
  
  # High Availability settings
  components:
    pilot:
      k8s:
        replicaCount: 3
        resources:
          requests:
            cpu: 500m
            memory: 2Gi
          limits:
            cpu: 2000m
            memory: 4Gi
        hpaSpec:
          minReplicas: 3
          maxReplicas: 5
          metrics:
          - type: Resource
            resource:
              name: cpu
              targetAverageUtilization: 80
        podDisruptionBudget:
          minAvailable: 2
    
    ingressGateways:
    - name: istio-ingressgateway
      enabled: true
      k8s:
        replicaCount: 3
        resources:
          requests:
            cpu: 1000m
            memory: 1Gi
          limits:
            cpu: 2000m
            memory: 2Gi
        hpaSpec:
          minReplicas: 3
          maxReplicas: 10
          metrics:
          - type: Resource
            resource:
              name: cpu
              targetAverageUtilization: 80
        podDisruptionBudget:
          minAvailable: 2
        service:
          type: LoadBalancer
          ports:
          - name: http2
            port: 80
            targetPort: 8080
          - name: https
            port: 443
            targetPort: 8443
          annotations:
            service.beta.kubernetes.io/aws-load-balancer-type: "nlb"
            service.beta.kubernetes.io/aws-load-balancer-cross-zone-load-balancing-enabled: "true"
    
    egressGateways:
    - name: istio-egressgateway
      enabled: true
      k8s:
        replicaCount: 2
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
  
  # Mesh configuration
  meshConfig:
    accessLogFile: /dev/stdout
    accessLogEncoding: JSON
    
    # Enable tracing
    enableTracing: true
    defaultConfig:
      tracing:
        sampling: 10.0
        zipkin:
          address: jaeger-collector.istio-system:9411
    
    # Outbound traffic policy
    outboundTrafficPolicy:
      mode: REGISTRY_ONLY
    
    # mTLS settings
    enableAutoMtls: true
    
    # Service discovery
    discoverySelectors:
    - matchLabels:
        istio-discovery: enabled
  
  # Global values
  values:
    global:
      # Multi-cluster setup ready
      multiCluster:
        clusterName: production-cluster-1
      
      # Logging
      logging:
        level: "default:info"
      
      # Proxy settings
      proxy:
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 2000m
            memory: 1Gi
        
        # Lifecycle hooks
        lifecycle:
          preStop:
            exec:
              command: ["/bin/sh", "-c", "sleep 15"]
        
        # Concurrency
        concurrency: 2
      
      # Use istiod for CA
      pilotCertProvider: istiod
EOF

# Install Istio
istioctl install -f istio-ha-config.yaml -y

# Verify installation
kubectl get pods -n istio-system
kubectl get svc -n istio-system

# Check control plane status
istioctl verify-install
```

#### Step 2: Deploy Cert-Manager for Certificate Management

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Wait for cert-manager
kubectl wait --for=condition=available --timeout=300s \
  deployment/cert-manager -n cert-manager
kubectl wait --for=condition=available --timeout=300s \
  deployment/cert-manager-webhook -n cert-manager
kubectl wait --for=condition=available --timeout=300s \
  deployment/cert-manager-cainjector -n cert-manager

# Create ClusterIssuer for Let's Encrypt
cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: ops@example.com
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
    - http01:
        ingress:
          class: istio
---
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-staging
spec:
  acme:
    server: https://acme-staging-v02.api.letsencrypt.org/directory
    email: ops@example.com
    privateKeySecretRef:
      name: letsencrypt-staging
    solvers:
    - http01:
        ingress:
          class: istio
EOF

# Create TLS certificate for ingress
cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: ingress-cert
  namespace: istio-system
spec:
  secretName: ingress-cert-tls
  issuerRef:
    name: letsencrypt-prod
    kind: ClusterIssuer
  dnsNames:
  - "*.example.com"
  - "example.com"
EOF
```

#### Step 3: Deploy Observability Stack

```bash
# Deploy Prometheus
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/prometheus.yaml

# Deploy Grafana
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/grafana.yaml

# Deploy Kiali
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/kiali.yaml

# Deploy Jaeger
kubectl apply -f https://raw.githubusercontent.com/istio/istio/release-1.20/samples/addons/jaeger.yaml

# Wait for deployments
kubectl wait --for=condition=available --timeout=300s \
  deployment/prometheus -n istio-system
kubectl wait --for=condition=available --timeout=300s \
  deployment/grafana -n istio-system
kubectl wait --for=condition=available --timeout=300s \
  deployment/kiali -n istio-system
kubectl wait --for=condition=available --timeout=300s \
  deployment/jaeger -n istio-system

# Expose Kiali via Ingress Gateway
cat <<EOF | kubectl apply -f -
apiVersion: networking.istio.io/v1beta1
kind: Gateway
metadata:
  name: observability-gateway
  namespace: istio-system
spec:
  selector:
    istio: ingressgateway
  servers:
  - port:
      number: 80
      name: http-kiali
      protocol: HTTP
    hosts:
    - kiali.example.com
    - grafana.example.com
    - jaeger.example.com
---
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: kiali
  namespace: istio-system
spec:
  hosts:
  - kiali.example.com
  gateways:
  - observability-gateway
  http:
  - route:
    - destination:
        host: kiali
        port:
          number: 20001
---
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: grafana
  namespace: istio-system
spec:
  hosts:
  - grafana.example.com
  gateways:
  - observability-gateway
  http:
  - route:
    - destination:
        host: grafana
        port:
          number: 3000
---
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: jaeger
  namespace: istio-system
spec:
  hosts:
  - jaeger.example.com
  gateways:
  - observability-gateway
  http:
  - route:
    - destination:
        host: jaeger-query
        port:
          number: 16686
EOF
```

### Phase 2: Application Deployment (3 hours)

#### Step 4: Create Namespaces with Automatic Sidecar Injection

```bash
# Create namespaces for different environments
for env in production staging dev; do
  kubectl create namespace ${env}
  kubectl label namespace ${env} istio-injection=enabled
  kubectl label namespace ${env} istio-discovery=enabled
  kubectl label namespace ${env} environment=${env}
done

# Verify injection labels
kubectl get namespaces -L istio-injection,environment
```

#### Step 5: Deploy E-Commerce Application

```bash
# Deploy to production namespace
kubectl apply -n production -f - <<EOF
# Frontend Service
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  labels:
    app: frontend
    service: frontend
spec:
  ports:
  - port: 80
    targetPort: 3000
    name: http
  selector:
    app: frontend
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend-v1
  labels:
    app: frontend
    version: v1
spec:
  replicas: 3
  selector:
    matchLabels:
      app: frontend
      version: v1
  template:
    metadata:
      labels:
        app: frontend
        version: v1
    spec:
      containers:
      - name: frontend
        image: myregistry/frontend:v1.0.0
        ports:
        - containerPort: 3000
        env:
        - name: API_GATEWAY_URL
          value: "http://api-gateway"
        resources:
          requests:
            cpu: 200m
            memory: 256Mi
          limits:
            cpu: 1000m
            memory: 512Mi
        livenessProbe:
          httpGet:
            path: /health
            port: 3000
          initialDelaySeconds: 10
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: 3000
          initialDelaySeconds: 5
          periodSeconds: 5
---
# API Gateway
apiVersion: v1
kind: Service
metadata:
  name: api-gateway
  labels:
    app: api-gateway
    service: api-gateway
spec:
  ports:
  - port: 80
    targetPort: 8080
    name: http
  selector:
    app: api-gateway
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-gateway
  labels:
    app: api-gateway
    version: v1
spec:
  replicas: 3
  selector:
    matchLabels:
      app: api-gateway
      version: v1
  template:
    metadata:
      labels:
        app: api-gateway
        version: v1
    spec:
      containers:
      - name: gateway
        image: myregistry/api-gateway:v1.0.0
        ports:
        - containerPort: 8080
        resources:
          requests:
            cpu: 500m
            memory: 512Mi
          limits:
            cpu: 2000m
            memory: 1Gi
---
# Orders Service
apiVersion: v1
kind: Service
metadata:
  name: orders
  labels:
    app: orders
    service: orders
spec:
  ports:
  - port: 80
    targetPort: 8080
    name: http
  selector:
    app: orders
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: orders
  labels:
    app: orders
    version: v1
spec:
  replicas: 3
  selector:
    matchLabels:
      app: orders
      version: v1
  template:
    metadata:
      labels:
        app: orders
        version: v1
    spec:
      containers:
      - name: orders
        image: myregistry/orders:v1.0.0
        ports:
        - containerPort: 8080
        env:
        - name: INVENTORY_SERVICE
          value: "http://inventory"
        - name: PAYMENT_SERVICE
          value: "http://payment"
        resources:
          requests:
            cpu: 300m
            memory: 384Mi
---
# Products Service
apiVersion: v1
kind: Service
metadata:
  name: products
  labels:
    app: products
    service: products
spec:
  ports:
  - port: 80
    targetPort: 8080
    name: http
  selector:
    app: products
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: products
  labels:
    app: products
    version: v1
spec:
  replicas: 2
  selector:
    matchLabels:
      app: products
      version: v1
  template:
    metadata:
      labels:
        app: products
        version: v1
    spec:
      containers:
      - name: products
        image: myregistry/products:v1.0.0
        ports:
        - containerPort: 8080
---
# Inventory Service
apiVersion: v1
kind: Service
metadata:
  name: inventory
  labels:
    app: inventory
    service: inventory
spec:
  ports:
  - port: 80
    targetPort: 8080
    name: http
  selector:
    app: inventory
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inventory
  labels:
    app: inventory
    version: v1
spec:
  replicas: 2
  selector:
    matchLabels:
      app: inventory
      version: v1
  template:
    metadata:
      labels:
        app: inventory
        version: v1
    spec:
      containers:
      - name: inventory
        image: myregistry/inventory:v1.0.0
        ports:
        - containerPort: 8080
---
# Payment Service
apiVersion: v1
kind: Service
metadata:
  name: payment
  labels:
    app: payment
    service: payment
spec:
  ports:
  - port: 80
    targetPort: 8080
    name: http
  selector:
    app: payment
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment
  labels:
    app: payment
    version: v1
spec:
  replicas: 3
  selector:
    matchLabels:
      app: payment
      version: v1
  template:
    metadata:
      labels:
        app: payment
        version: v1
    spec:
      containers:
      - name: payment
        image: myregistry/payment:v1.0.0
        ports:
        - containerPort: 8080
EOF

# Verify deployments
kubectl get pods -n production
kubectl get svc -n production
```

### Phase 3: Traffic Management (2 hours)

#### Step 6: Configure Ingress Gateway

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.istio.io/v1beta1
kind: Gateway
metadata:
  name: ecommerce-gateway
  namespace: production
spec:
  selector:
    istio: ingressgateway
  servers:
  # HTTP (redirect to HTTPS)
  - port:
      number: 80
      name: http
      protocol: HTTP
    hosts:
    - "shop.example.com"
    - "api.example.com"
    tls:
      httpsRedirect: true
  
  # HTTPS
  - port:
      number: 443
      name: https
      protocol: HTTPS
    hosts:
    - "shop.example.com"
    - "api.example.com"
    tls:
      mode: SIMPLE
      credentialName: ingress-cert-tls
EOF
```

#### Step 7: Configure VirtualServices and DestinationRules

```bash
cat <<EOF | kubectl apply -f -
# Frontend VirtualService
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: frontend
  namespace: production
spec:
  hosts:
  - "shop.example.com"
  gateways:
  - ecommerce-gateway
  http:
  - match:
    - uri:
        prefix: "/"
    route:
    - destination:
        host: frontend
        port:
          number: 80
        subset: v1
      weight: 90
    - destination:
        host: frontend
        port:
          number: 80
        subset: v2
      weight: 10
    timeout: 10s
    retries:
      attempts: 3
      perTryTimeout: 2s
      retryOn: 5xx,reset,connect-failure,refused-stream
---
# API Gateway VirtualService
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: api-gateway
  namespace: production
spec:
  hosts:
  - "api.example.com"
  gateways:
  - ecommerce-gateway
  http:
  - match:
    - uri:
        prefix: "/api/"
    rewrite:
      uri: "/"
    route:
    - destination:
        host: api-gateway
        port:
          number: 80
    timeout: 30s
---
# DestinationRules
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: frontend
  namespace: production
spec:
  host: frontend
  trafficPolicy:
    connectionPool:
      tcp:
        maxConnections: 100
      http:
        http1MaxPendingRequests: 50
        http2MaxRequests: 100
        maxRequestsPerConnection: 2
    loadBalancer:
      simple: LEAST_REQUEST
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
---
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: orders
  namespace: production
spec:
  host: orders
  trafficPolicy:
    connectionPool:
      tcp:
        maxConnections: 50
      http:
        http1MaxPendingRequests: 25
        maxRequestsPerConnection: 1
    outlierDetection:
      consecutive5xxErrors: 3
      interval: 10s
      baseEjectionTime: 30s
  subsets:
  - name: v1
    labels:
      version: v1
EOF
```

### Phase 4: Security Implementation (2 hours)

#### Step 8: Enable Strict mTLS

```bash
cat <<EOF | kubectl apply -f -
# Mesh-wide strict mTLS
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: istio-system
spec:
  mtls:
    mode: STRICT
---
# Production namespace mTLS
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: production-mtls
  namespace: production
spec:
  mtls:
    mode: STRICT
EOF
```

#### Step 9: Implement Authorization Policies

```bash
cat <<EOF | kubectl apply -f -
# Deny all by default
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: deny-all
  namespace: production
spec: {}
---
# Allow ingress gateway to frontend
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-ingress-to-frontend
  namespace: production
spec:
  selector:
    matchLabels:
      app: frontend
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/istio-system/sa/istio-ingressgateway-service-account"]
    to:
    - operation:
        methods: ["GET", "POST"]
---
# Allow frontend to API gateway
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-frontend-to-api
  namespace: production
spec:
  selector:
    matchLabels:
      app: api-gateway
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/default"]
        namespaces: ["production"]
    to:
    - operation:
        methods: ["GET", "POST", "PUT", "DELETE"]
---
# Allow API gateway to backend services
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-api-to-services
  namespace: production
spec:
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/default"]
    to:
    - operation:
        methods: ["GET", "POST", "PUT", "DELETE"]
    when:
    - key: source.labels[app]
      values: ["api-gateway"]
  selector:
    matchLabels:
      service: orders
---
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-orders-to-deps
  namespace: production
spec:
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/default"]
    when:
    - key: source.labels[app]
      values: ["orders"]
  selector:
    matchLabels:
      app: inventory
---
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-orders-to-payment
  namespace: production
spec:
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/default"]
    when:
    - key: source.labels[app]
      values: ["orders"]
  selector:
    matchLabels:
      app: payment
EOF
```

### Phase 5: Canary Deployment (2 hours)

#### Step 10: Deploy Frontend v2 with Canary

```bash
# Deploy v2 (10% traffic)
kubectl apply -n production -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend-v2
  labels:
    app: frontend
    version: v2
spec:
  replicas: 1
  selector:
    matchLabels:
      app: frontend
      version: v2
  template:
    metadata:
      labels:
        app: frontend
        version: v2
    spec:
      containers:
      - name: frontend
        image: myregistry/frontend:v2.0.0
        ports:
        - containerPort: 3000
        resources:
          requests:
            cpu: 200m
            memory: 256Mi
EOF

# Monitor canary with Kiali
# If successful, increase traffic gradually:
# 10% → 25% → 50% → 75% → 100%

# Update VirtualService for 25% canary
kubectl patch virtualservice frontend -n production --type merge -p '
{
  "spec": {
    "http": [{
      "match": [{"uri": {"prefix": "/"}}],
      "route": [
        {"destination": {"host": "frontend", "subset": "v1"}, "weight": 75},
        {"destination": {"host": "frontend", "subset": "v2"}, "weight": 25}
      ]
    }]
  }
}'

# Continue monitoring in Grafana/Kiali
# If error rate increases or latency degrades, rollback:
kubectl patch virtualservice frontend -n production --type merge -p '
{
  "spec": {
    "http": [{
      "route": [
        {"destination": {"host": "frontend", "subset": "v1"}, "weight": 100}
      ]
    }]
  }
}'
```

### Phase 6: Monitoring and SLOs (1-2 hours)

#### Step 11: Configure Prometheus Rules

```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: istio-slo-rules
  namespace: istio-system
spec:
  groups:
  - name: istio-slos
    interval: 30s
    rules:
    # Availability SLO (99.9%)
    - record: slo:availability:ratio_rate5m
      expr: |
        sum(rate(istio_requests_total{response_code!~"5.."}[5m]))
        /
        sum(rate(istio_requests_total[5m]))
    
    # Latency SLO (P99 < 500ms)
    - record: slo:latency:p99
      expr: |
        histogram_quantile(0.99,
          rate(istio_request_duration_milliseconds_bucket[5m])
        )
    
    # Error budget burn rate
    - record: slo:error_budget:burn_rate
      expr: |
        (1 - slo:availability:ratio_rate5m) / (1 - 0.999)
    
    # Alerts
    - alert: HighErrorBudgetBurn
      expr: slo:error_budget:burn_rate > 14.4
      for: 2m
      labels:
        severity: critical
      annotations:
        summary: "Critical error budget burn"
        description: "Burning error budget at {{ \$value }}x rate"
    
    - alert: HighLatency
      expr: slo:latency:p99 > 500
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High P99 latency"
        description: "P99 latency is {{ \$value }}ms"
EOF
```

## Validation

### Production Readiness Checklist

- [ ] HA control plane deployed (3+ istiod replicas)
- [ ] HA ingress gateway (3+ replicas with PDB)
- [ ] TLS certificates configured
- [ ] mTLS enabled mesh-wide (STRICT mode)
- [ ] Authorization policies implemented
- [ ] All services have sidecar proxies injected
- [ ] Observability stack deployed and accessible
- [ ] Canary deployment tested
- [ ] Circuit breakers configured
- [ ] Retry and timeout policies set
- [ ] Egress gateway for external services
- [ ] SLO monitoring active
- [ ] Runbooks documented

### Test Scenarios

```bash
# 1. Test traffic routing
curl -H "Host: shop.example.com" https://shop.example.com/

# 2. Test canary deployment
for i in {1..100}; do
  curl -s https://shop.example.com/ | grep version
done | sort | uniq -c

# 3. Test circuit breaker
# Generate load
hey -z 30s -c 10 https://shop.example.com/

# 4. Test mTLS
kubectl exec -n production $(kubectl get pod -l app=frontend -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- curl -s http://localhost:15000/config_dump | jq '.configs[2].dynamic_active_clusters'

# 5. Test authorization
# Should fail (no direct access allowed)
kubectl exec -n production test-pod -- curl http://orders

# 6. Verify observability
# Check Kiali service graph
# Check Grafana dashboards
# Check Jaeger traces
```

## Disaster Recovery

### Backup Procedures

```bash
# Backup Istio configuration
kubectl get istiooperator -n istio-system -o yaml > backup/istio-config.yaml
kubectl get gateway,virtualservice,destinationrule -A -o yaml > backup/traffic-config.yaml
kubectl get peerauthentication,authorizationpolicy -A -o yaml > backup/security-config.yaml

# Backup application manifests
kubectl get deploy,svc,configmap,secret -n production -o yaml > backup/app-config.yaml
```

### Recovery Procedures

```bash
# Restore Istio
kubectl apply -f backup/istio-config.yaml
kubectl apply -f backup/traffic-config.yaml
kubectl apply -f backup/security-config.yaml

# Restore applications
kubectl apply -f backup/app-config.yaml

# Verify mesh health
istioctl analyze -A
```

## Key Learnings

1. **HA is critical** - Always run 3+ control plane replicas
2. **Gradual rollouts** - Canary deployments reduce risk
3. **Zero-trust security** - Deny-all + explicit allows
4. **Observability is key** - Logs, metrics, traces correlation
5. **Test failure scenarios** - Chaos engineering validates resilience
6. **Document everything** - Runbooks save time in incidents

## References

- [Istio Production Best Practices](https://istio.io/latest/docs/ops/best-practices/)
- [Istio Deployment Models](https://istio.io/latest/docs/ops/deployment/deployment-models/)
- [Service Mesh Patterns](https://www.manning.com/books/service-mesh-patterns)
