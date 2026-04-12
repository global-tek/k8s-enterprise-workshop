# Lab 03: Istio Security - mTLS and Authorization

## Lab Overview

Implement zero-trust security with Istio's mutual TLS (mTLS), fine-grained authorization policies, and JWT authentication for securing service-to-service communication.

## Learning Objectives

- Enable automatic mTLS between services
- Implement authorization policies with RBAC
- Configure JWT authentication
- Use service-level authentication
- Implement namespace-level security
- Verify encrypted traffic with tcpdump

## Prerequisites

- Completed Lab 05-01: Istio Installation
- Completed Lab 05-02: Traffic Management
- Istio control plane running
- Bookinfo application deployed

## Duration

90 minutes

## Architecture

```
┌────────────────────────────────────────────────────────────┐
│                  Security Architecture                      │
└────────────────────────────────────────────────────────────┘

External Request (HTTP)
         │
         ▼
┌──────────────────┐
│ Ingress Gateway  │  ◄── JWT Validation
│  (TLS Termination) │
└────────┬─────────┘
         │ mTLS
         ▼
┌──────────────────────────────────────────────────────────┐
│               Service Mesh (mTLS Encrypted)               │
│                                                           │
│  ┌────────────┐  mTLS    ┌────────────┐  mTLS  ┌──────┐│
│  │ProductPage │◄────────►│  Reviews   │◄──────►│Ratings││
│  │            │          │            │         │      ││
│  │  + Envoy   │          │  + Envoy   │         │+Envoy││
│  └────────────┘          └────────────┘         └──────┘│
│                                                           │
│  AuthorizationPolicy:                                    │
│  - productpage CAN call reviews                          │
│  - reviews CAN call ratings                              │
│  - ratings CANNOT call anything                          │
└──────────────────────────────────────────────────────────┘

┌────────────────────────────────────────────────────────────┐
│                    mTLS Handshake                          │
│                                                             │
│  Service A                           Service B             │
│  ┌──────┐                             ┌──────┐            │
│  │Envoy │──1. ClientHello (SPIFFE)──►│Envoy │            │
│  │      │◄─2. ServerHello + Cert─────│      │            │
│  │      │──3. Client Cert────────────►│      │            │
│  │      │◄─4. Finished───────────────│      │            │
│  │      │──5. Encrypted Request──────►│      │            │
│  └──────┘                             └──────┘            │
│                                                             │
│  Certificates: Short-lived (24h), auto-rotated by Citadel  │
└────────────────────────────────────────────────────────────┘
```

## Lab Steps

### Part 1: Understanding mTLS Modes (15 minutes)

#### Step 1: Check Default mTLS Status

> **What:** Check Default mTLS Status.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# Verify Istio mTLS configuration
kubectl get peerauthentication -n istio-system

# Check current mTLS status for bookinfo namespace
istioctl x describe pod -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}')

# View mTLS status in dashboard
istioctl dashboard kiali
```

#### Step 2: View Current Traffic (Unencrypted)

> **What:** View Current Traffic (Unencrypted).
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# Create a test pod without sidecar
kubectl run -n bookinfo test-pod --image=curlimages/curl --command -- sleep infinity

# Access reviews from test pod (plain HTTP)
kubectl exec -n bookinfo test-pod -- curl -s http://reviews:9080/reviews/0

# This works because mTLS is in PERMISSIVE mode by default
```

#### Step 3: Verify Certificates

> **What:** Verify Certificates.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# Check Envoy certificates
istioctl proxy-config secret $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') -n bookinfo

# Should see:
# - default: Workload certificate
# - ROOTCA: Root CA certificate
```

### Part 2: Enable Strict mTLS (20 minutes)

#### Step 4: Enable Strict mTLS for Entire Mesh

> **What:** Enable Strict mTLS for Entire Mesh.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: istio-system
spec:
  mtls:
    mode: STRICT
EOF

# Verify applied
kubectl get peerauthentication -n istio-system default -o yaml
```

#### Step 5: Test Strict mTLS Enforcement

> **What:** Test Strict mTLS Enforcement.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# Try to access from pod without sidecar (should FAIL)
kubectl exec -n bookinfo test-pod -- curl -s http://reviews:9080/reviews/0 --max-time 5 || echo "Connection refused - mTLS working!"

