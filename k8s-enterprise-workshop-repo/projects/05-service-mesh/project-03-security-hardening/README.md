# Project 03: Service Mesh Security Hardening

## Project Overview

Implement comprehensive security hardening for an Istio service mesh, including defense-in-depth strategies, zero-trust architecture, advanced authentication and authorization, security auditing, and compliance controls. This project focuses on production-grade security beyond basic mTLS.

## Project Objectives

- Implement defense-in-depth security architecture
- Configure advanced mTLS policies with custom certificates
- Implement fine-grained authorization with RBAC and ABAC
- Set up external authentication with OAuth2/OIDC
- Configure security auditing and compliance logging
- Implement egress security controls
- Deploy Web Application Firewall (WAF) integration
- Set up security monitoring and threat detection
- Document security policies and incident response

## Technologies Used

- **Istio 1.20**: Service mesh security
- **Cert-Manager**: Certificate automation
- **OAuth2-Proxy**: External authentication
- **Keycloak/Auth0**: Identity provider
- **OPA (Open Policy Agent)**: Advanced policy enforcement
- **Falco**: Runtime security monitoring
- **ModSecurity**: Web Application Firewall
- **Vault**: Secrets management

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│         Defense-in-Depth Security Architecture              │
└────────────────────────────────────────────────────────────┘

Layer 1: Perimeter Security
    ┌──────────────────────────────────────┐
    │   WAF + DDoS Protection + TLS        │
    │   (ModSecurity + Ingress Gateway)    │
    └──────────────┬───────────────────────┘
                   │
Layer 2: Authentication
    ┌──────────────▼───────────────────────┐
    │   OAuth2/OIDC Authentication         │
    │   (Keycloak + RequestAuthentication) │
    └──────────────┬───────────────────────┘
                   │
Layer 3: Authorization
    ┌──────────────▼───────────────────────┐
    │   RBAC + ABAC Policies               │
    │   (AuthorizationPolicy + OPA)        │
    └──────────────┬───────────────────────┘
                   │
Layer 4: Service-to-Service Security
    ┌──────────────▼───────────────────────┐
    │   mTLS (Strict Mode)                 │
    │   SPIFFE Identity + Short-lived Certs│
    └──────────────┬───────────────────────┘
                   │
Layer 5: Application Security
    ┌──────────────▼───────────────────────┐
    │   Input Validation + Rate Limiting   │
    │   (EnvoyFilter + Lua Scripts)        │
    └──────────────┬───────────────────────┘
                   │
Layer 6: Audit & Compliance
    ┌──────────────▼───────────────────────┐
    │   Access Logs + Audit Trail          │
    │   (Structured Logging + SIEM)        │
    └──────────────────────────────────────┘

Security Controls:
┌────────────┬────────────┬────────────┬────────────┐
│ Network    │ Identity   │ Access     │ Monitoring │
│ Isolation  │ Mgmt       │ Control    │ & Audit    │
└────────────┴────────────┴────────────┴────────────┘
```

## Duration

8-10 hours

## Project Structure

```
projects/05-service-mesh/project-03-security-hardening/
├── README.md
├── certificates/
│   ├── custom-ca/
│   │   ├── root-ca.yaml
│   │   └── intermediate-ca.yaml
│   ├── service-certs/
│   │   └── app-certificates.yaml
│   └── rotation-policy.yaml
├── authentication/
│   ├── keycloak/
│   │   ├── deployment.yaml
│   │   └── realm-config.json
│   ├── oauth2-proxy/
│   │   └── proxy-deployment.yaml
│   └── request-authentication.yaml
├── authorization/
│   ├── rbac/
│   │   ├── service-roles.yaml
│   │   └── role-bindings.yaml
│   ├── abac/
│   │   └── attribute-policies.yaml
│   └── opa/
│       ├── policies.rego
│       └── opa-integration.yaml
├── waf/
│   ├── modsecurity/
│   │   ├── crs-rules.yaml
│   │   └── custom-rules.yaml
│   └── envoy-waf-filter.yaml
├── egress-security/
│   ├── egress-gateway.yaml
│   ├── service-entries.yaml
│   └── tls-origination.yaml
├── monitoring/
│   ├── falco/
│   │   ├── rules.yaml
│   │   └── sidekick.yaml
│   ├── audit-logs/
│   │   └── structured-logging.yaml
│   └── security-dashboards/
│       └── grafana-security.json
└── docs/
    ├── security-policies.md
    ├── incident-response.md
    ├── compliance-checklist.md
    └── runbooks/
        ├── certificate-rotation.md
        ├── security-incident.md
        └── threat-detection.md
