# Lab 01: Istio Installation & Configuration

## Objective
Install and configure Istio service mesh on Kubernetes, understand Istio architecture, deploy the demo application Bookinfo, and explore core service mesh components.

## Duration
90 minutes

## Prerequisites
- Kubernetes cluster (1.24+) with 16GB+ RAM
- kubectl installed
- Helm installed
- curl or similar HTTP client
- Understanding of microservices architecture

## Learning Outcomes
- Understand Istio architecture and components
- Install Istio using istioctl and Helm
- Configure Istio profiles (demo, production)
- Deploy sidecars automatically and manually
- Use Istio CLI for troubleshooting
- Understand data plane (Envoy) vs control plane (istiod)
- Configure mesh-wide settings

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                     Control Plane                             │
│                                                               │
│  ┌────────────────────────────────────────────────────┐     │
│  │              istiod                                 │     │
│  │  - Pilot: Service discovery & config               │     │
│  │  - Citadel: Certificate management                 │     │
│  │  - Galley: Configuration validation                │     │
│  └────────────────┬───────────────────────────────────┘     │
└───────────────────┼───────────────────────────────────────────┘
                    │
                    │ xDS API (config push)
                    │
┌───────────────────▼───────────────────────────────────────────┐
│                     Data Plane                                │
│                                                               │
│  ┌─────────────────────────────────────────────────────┐    │
│  │  Pod with Sidecar                                    │    │
│  │  ┌───────────┐           ┌──────────────┐          │    │
│  │  │   App     │◄─────────►│ Envoy Proxy  │          │    │
│  │  │ Container │  localhost │  (Sidecar)   │          │    │
│  │  └───────────┘           └──────┬───────┘          │    │
│  │                                 │                    │    │
│  └─────────────────────────────────┼────────────────────┘    │
│                                    │                          │
│                                    │ mTLS                     │
│                                    │                          │
│  ┌─────────────────────────────────▼────────────────────┐   │
│  │  Pod with Sidecar                                     │   │
│  │  ┌──────────────┐       ┌───────────┐               │   │
│  │  │ Envoy Proxy  │──────►│   App     │               │   │
│  │  │  (Sidecar)   │       │ Container │               │   │
│  │  └──────────────┘       └───────────┘               │   │
│  └───────────────────────────────────────────────────────┘   │
└──────────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Download and Install istioctl

> **What:** Download and Install istioctl.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Download Istio
export ISTIO_VERSION=1.20.1
curl -L https://istio.io/downloadIstio | ISTIO_VERSION=$ISTIO_VERSION sh -

# Move to Istio directory
cd istio-$ISTIO_VERSION

# Add istioctl to PATH
export PATH=$PWD/bin:$PATH

# Verify installation
istioctl version
```

Expected output:
```
client version: 1.20.1
```

### Step 2: Pre-Installation Verification

> **What:** Pre-Installation Verification.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Check cluster compatibility
istioctl experimental precheck

# Should show:
# ✔ No issues found when checking the cluster...
```

### Step 3: Install Istio (Demo Profile)

> **What:** Install Istio (Demo Profile).
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Install with demo profile (for learning/testing)
istioctl install --set profile=demo -y

# Wait for installation
kubectl wait --for=condition=available --timeout=600s \
  deployment/istiod -n istio-system
```

**Istio Profiles:**
- `default`: Production-ready, minimal resources
- `demo`: All features enabled, good for learning
- `minimal`: Only core components
- `production`: High-availability setup
- `preview`: Experimental features

### Step 4: Verify Installation

> **What:** Verify Installation.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Check istio-system namespace
kubectl get pods -n istio-system

# Expected components:
# - istiod-xxxxx (control plane)
# - istio-ingressgateway-xxxxx (ingress)
# - istio-egressgateway-xxxxx (egress)

# Verify services
kubectl get svc -n istio-system

# Check Istio configuration
kubectl get  configmap istio -n istio-system -o yaml
```

### Step 5: Enable Automatic Sidecar Injection

> **What:** Enable Automatic Sidecar Injection.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Label namespace for automatic injection
kubectl create namespace bookinfo
kubectl label namespace bookinfo istio-injection=enabled

# Verify label
kubectl get namespace bookinfo --show-labels
```

### Step 6: Deploy Bookinfo Sample Application

> **What:** Deploy Bookinfo Sample Application.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Deploy Bookinfo microservices
kubectl apply -f samples/bookinfo/platform/kube/bookinfo.yaml -n bookinfo

# Wait for pods
kubectl wait --for=condition=ready pod --all -n bookinfo --timeout=300s

# Verify pods have 2 containers (app + envoy sidecar)
kubectl get pods -n bookinfo
```

Expected output - note the `2/2` (app + sidecar):
```
NAME                              READY   STATUS
productpage-v1-xxxxx              2/2     Running
details-v1-xxxxx                  2/2     Running
reviews-v1-xxxxx                  2/2     Running
reviews-v2-xxxxx                  2/2     Running
reviews-v3-xxxxx                  2/2     Running
ratings-v1-xxxxx                  2/2     Running
```

### Step 7: Verify Sidecar Injection