# Access from pod with sidecar (should SUCCEED)
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- curl -s http://reviews:9080/reviews/0
```

#### Step 6: Verify Encrypted Traffic with tcpdump

> **What:** Verify Encrypted Traffic with tcpdump.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# Install tcpdump in a sidecar
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- sh -c "apk add tcpdump"

# Capture traffic while making request
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=reviews,version=v1 -o jsonpath='{.items[0].metadata.name}') \
  -c istio-proxy -- tcpdump -A -s 0 'tcp port 9080 and (((ip[2:2] - ((ip[0]&0xf)<<2)) - ((tcp[12]&0xf0)>>2)) != 0)' -i any &

# Make request
kubectl exec -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') \
  -c productpage -- curl -s http://reviews:9080/reviews/0

# Should see encrypted binary data, not plain text
```

### Part 3: Namespace-Level mTLS Configuration (15 minutes)

#### Step 7: Per-Namespace mTLS Policy

> **What:** Per-Namespace mTLS Policy.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# Create test namespace with PERMISSIVE mode
kubectl create namespace legacy-app
kubectl label namespace legacy-app istio-injection=enabled

cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: namespace-policy
  namespace: legacy-app
spec:
  mtls:
    mode: PERMISSIVE
EOF

# Deploy test service
kubectl apply -n legacy-app -f - <<EOF
apiVersion: v1
kind: Service
metadata:
  name: legacy-service
spec:
  selector:
    app: legacy
  ports:
  - port: 8080
    targetPort: 8080
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: legacy-app
spec:
  replicas: 1
  selector:
    matchLabels:
      app: legacy
  template:
    metadata:
      labels:
        app: legacy
    spec:
      containers:
      - name: app
        image: kennethreitz/httpbin
        ports:
        - containerPort: 8080
EOF
```

#### Step 8: Service-Level mTLS Override

> **What:** Service-Level mTLS Override.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: reviews-mtls
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: reviews
  mtls:
    mode: STRICT
  portLevelMtls:
    9080:
      mode: DISABLE  # Disable mTLS just for port 9080
EOF

# This is for gradual migration scenarios
```

### Part 4: Authorization Policies (25 minutes)

#### Step 9: Deny All by Default

> **What:** Deny All by Default.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: deny-all
  namespace: bookinfo
spec:
  {}
EOF

# Test access (should FAIL)
curl -s http://$GATEWAY_URL/productpage --max-time 5 || echo "Access denied"
```

#### Step 10: Allow Specific Service-to-Service Communication

> **What:** Allow Specific Service-to-Service Communication.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
# Allow ingress gateway to call productpage
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-ingress-to-productpage
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: productpage
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/istio-system/sa/istio-ingressgateway-service-account"]
---
# Allow productpage to call reviews and details
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-productpage-services
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: reviews
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/bookinfo/sa/bookinfo-productpage"]
---
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-productpage-details
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: details
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/bookinfo/sa/bookinfo-productpage"]
---
# Allow reviews to call ratings
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-reviews-ratings
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: ratings
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/bookinfo/sa/bookinfo-reviews"]
EOF

# Test access (should now SUCCEED)
curl -s http://$GATEWAY_URL/productpage | grep -o "<title>.*</title>"
```

#### Step 11: HTTP Method-Based Authorization

> **What:** HTTP Method-Based Authorization.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: ratings-method-policy
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: ratings
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/bookinfo/sa/bookinfo-reviews"]
    to:
    - operation:
        methods: ["GET"]  # Only allow GET
---
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: ratings-deny-post
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: ratings
  action: DENY
  rules:
  - to:
    - operation:
        methods: ["POST", "PUT", "DELETE"]
EOF
```

#### Step 12: Path-Based Authorization

> **What:** Path-Based Authorization.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: reviews-path-policy
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: reviews
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/bookinfo/sa/bookinfo-productpage"]
    to:
    - operation:
        paths: ["/reviews/*"]
        methods: ["GET"]
EOF
```

### Part 5: JWT Authentication (20 minutes)

#### Step 13: Configure JWT Authentication