```

## Implementation Steps

### Phase 1: Certificate Management (2 hours)

#### Step 1: Deploy Custom Certificate Authority

```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

kubectl wait --for=condition=available --timeout=300s \
  deployment/cert-manager -n cert-manager

# Create custom root CA
kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: root-ca-secret
  namespace: cert-manager
type: Opaque
stringData:
  tls.crt: |
    -----BEGIN CERTIFICATE-----
    # Your root CA certificate
    -----END CERTIFICATE-----
  tls.key: |
    -----BEGIN RSA PRIVATE KEY-----
    # Your root CA private key
    -----END RSA PRIVATE KEY-----
---
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: istio-ca
spec:
  ca:
    secretName: root-ca-secret
EOF

# Create intermediate CA for Istio
kubectl apply -f - <<EOF
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: istio-ca-cert
  namespace: istio-system
spec:
  isCA: true
  commonName: istio-ca
  secretName: istio-ca-cert
  duration: 87600h # 10 years
  renewBefore: 720h # 30 days
  issuerRef:
    name: istio-ca
    kind: ClusterIssuer
  privateKey:
    algorithm: RSA
    size: 4096
---
apiVersion: cert-manager.io/v1
kind: Issuer
metadata:
  name: istio-ca-issuer
  namespace: istio-system
spec:
  ca:
    secretName: istio-ca-cert
EOF

# Configure Istio to use custom CA
kubectl apply  -f - <<EOF
apiVersion: install.istio.io/v1alpha1
kind: IstioOperator
metadata:
  name: istio-security-hardened
  namespace: istio-system
spec:
  profile: default
  
  meshConfig:
    # Certificate settings
    certificates:
    - secretName: istio-ca-cert
      dnsNames:
      - istio-ca.istio-system.svc
    
    # CA configuration
    ca:
      address: cert-manager-istio-csr.cert-manager.svc:443
      tlsSettings:
        mode: SIMPLE
    
    # mTLS settings
    enableAutoMtls: true
    
    # Certificate TTL
    defaultConfig:
      proxyMetadata:
        ISTIO_META_CERT_TTL: "24h"
  
  values:
    global:
      pilotCertProvider: custom
      caAddress: cert-manager-istio-csr.cert-manager.svc:443
EOF
```

#### Step 2: Implement Certificate Rotation Policy

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: cert-rotation-policy
  namespace: istio-system
data:
  policy.yaml: |
    # Certificate Rotation Policy
    
    rotation_schedule:
      # Server certificates (short-lived)
      service_certs:
        ttl: 24h
        renew_before: 2h
        grace_period: 1h
      
      # CA certificates (long-lived)
      ca_certs:
        ttl: 8760h  # 1 year
        renew_before: 720h  # 30 days
        grace_period: 168h  # 7 days
    
    validation:
      # Continuous validation
      check_interval: 1h
      expiry_warning_threshold: 168h  # 7 days
      
    monitoring:
      metrics:
        - cert_expiry_seconds
        - cert_rotation_total
        - cert_rotation_failures
EOF
```

### Phase 2: External Authentication (2 hours)

#### Step 3: Deploy Keycloak Identity Provider

```bash
# Create keycloak namespace
kubectl create namespace keycloak

# Deploy Keycloak
kubectl apply -n keycloak -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: keycloak
spec:
  replicas: 2
  selector:
    matchLabels:
      app: keycloak
  template:
    metadata:
      labels:
        app: keycloak
    spec:
      containers:
      - name: keycloak
        image: quay.io/keycloak/keycloak:23.0
        args: ["start-dev"]
        env:
        - name: KEYCLOAK_ADMIN
          value: "admin"
        - name: KEYCLOAK_ADMIN_PASSWORD
          valueFrom:
            secretKeyRef:
              name: keycloak-admin
              key: password
        - name: KC_PROXY
          value: "edge"
        ports:
        - name: http
          containerPort: 8080
        readinessProbe:
          httpGet:
            path: /realms/master
            port: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: keycloak
spec:
  ports:
  - name: http
    port: 8080
    targetPort: 8080
  selector:
    app: keycloak
---
apiVersion: v1
kind: Secret
metadata:
  name: keycloak-admin
type: Opaque
stringData:
  password: "change-me-in-production"
EOF

# Wait for Keycloak
kubectl wait --for=condition=ready pod -l app=keycloak -n keycloak --timeout=300s
```