> **What:** Verify Sidecar Injection.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Inspect pod to see sidecar container
kubectl get pod -n bookinfo $(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}') -o jsonpath='{.spec.containers[*].name}'

# Expected: productpage istio-proxy

# View sidecar configuration
kubectl describe pod -n bookinfo -l app=productpage | grep -A 10 "istio-proxy"
```

### Step 8: Create Ingress Gateway

> **What:** Create Ingress Gateway.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Apply Istio Gateway and VirtualService
kubectl apply -f samples/bookinfo/networking/bookinfo-gateway.yaml -n bookinfo

# Verify resources created
kubectl get gateway -n bookinfo
kubectl get virtualservice -n bookinfo
```

### Step 9: Access Bookinfo Application

> **What:** Access Bookinfo Application.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Get ingress gateway external IP
export INGRESS_HOST=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# If using Minikube/KinD (no LoadBalancer)
export INGRESS_HOST=$(kubectl get pod -n istio-system -l app=istio-ingressgateway -o jsonpath='{.status.hostIP}')
export INGRESS_PORT=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.spec.ports[?(@.name=="http2")].nodePort}')

# Or port-forward
kubectl port-forward -n istio-system svc/istio-ingressgateway 8080:80 &

# Access application
export GATEWAY_URL=localhost:8080
curl -s http://${GATEWAY_URL}/productpage | grep -o "<title>.*</title>"

# Expected: <title>Simple Bookstore App</title>
```

Open browser to `http:///productpage` or `http://localhost:8080/productpage`

### Step 10: Generate Traffic

> **What:** Generate Traffic.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Generate continuous traffic for observability
for i in {1..100}; do
  curl -s -o /dev/null http://${GATEWAY_URL}/productpage
  sleep 0.5
done
```

### Step 11: Install Istio Addons (Observability Tools)

> **What:** Install Istio Addons (Observability Tools).
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Install Kiali, Prometheus, Grafana, Jaeger
kubectl apply -f samples/addons/

# Wait for deployments
kubectl wait --for=condition=available --timeout=300s \
  deployment/kiali -n istio-system

# Verify addons
kubectl get pods -n istio-system | grep -E "kiali|prometheus|grafana|jaeger"
```

### Step 12: Access Kiali Dashboard

> **What:** Access Kiali Dashboard.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Port-forward to Kiali
kubectl port-forward -n istio-system svc/kiali 20001:20001 &

# Open browser
echo "Kiali dashboard: http://localhost:20001"
```

In Kiali:
1. Go to **Graph** → Select `bookinfo` namespace
2. Display options: Enable "Traffic Animation", "Security", "Response Time"
3. View service topology and traffic flow
4. See mTLS status (lock icon)

### Step 13: Access Grafana Dashboards

> **What:** Access Grafana Dashboards.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Port-forward to Grafana
kubectl port-forward -n istio-system svc/grafana 3000:3000 &

echo "Grafana: http://localhost:3000"
```

Explore dashboards:
- **Istio Mesh Dashboard**: Overall mesh metrics
- **Istio Service Dashboard**: Per-service metrics
- **Istio Workload Dashboard**: Per-workload metrics

### Step 14: Use istioctl for Troubleshooting

> **What:** Use istioctl for Troubleshooting.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Analyze mesh for issues
istioctl analyze -n bookinfo

# Verify proxy-status
istioctl proxy-status

# Get proxy configuration for specific pod
PRODUCTPAGE_POD=$(kubectl get pod -n bookinfo -l app=productpage -o jsonpath='{.items[0].metadata.name}')
istioctl proxy-config clusters $PRODUCTPAGE_POD -n bookinfo

# View listeners
istioctl proxy-config listeners $PRODUCTPAGE_POD -n bookinfo

# View routes
istioctl proxy-config routes $PRODUCTPAGE_POD -n bookinfo

# View endpoints
istioctl proxy-config endpoints $PRODUCTPAGE_POD -n bookinfo
```

### Step 15: Configure Mesh-Wide Settings

> **What:** Configure Mesh-Wide Settings.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# View default mesh config
kubectl get configmap istio -n istio-system -o yaml

# Update mesh config (example: change access logging)
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: istio
  namespace: istio-system
data:
  mesh: |-
    accessLogFile: /dev/stdout
    defaultConfig:
      discoveryAddress: istiod.istio-system.svc:15012
      proxyMetadata: {}
      tracing:
        zipkin:
          address: jaeger-collector.istio-system:9411
    enablePrometheusMerge: true
    rootNamespace: istio-system
    trustDomain: cluster.local
EOF

# Restart pods to pick up new config
kubectl rollout restart deployment -n bookinfo
```

### Step 16: Manual Sidecar Injection

> **What:** Manual Sidecar Injection.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


For namespaces without automatic injection:

```bash
# Create namespace without injection label
kubectl create namespace manual-inject

# Manually inject sidecar
kubectl apply -f <(istioctl kube-inject -f samples/bookinfo/platform/kube/bookinfo.yaml) -n manual-inject

# Or inject from stdin
cat samples/bookinfo/platform/kube/bookinfo.yaml | istioctl kube-inject -f - | kubectl apply -n manual-inject -f -
```