> **What:** Configure JWT Authentication.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# First, install jwcrypto for JWT generation
kubectl run -n bookinfo jwt-generator --image=python:3.11-slim --command -- sleep infinity
kubectl exec -n bookinfo jwt-generator -- pip install jwcrypto

# Create JWT signing key
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: RequestAuthentication
metadata:
  name: jwt-productpage
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: productpage
  jwtRules:
  - issuer: "testing@secure.istio.io"
    jwksUri: "https://raw.githubusercontent.com/istio/istio/release-1.20/security/tools/jwt/samples/jwks.json"
    audiences:
    - "bookinfo-productpage"
EOF
```

#### Step 14: Require JWT for Access

> **What:** Require JWT for Access.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: require-jwt
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: productpage
  action: ALLOW
  rules:
  - from:
    - source:
        requestPrincipals: ["testing@secure.istio.io/testing@secure.istio.io"]
EOF

# Access without JWT (should FAIL)
curl -s http://$GATEWAY_URL/productpage --max-time 5 || echo "JWT required"
```

#### Step 15: Generate and Use JWT

> **What:** Generate and Use JWT.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
# Download sample JWT
TOKEN=$(curl https://raw.githubusercontent.com/istio/istio/release-1.20/security/tools/jwt/samples/demo.jwt -s)

# Access with JWT (should SUCCEED)
curl -s http://$GATEWAY_URL/productpage -H "Authorization: Bearer $TOKEN" | grep -o "<title>.*</title>"

# Test expired JWT (should FAIL)
EXPIRED_TOKEN=$(curl https://raw.githubusercontent.com/istio/istio/release-1.20/security/tools/jwt/samples/expired.jwt -s)
curl -s http://$GATEWAY_URL/productpage -H "Authorization: Bearer $EXPIRED_TOKEN" --max-time 5 || echo "Expired JWT rejected"
```

### Part 6: Advanced Authorization Patterns (15 minutes)

#### Step 16: IP-Based Authorization

> **What:** IP-Based Authorization.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-specific-ips
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: productpage
  action: ALLOW
  rules:
  - from:
    - source:
        ipBlocks: ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
---
# Deny specific malicious IPs
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: deny-blacklist
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: productpage
  action: DENY
  rules:
  - from:
    - source:
        ipBlocks: ["1.2.3.4/32"]  # Example malicious IP
EOF
```

#### Step 17: Custom Header-Based Authorization

> **What:** Custom Header-Based Authorization.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: admin-access
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: productpage
  action: ALLOW
  rules:
  - when:
    - key: request.headers[x-admin-user]
      values: ["admin"]
    - key: request.headers[x-api-key]
      values: ["secret-api-key-12345"]
EOF

# Test with headers
curl -s http://$GATEWAY_URL/productpage \
  -H "x-admin-user: admin" \
  -H "x-api-key: secret-api-key-12345"
```

#### Step 18: Time-Based Access Control

> **What:** Time-Based Access Control.
> **Why:** This enables mTLS and authorization before you rely on encrypted service-to-service calls.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: business-hours-only
  namespace: bookinfo
spec:
  selector:
    matchLabels:
      app: productpage
  action: ALLOW
  rules:
  - when:
    - key: request.time
      values: ["09:00:00", "17:00:00"]  # 9 AM to 5 PM
EOF
```

## Validation

### Security Checklist

- [ ] Strict mTLS enabled mesh-wide
- [ ] Traffic encrypted (verified with tcpdump)
- [ ] Pods without sidecar cannot access services
- [ ] Authorization deny-all policy active
- [ ] Only authorized service accounts can communicate
- [ ] JWT authentication required for ingress
- [ ] Method-based policies working (GET allowed, POST denied)
- [ ] IP-based policies blocking unauthorized IPs

### Verify Security Posture

```bash
# Check all PeerAuthentication policies
kubectl get peerauthentication -A

# Check all AuthorizationPolicies
kubectl get authorizationpolicy -A

# Analyze configuration
istioctl analyze -n bookinfo

# View security status in dashboard
istioctl dashboard kiali
```

## Common Security Patterns

### 1. Zero-Trust Service Communication

```yaml
# Deny all
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: deny-all
spec:
  {}
---
# Explicit allows only
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-specific
spec:
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/default/sa/service-a"]
```

### 2. Defense in Depth

```yaml
# Layer 1: mTLS encryption
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: strict-mtls
spec:
  mtls:
    mode: STRICT
---
# Layer 2: JWT authentication
apiVersion: security.istio.io/v1beta1
kind: RequestAuthentication
metadata:
  name: jwt-auth
spec:
  jwtRules:
  - issuer: "your-issuer"
---
# Layer 3: RBAC authorization
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: rbac
spec:
  action: ALLOW
  rules:
  - from:
    - source:
        principals: ["cluster.local/ns/team-a/sa/*"]
```

### 3. Gradual mTLS Migration

```yaml
# Step 1: PERMISSIVE mode
spec:
  mtls:
    mode: PERMISSIVE
---
# Step 2: Monitor traffic, ensure all clients support mTLS
# Step 3: Switch to STRICT
spec:
  mtls:
    mode: STRICT
```

## Troubleshooting

### Issue: RBAC access denied

**Diagnosis**:
```bash
# Check authorization policy
kubectl get authorizationpolicy -n bookinfo -o yaml

# View Envoy logs
kubectl logs -n bookinfo <pod> -c istio-proxy | grep RBAC
```

**Solution**: Verify service account principal format: `cluster.local/ns/<namespace>/sa/<service-account>`

### Issue: mTLS handshake failure

**Diagnosis**:
```bash
istioctl proxy-config secret <pod> -n bookinfo
kubectl logs -n bookinfo <pod> -c istio-proxy | grep -i tls
```

**Solution**: Check certificates issued by Citadel, verify PeerAuthentication mode

### Issue: JWT validation failing

**Diagnosis**:
```bash
# Decode JWT
echo $TOKEN | cut -d'.' -f2 | base64 -d | jq

# Check RequestAuthentication
kubectl get requestauthentication -n bookinfo -o yaml
```

**Solution**: Verify issuer matches, audience correct, token not expired

## Cleanup

```bash
# Remove authorization policies
kubectl delete authorizationpolicy -n bookinfo --all

# Remove authentication policies
kubectl delete requestauthentication -n bookinfo --all
kubectl delete peerauthentication -n istio-system default

# Remove test resources
kubectl delete namespace legacy-app
kubectl delete pod -n bookinfo test-pod jwt-generator
```

## Advanced Exercises

### Exercise 1: Multi-Tier Authorization

Implement 3-tier authorization:
- Tier 1: Public (no auth)
- Tier 2: Authenticated users (JWT)
- Tier 3: Admin users (JWT + admin claim)

### Exercise 2: External Authorization

Integrate with external authorization service (OPA):
- Deploy OPA Envoy plugin
- Delegate authorization decisions to OPA
- Implement complex policies

### Exercise 3: Certificate Rotation Testing

Test automatic certificate rotation:
- Force certificate expiration
- Verify automatic renewal
- Ensure zero-downtime rotation

## Key Learnings

1. **mTLS** provides encryption and authentication between services
2. **PeerAuthentication** controls mTLS mode (PERMISSIVE, STRICT, DISABLE)
3. **AuthorizationPolicy** implements fine-grained access control
4. **RequestAuthentication** validates JWTs
5. **Zero-trust** requires explicit allow policies
6. **Service identities** use SPIFFE format
7. **Defense-in-depth** combines multiple security layers

## Related Labs

- Lab 05-02: Traffic Management (routing authenticated users)
- Lab 05-04: Observability (visualize security policies)
- Module 03 Labs: Vault, OPA (complementary security tools)

## References

- [Istio Security Concepts](https://istio.io/latest/docs/concepts/security/)
- [Mutual TLS Deep Dive](https://istio.io/latest/docs/tasks/security/authentication/mtls-migration/)
- [Authorization Policies](https://istio.io/latest/docs/tasks/security/authorization/)
- [JWT Authentication](https://istio.io/latest/docs/tasks/security/authentication/authn-policy/)
- [SPIFFE Specification](https://spiffe.io/docs/latest/spiffe-about/overview/)