#### Step 4: Configure OAuth2 RequestAuthentication

```bash
# Create OAuth2 client in Keycloak (manual step or automation)
# Then configure RequestAuthentication in Istio

kubectl apply -f - <<EOF
apiVersion: security.istio.io/v1beta1
kind: RequestAuthentication
metadata:
  name: jwt-auth
  namespace: production
spec:
  selector:
    matchLabels:
      app: frontend
  jwtRules:
  - issuer: "https://keycloak.example.com/realms/production"
    jwksUri: "https://keycloak.example.com/realms/production/protocol/openid-connect/certs"
    audiences:
    - "istio-mesh"
    forwardOriginalToken: true
---
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: require-jwt
  namespace: production
spec:
  selector:
    matchLabels:
      app: frontend
  action: ALLOW
  rules:
  - from:
    - source:
        requestPrincipals: ["*"]
  - to:
    - operation:
        paths: ["/health", "/metrics"]
---
# Require specific claims
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: require-admin-role
  namespace: production
spec:
  selector:
    matchLabels:
      app: admin-api
  action: ALLOW
  rules:
  - when:
    - key: request.auth.claims[roles]
      values: ["admin"]
EOF
```

### Phase 3: Advanced Authorization (2 hours)

#### Step 5: Implement RBAC Policies

```bash
cat <<EOF | kubectl apply -f -
# Service Account RBAC
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: service-rbac
  namespace: production
spec:
  action: ALLOW
  rules:
  # Frontend can call API Gateway
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/frontend"]
    to:
    - operation:
        methods: ["GET", "POST"]
    when:
    - key: destination.labels[app]
      values: ["api-gateway"]
  
  # API Gateway can call backend services
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/api-gateway"]
    to:
    - operation:
        methods: ["GET", "POST", "PUT", "DELETE"]
    when:
    - key: destination.labels[tier]
      values: ["backend"]
  
  # Orders service can call Payment and Inventory
  - from:
    - source:
        principals: ["cluster.local/ns/production/sa/orders"]
    to:
    - operation:
        methods: ["POST"]
    when:
    - key: destination.labels[app]
      values: ["payment", "inventory"]
---
# Method-based authorization
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: method-restrictions
  namespace: production
spec:
  selector:
    matchLabels:
      app: products
  action: ALLOW
  rules:
  # Read operations for everyone
  - to:
    - operation:
        methods: ["GET", "HEAD"]
  
  # Write operations require authentication
  - from:
    - source:
        requestPrincipals: ["*"]
    to:
    - operation:
        methods: ["POST", "PUT", "PATCH"]
  
  # Delete requires admin role
  - from:
    - source:
        requestPrincipals: ["*"]
    to:
    - operation:
        methods: ["DELETE"]
    when:
    - key: request.auth.claims[roles]
      values: ["admin"]
---
# Path-based authorization
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: path-restrictions
  namespace: production
spec:
  selector:
    matchLabels:
      app: api-gateway
  action: ALLOW
  rules:
  # Public endpoints
  - to:
    - operation:
        paths: ["/api/public/*", "/health", "/metrics"]
  
  # Private endpoints require auth
  - from:
    - source:
        requestPrincipals: ["*"]
    to:
    - operation:
        paths: ["/api/private/*", "/api/admin/*"]
---
# IP-based restrictions
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: admin-ip-allowlist
  namespace: production
spec:
  selector:
    matchLabels:
      app: admin-api
  action: ALLOW
  rules:
  - from:
    - source:
        ipBlocks: ["10.0.0.0/8", "192.168.1.0/24"]
---
# Time-based restrictions (using custom claims)
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: business-hours-only
  namespace: production
spec:
  selector:
    matchLabels:
      app: internal-api
  action: DENY
  rules:
  - when:
    - key: request.time.hour
      notValues: ["9", "10", "11", "12", "13", "14", "15", "16", "17"]
EOF
```

#### Step 6: Integrate OPA for Complex Policies