### Step 17: Upgrade Istio (Canary Method)

> **What:** Upgrade Istio (Canary Method).
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Install new version alongside existing
istioctl install --set profile=demo --set revision=1-20-2 -y

# The new control plane runs in parallel
kubectl get pods -n istio-system

# Migrate namespace to new revision
kubectl label namespace bookinfo istio-injection=enabled istio.io/rev=1-20-2 --overwrite

# Restart deployments to use new sidecar
kubectl rollout restart deployment -n bookinfo

# Verify migration
kubectl get pods -n bookinfo -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.metadata.annotations.sidecar\.istio\.io/status}{"\n"}{end}'

# Remove old version after validation
istioctl uninstall --revision=1-20-1 -y
```

### Step 18: Configure Resource Limits

> **What:** Configure Resource Limits.
> **Why:** This sets up the Istio control plane and sidecars before you route traffic through the mesh.


```bash
# Set resource limits for sidecars
kubectl apply -f - <<EOF
apiVersion: install.istio.io/v1alpha1
kind: IstioOperator
metadata:
  name: istio-control-plane
  namespace: istio-system
spec:
  profile: demo
  values:
    global:
      proxy:
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 2000m
            memory: 1024Mi
EOF
```

## Verification Checklist

- [ ] istioctl installed and in PATH
- [ ] Istio installed in istio-system namespace
- [ ] istiod pod running
- [ ] Ingress and egress gateways deployed
- [ ] Bookinfo application accessible via gateway
- [ ] All Bookinfo pods have sidecars (2/2 containers)
- [ ] Kiali showing service graph
- [ ] Grafana dashboards displaying metrics
- [ ] istioctl analyze shows no issues
- [ ] Access logs visible in  sidecar containers

## Troubleshooting

**istiod pod not starting:**
- Check resource limits: `kubectl describe pod -n istio-system -l app=istiod`
- View logs: `kubectl logs -n istio-system -l app=istiod`
- Verify CRDs: `kubectl get crd | grep istio`

**Sidecars not injected:**
- Verify namespace label: `kubectl get namespace <ns> --show-labels`
- Check webhook: `kubectl get mutatingwebhookconfiguration istio-sidecar-injector -o yaml`
- View webhook logs: `kubectl logs -n istio-system -l app=sidecar-injector`
- Ensure pods created AFTER labeling namespace

**Gateway not working:**
- Test gateway service: `kubectl get svc -n istio-system istio-ingressgateway`
- Check gateway config: `kubectl get gateway -n bookinfo -o yaml`
- Verify VirtualService: `kubectl get virtualservice -n bookinfo -o yaml`
- View gateway logs: `kubectl logs -n istio-system -l app=istio-ingressgateway`

**istioctl analyze reports issues:**
- Read error messages carefully
- Common: Gateway/VirtualService host mismatches
- Fix configuration and re-run `istioctl analyze`

## Cleanup

```bash
# Delete Bookinfo
kubectl delete -f samples/bookinfo/platform/kube/bookinfo.yaml -n bookinfo
kubectl delete -f samples/bookinfo/networking/bookinfo-gateway.yaml -n bookinfo
kubectl delete namespace bookinfo manual-inject

# Delete addons
kubectl delete -f samples/addons/

# Uninstall Istio
istioctl uninstall --purge -y

# Delete namespace
kubectl delete namespace istio-system

# Stop port-forwards
pkill -f "kubectl port-forward"
```

## Key Takeaways

1. **Istio** provides traffic management, security, and observability for microservices
2. **Sidecar pattern** injects Envoy proxy alongside application containers
3. **Control plane (istiod)** manages configuration and certificates
4. **Data plane (Envoy)** handles all traffic between services
5. **Automatic injection** simplifies deployment with namespace labels
6. **istioctl** CLI essential for installation and troubleshooting
7. **Observability addons** (Kiali, Grafana, Jaeger) provide visibility
8. **Canary upgrades** enable zero-downtime Istio updates
9. **Gateway API** controls ingress/egress traffic
10. **Service mesh** adds capabilities without code changes

## Istio Components

- **istiod**: Unified control plane (Pilot + Citadel + Galley)
- **Envoy**: High-performance proxy (sidecar)
- **Ingress Gateway**: Entry point for external traffic
- **Egress Gateway**: Controlled exit for outbound traffic
- **istioctl**: CLI for management and debugging

## Next Steps

- **[Lab 02: Traffic Management](../lab-02-traffic-management/)** - Routing, splitting, mirroring
- Enable strict mTLS mesh-wide
- Configure egress for external services
- Implement multi-cluster mesh
- Optimize sidecar resource usage

## Additional Resources

- [Istio Documentation](https://istio.io/latest/docs/)
- [Istio by Example](https://istiobyexample.dev/)
- [Bookinfo Application](https://istio.io/latest/docs/examples/bookinfo/)
- [istioctl Reference](https://istio.io/latest/docs/reference/commands/istioctl/)
- [Istio Performance Best Practices](https://istio.io/latest/docs/ops/best-practices/performance/)