```bash
# Deploy OPA
kubectl create namespace opa

kubectl apply -n opa -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: opa
spec:
  replicas: 2
  selector:
    matchLabels:
      app: opa
  template:
    metadata:
      labels:
        app: opa
    spec:
      containers:
      - name: opa
        image: openpolicyagent/opa:latest
        args:
        - "run"
        - "--server"
        - "--addr=0.0.0.0:8181"
        - "--set=decision_logs.console=true"
        - "/policies"
        volumeMounts:
        - name: policies
          mountPath: /policies
        ports:
        - containerPort: 8181
      volumes:
      - name: policies
        configMap:
          name: opa-policies
---
apiVersion: v1
kind: Service
metadata:
  name: opa
spec:
  selector:
    app: opa
  ports:
  - port: 8181
    targetPort: 8181
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: opa-policies
data:
  policy.rego: |
    package istio.authz
    
    import input.attributes.request.http as http_request
    import input.parsed_path
    
    default allow = false
    
    # Allow health checks
    allow {
      http_request.path == "/health"
    }
    
    # Allow authenticated users to read
    allow {
      http_request.method == "GET"
      valid_token
    }
    
    # Admin users can write
    allow {
      http_request.method == "POST"
      is_admin
    }
    
    # Check for valid JWT
    valid_token {
      [header, payload, signature] := io.jwt.decode(bearer_token)
      payload.exp > time.now_ns() / 1000000000
    }
    
    # Check admin role
    is_admin {
      [header, payload, signature] := io.jwt.decode(bearer_token)
      payload.roles[_] == "admin"
    }
    
    # Extract bearer token
    bearer_token := t {
      v := http_request.headers.authorization
      startswith(v, "Bearer ")
      t := substring(v, 7, -1)
    }
EOF

# Configure Istio to use OPA
kubectl apply -f - <<EOF
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: opa-ext-authz
  namespace: production
spec:
  selector:
    matchLabels:
      app: frontend
  action: CUSTOM
  provider:
    name: "opa"
  rules:
  - to:
    - operation:
        paths: ["/*"]
EOF
```

### Phase 4: Web Application Firewall (2 hours)

#### Step 7: Deploy ModSecurity WAF

```bash
# Create EnvoyFilter for WAF
kubectl apply -f - <<EOF
apiVersion: networking.istio.io/v1alpha3
kind: EnvoyFilter
metadata:
  name: waf-filter
  namespace: istio-system
spec:
  workloadSelector:
    labels:
      istio: ingressgateway
  configPatches:
  - applyTo: HTTP_FILTER
    match:
      context: GATEWAY
      listener:
        filterChain:
          filter:
            name: "envoy.filters.network.http_connection_manager"
            subFilter:
              name: "envoy.filters.http.router"
    patch:
      operation: INSERT_BEFORE
      value:
        name: envoy.filters.http.wasm
        typed_config:
          "@type": type.googleapis.com/envoy.extensions.filters.http.wasm.v3.Wasm
          config:
            name: "waf"
            root_id: "waf_root"
            vm_config:
              runtime: "envoy.wasm.runtime.v8"
              code:
                local:
                  filename: "/etc/istio/extensions/waf.wasm"
            configuration:
              "@type": "type.googleapis.com/google.protobuf.StringValue"
              value: |
                {
                  "rules": [
                    {
                      "id": 1,
                      "msg": "SQL Injection Detected",
                      "regex": "(union|select|insert|update|delete|drop|create|alter)\\s",
                      "action": "deny"
                    },
                    {
                      "id": 2,
                      "msg": "XSS Attack Detected",
                      "regex": "(<script|javascript:|onerror=|onload=)",
                      "action": "deny"
                    },
                    {
                      "id": 3,
                      "msg": "Path Traversal Detected",
                      "regex": "(\\.\\./|\\.\\.\\\\)",
                      "action": "deny"
                    }
                  ]
                }
EOF

# Apply OWASP Core Rule Set
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: modsecurity-rules
  namespace: istio-system
data:
  sqli.conf: |
    # SQL Injection Rules
    SecRule ARGS "@detectSQLi" \\
      "id:942100,phase:2,block,msg:'SQL Injection Attack Detected'"
    
    SecRule REQUEST_URI "@detectSQLi" \\
      "id:942110,phase:2,block,msg:'SQL Injection in URI'"
  
  xss.conf: |
    # XSS Rules
    SecRule ARGS "@detectXSS" \\
      "id:941100,phase:2,block,msg:'XSS Attack Detected'"
    
    SecRule REQUEST_URI "@detectXSS" \\
      "id:941110,phase:2,block,msg:'XSS in URI'"
  
  scanner.conf: |
    # Scanner Detection
    SecRule REQUEST_HEADERS:User-Agent "@pm nikto nmap sqlmap" \\
      "id:913100,phase:1,block,msg:'Security Scanner Detected'"
EOF
```

### Phase 5: Security Monitoring (2 hours)

#### Step 8: Deploy Falco for Runtime Security

```bash
# Install Falco
helm repo add falcosecurity https://falcosecurity.github.io/charts
helm repo update

helm install falco falcosecurity/falco \
  --namespace falco --create-namespace \
  --set falcosidekick.enabled=true \
  --set falcosidekick.webui.enabled=true

# Configure Falco rules for Istio
kubectl apply -n falco -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: falco-rules-istio
data:
  istio_rules.yaml: |
    - rule: Unauthorized Process in Istio Sidecar
      desc: Detect unauthorized process running in istio-proxy container
      condition: >
        container.name = "istio-proxy" and
        proc.name != "pilot-agent" and
        proc.name != "envoy"
      output: >
        Unauthorized process in Istio sidecar
        (user=%user.name command=%proc.cmdline container=%container.name)
      priority: WARNING
    
    - rule: Istio Certificate Theft Attempt
      desc: Detect attempts to access Istio certificates
      condition: >
        open_read and
        container.name = "istio-proxy" and
        fd.name pmatch (/etc/certs/*, /var/run/secrets/istio/*)
      output: >
        Certificate access detected
        (user=%user.name file=%fd.name container=%container.name)
      priority: CRITICAL
    
    - rule: Suspicious Envoy Configuration Change
      desc: Detect unauthorized Envoy config changes
      condition: >
        open_write and
        container.name = "istio-proxy" and
        fd.name contains "/etc/istio/proxy"
      output: >
        Envoy config modification attempt
        (user=%user.name file=%fd.name)
      priority: CRITICAL
    
    - rule: mTLS Bypass Attempt
      desc: Detect attempts to bypass mTLS
      condition: >
        spawned_process and
        container.name = "istio-proxy" and
        proc.cmdline contains "ISTIO_MUTUAL"
      output: >
        mTLS bypass attempt detected
        (command=%proc.cmdline)
      priority: CRITICAL
EOF
```

#### Step 9: Configure Security Audit Logging

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: istio-security-audit
  namespace: istio-system
data:
  mesh: |
    # Enhanced audit logging
    accessLogFile: /dev/stdout
    accessLogEncoding: JSON
    accessLogFormat: |
      {
        "timestamp": "%START_TIME%",
        "source": {
          "ip": "%DOWNSTREAM_REMOTE_ADDRESS%",
          "principal": "%DOWNSTREAM_PEER_CERT_V_START%",
          "namespace": "%REQ(X-FORWARDED-CLIENT-CERT)%"
        },
        "destination": {
          "service": "%REQ(:AUTHORITY)%",
          "namespace": "%UPSTREAM_CLUSTER%"
        },
        "request": {
          "method": "%REQ(:METHOD)%",
          "path": "%REQ(X-ENVOY-ORIGINAL-PATH?:PATH)%",
          "protocol": "%PROTOCOL%",
          "id": "%REQ(X-REQUEST-ID)%",
          "size": "%BYTES_RECEIVED%"
        },
        "response": {
          "code": "%RESPONSE_CODE%",
          "flags": "%RESPONSE_FLAGS%",
          "size": "%BYTES_SENT%",
          "duration": "%DURATION%"
        },
        "security": {
          "mtls": "%DOWNSTREAM_PEER_CERT%",
          "jwt_claims": "%REQ(X-JWT-CLAIMS)%",
          "authz_result": "%DYNAMIC_METADATA(envoy.filters.http.rbac:shadow_effective_policy_id)%"
        }
      }
EOF

# Configure audit policy
kubectl apply -f - <<EOF
apiVersion: audit.k8s.io/v1
kind: Policy
metadata:
  name: istio-audit-policy
rules:
# Log security policy changes at RequestResponse level
- level: RequestResponse
  verbs: ["create", "update", "patch", "delete"]
  resources:
  - group: "security.istio.io"
    resources: ["authorizationpolicies", "peerauthentications", "requestauthentications"]

# Log certificate operations
- level: RequestResponse
  verbs: ["create", "delete"]
  resources:
  - group: "cert-manager.io"
    resources: ["certificates", "certificaterequests"]

# Log service mesh configuration changes
- level: RequestResponse
  verbs: ["create", "update", "patch", "delete"]
  resources:
  - group: "networking.istio.io"
    resources: ["virtualservices", "destinationrules", "gateways"]
EOF
```

### Phase 6: Egress Security (1 hour)

#### Step 10: Secure External Service Access

```bash
cat <<EOF | kubectl apply -f -
# Allow only specific external services
apiVersion: networking.istio.io/v1beta1
kind: ServiceEntry
metadata:
  name: stripe-api
  namespace: production
spec:
  hosts:
  - "api.stripe.com"
  ports:
  - number: 443
    name: https
    protocol: HTTPS
  location: MESH_EXTERNAL
  resolution: DNS
---
# TLS origination at egress gateway
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: stripe-tls
  namespace: production
spec:
  host: api.stripe.com
  trafficPolicy:
    tls:
      mode: SIMPLE
      sni: api.stripe.com
---
# Route through egress gateway
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: stripe-egress
  namespace: production
spec:
  hosts:
  - api.stripe.com
  gateways:
  - mesh
  - istio-egressgateway
  http:
  - match:
    - gateways:
      - mesh
      port: 443
    route:
    - destination:
        host: istio-egressgateway.istio-system.svc.cluster.local
        port:
          number: 443
  - match:
    - gateways:
      - istio-egressgateway
      port: 443
    route:
    - destination:
        host: api.stripe.com
        port:
          number: 443
---
# Deny all other external traffic
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: deny-external-egress
  namespace: istio-system
spec:
  selector:
    matchLabels:
      istio: egressgateway
  action: DENY
  rules:
  - to:
    - operation:
        hosts: ["*"]
    when:
    - key: destination.labels[allowed]
      notValues: ["true"]
EOF
```

## Validation

### Security Hardening Checklist

- [ ] Custom CA certificates deployed
- [ ] Certificate rotation automated
- [ ] OAuth2/OIDC authentication configured
- [ ] Fine-grained RBAC policies implemented
- [ ] OPA integration for complex policies
- [ ] WAF deployed and configured
- [ ] Runtime security monitoring active (Falco)
- [ ] Security audit logging enabled
- [ ] Egress traffic controlled
- [ ] All services using strict mTLS
- [ ] Security dashboards created

### Security Testing

```bash
# 1. Test mTLS enforcement
kubectl exec -n production deploy/test-pod -- \
  curl -k https://orders.production.svc.cluster.local
# Should fail without valid certificate

# 2. Test authentication
curl -H "Authorization: Bearer invalid-token" \
  https://shop.example.com/api/orders
# Should return 401 Unauthorized

# 3. Test authorization
curl -H "Authorization: Bearer valid-user-token" \
  https://shop.example.com/admin/users
# Should return 403 Ф Forbidden (not admin)

# 4. Test WAF
curl "https://shop.example.com/products?id=1'; DROP TABLE users--"
# Should be blocked by WAF

# 5. Test egress controls
kubectl exec -n production deploy/test-pod -- \
  curl https://malicious-site.com
# Should fail (not in ServiceEntry allowlist)

# 6. Verify audit logs
kubectl logs -n istio-system -l app=istiod | grep "authz"
```

## Compliance Mapping

### PCI-DSS Requirements

- **Requirement 6.5.1** (Injection Flaws): WAF with SQL injection rules
- **Requirement 6.5.7** (XSS): WAF with XSS detection
- **Requirement 8** (Authentication): OAuth2/OIDC integration
- **Requirement 10** (Logging): Comprehensive audit logs

### HIPAA Requirements

- **§164.312(a)(1)** (Access Control): AuthorizationPolicy RBAC
- **§164.312(e)(1)** (Transmission Security): mTLS encryption
- **§164.312(a)(2)(iv)** (Encryption): TLS 1.3, mTLS
- **§164.308(a)(1)(ii)(D)** (Information System Activity Review): Audit logs

### SOC 2 Type II

- **CC6.1** (Logical Access): RBAC, OAuth2
- **CC6.6** (Encryption): mTLS, TLS certificates
- **CC7.2** (System Monitoring): Falco, audit logs
- **CC8.1** (Change Management): Audit trail for policies

## Key Learnings

1. **Defense in depth** - Multiple security layers are essential
2. **Zero trust** - Never trust, always verify
3. **Certificate management** - Automation is critical
4. **Audit everything** - Comprehensive logging for compliance
5. **Test security** - Regular penetration testing required
6. **Policy as code** - Version control security policies
7. **Continuous monitoring** - Detect threats in real-time

## References

- [Istio Security Best Practices](https://istio.io/latest/docs/ops/best-practices/security/)
- [NIST Cybersecurity Framework](https://www.nist.gov/cyberframework)
- [OWASP Top 10](https://owasp.org/www-project-top-ten/)
- [CIS Kubernetes Benchmark](https://www.cisecurity.org/benchmark/kubernetes)
