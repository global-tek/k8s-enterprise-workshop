# Lab 02: NGINX Ingress Controller

## Objective
Deploy and configure NGINX Ingress Controller to route external HTTP/HTTPS traffic to multiple services using host-based and path-based routing.

## Duration
90 minutes

## Prerequisites
- Running Kubernetes cluster
- kubectl configured
- Basic understanding of HTTP/HTTPS
- Completed Lab 01 (CNI) recommended

## Learning Outcomes
- Deploy NGINX Ingress Controller
- Configure host-based routing
- Configure path-based routing
- Implement TLS/SSL termination
- Use ingress annotations for advanced features
- Troubleshoot ingress issues

## Architecture

```
                    ┌─────────────────────┐
                    │   Internet/User     │
                    └──────────┬──────────┘
                               │
                    ┌──────────▼──────────┐
                    │  Ingress Controller │
                    │   (NGINX Pod)       │
                    │   :80 :443          │
                    └──────────┬──────────┘
                               │
          ┌────────────────────┼────────────────────┐
          │                    │                    │
    ┌─────▼─────┐      ┌──────▼──────┐    ┌───────▼──────┐
    │ app.local │      │ api.local   │    │ shop.local   │
    │  Ingress  │      │  Ingress    │    │   Ingress    │
    └─────┬─────┘      └──────┬──────┘    └───────┬──────┘
          │                   │                    │
    ┌─────▼──────┐    ┌──────▼───────┐   ┌────────▼──────┐
    │  Web Svc   │    │   API Svc    │   │   Shop Svc    │
    │  :80       │    │   :8080      │   │   :3000       │
    └────────────┘    └──────────────┘   └───────────────┘
```

## Step-by-Step Instructions

### Step 1: Create a Cluster with Extra Port Mappings

> **What:** Create a Cluster with Extra Port Mappings.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


For KinD, we need to map ports 80 and 443:

```bash
cat <<EOF > kind-ingress-cluster.yaml
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: ingress-workshop
nodes:
- role: control-plane
  kubeadmConfigPatches:
  - |
    kind: InitConfiguration
    nodeRegistration:
      kubeletExtraArgs:
        node-labels: "ingress-ready=true"
  extraPortMappings:
  - containerPort: 80
    hostPort: 80
    protocol: TCP
  - containerPort: 443
    hostPort: 443
    protocol: TCP
- role: worker
- role: worker
EOF

kind create cluster --config kind-ingress-cluster.yaml
```

### Step 2: Install NGINX Ingress Controller

> **What:** Install NGINX Ingress Controller.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


```bash
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
```

**Wait for the controller to be ready:**
```bash
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=120s
```

**Verify installation:**
```bash
kubectl get pods -n ingress-nginx
kubectl get svc -n ingress-nginx
```

### Step 3: Deploy Sample Applications

> **What:** Deploy Sample Applications.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


Create a namespace and deploy multiple apps:

```bash
kubectl create namespace web-apps

# App 1: Simple web server
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: web-apps
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: nginx
        image: nginxdemos/hello
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: web-service
  namespace: web-apps
spec:
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
EOF

# App 2: API server
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-app
  namespace: web-apps
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: api
        image: hashicorp/http-echo
        args:
        - "-text=API Version 1.0"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: api-service
  namespace: web-apps
spec:
  selector:
    app: api
  ports:
  - port: 8080
    targetPort: 8080
EOF

# App 3: Another service
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop-app
  namespace: web-apps
spec:
  replicas: 2
  selector:
    matchLabels:
      app: shop
  template:
    metadata:
      labels:
        app: shop
    spec:
      containers:
      - name: shop
        image: hashicorp/http-echo
        args:
        - "-text=Welcome to the Shop"
        - "-listen=:3000"
        ports:
        - containerPort: 3000
---
apiVersion: v1
kind: Service
metadata:
  name: shop-service
  namespace: web-apps
spec:
  selector:
    app: shop
  ports:
  - port: 3000
    targetPort: 3000
EOF
```

**Verify all pods are running:**
```bash
kubectl get pods -n web-apps
kubectl get svc -n web-apps
```

### Step 4: Create Basic Ingress (Host-Based Routing)

> **What:** Create Basic Ingress (Host-Based Routing).
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web-ingress
  namespace: web-apps
spec:
  ingressClassName: nginx
  rules:
  - host: app.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web-service
            port:
              number: 80
  - host: api.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: api-service
            port:
              number: 8080
  - host: shop.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: shop-service
            port:
              number: 3000
EOF
```

**Check ingress status:**
```bash
kubectl get ingress -n web-apps
kubectl describe ingress web-ingress -n web-apps
```

### Step 5: Test Host-Based Routing

> **What:** Test Host-Based Routing.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


Add entries to /etc/hosts (or use curl with Host header):

```bash
# Option 1: Edit /etc/hosts
echo "127.0.0.1 app.local api.local shop.local" | sudo tee -a /etc/hosts

# Then test
curl http://app.local
curl http://api.local
curl http://shop.local
```

Or without modifying /etc/hosts:

```bash
# Option 2: Use Host header
curl -H "Host: app.local" http://localhost
curl -H "Host: api.local" http://localhost
curl -H "Host: shop.local" http://localhost
```

✅ Each should return different content based on the host!

### Step 6: Path-Based Routing

> **What:** Path-Based Routing.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


Create a single ingress with multiple paths:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: path-based-ingress
  namespace: web-apps
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: myapp.local
    http:
      paths:
      - path: /web
        pathType: Prefix
        backend:
          service:
            name: web-service
            port:
              number: 80
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: api-service
            port:
              number: 8080
      - path: /shop
        pathType: Prefix
        backend:
          service:
            name: shop-service
            port:
              number: 3000
EOF
```

**Test path-based routing:**
```bash
echo "127.0.0.1 myapp.local" | sudo tee -a /etc/hosts

curl http://myapp.local/web
curl http://myapp.local/api
curl http://myapp.local/shop
```

### Step 7: Implement TLS/SSL

> **What:** Implement TLS/SSL.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


Create a self-signed certificate:

```bash
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout tls.key \
  -out tls.crt \
  -subj "/CN=secure.local/O=workshop"
```

Create a TLS secret:

```bash
kubectl create secret tls secure-tls \
  --cert=tls.crt \
  --key=tls.key \
  -n web-apps
```

Create HTTPS ingress:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: secure-ingress
  namespace: web-apps
  annotations:
    nginx.ingress.kubernetes.io/force-ssl-redirect: "true"
    nginx.ingress.kubernetes.io/ssl-protocols: "TLSv1.2 TLSv1.3"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - secure.local
    secretName: secure-tls
  rules:
  - host: secure.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web-service
            port:
              number: 80
EOF
```

**Test HTTPS:**
```bash
echo "127.0.0.1 secure.local" | sudo tee -a /etc/hosts

# HTTP should redirect to HTTPS
curl -v http://secure.local

# HTTPS (use -k to ignore self-signed cert)
curl -k https://secure.local
```

### Step 8: Advanced Annotations

> **What:** Advanced Annotations.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


Rate limiting, authentication, and more:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: advanced-ingress
  namespace: web-apps
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
    nginx.ingress.kubernetes.io/rate-limit: "100"
    nginx.ingress.kubernetes.io/limit-rps: "10"
    nginx.ingress.kubernetes.io/limit-connections: "5"
    nginx.ingress.kubernetes.io/proxy-body-size: "10m"
    nginx.ingress.kubernetes.io/proxy-connect-timeout: "60"
    nginx.ingress.kubernetes.io/proxy-send-timeout: "60"
    nginx.ingress.kubernetes.io/proxy-read-timeout: "60"
    nginx.ingress.kubernetes.io/enable-cors: "true"
    nginx.ingress.kubernetes.io/cors-allow-origin: "*"
    nginx.ingress.kubernetes.io/cors-allow-methods: "GET, POST, PUT, DELETE, OPTIONS"
spec:
  ingressClassName: nginx
  rules:
  - host: advanced.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: api-service
            port:
              number: 8080
EOF
```

### Step 9: Canary Deployments

> **What:** Canary Deployments.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


Deploy a v2 of the API:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-app-v2
  namespace: web-apps
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
      version: v2
  template:
    metadata:
      labels:
        app: api
        version: v2
    spec:
      containers:
      - name: api
        image: hashicorp/http-echo
        args:
        - "-text=API Version 2.0 - NEW FEATURES!"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: api-service-v2
  namespace: web-apps
spec:
  selector:
    app: api
    version: v2
  ports:
  - port: 8080
    targetPort: 8080
EOF
```

Create canary ingress (10% traffic to v2):

```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: api-canary
  namespace: web-apps
  annotations:
    nginx.ingress.kubernetes.io/canary: "true"
    nginx.ingress.kubernetes.io/canary-weight: "10"
spec:
  ingressClassName: nginx
  rules:
  - host: api.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: api-service-v2
            port:
              number: 8080
EOF
```

**Test canary - run multiple times:**
```bash
for i in {1..20}; do
  curl -s -H "Host: api.local" http://localhost
done
```

You should see ~10% responses from v2!

### Step 10: Monitoring and Debugging

> **What:** Monitoring and Debugging.
> **Why:** This sets up external HTTP entry points so the later routing examples have a stable ingress layer.


**Check ingress controller logs:**
```bash
kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller --tail=50 -f
```

**Debug a specific ingress:**
```bash
kubectl describe ingress web-ingress -n web-apps
```

**Check NGINX config:**
```bash
kubectl exec -n ingress-nginx -it $(kubectl get pods -n ingress-nginx -l app.kubernetes.io/component=controller -o jsonpath='{.items[0].metadata.name}') -- cat /etc/nginx/nginx.conf | less
```

**View ingress controller metrics:**
```bash
kubectl port-forward -n ingress-nginx svc/ingress-nginx-controller-metrics 10254:10254
# Then visit http://localhost:10254/metrics
```

## Verification Checklist

- [ ] NGINX Ingress Controller running
- [ ] Host-based routing works for 3 different hosts
- [ ] Path-based routing works on single host
- [ ] TLS termination working (HTTP redirects to HTTPS)
- [ ] Rate limiting annotations effective
- [ ] Canary deployment splitting traffic
- [ ] Can view NGINX configuration
- [ ] Logs showing ingress requests

## Troubleshooting

**Ingress has no ADDRESS:**
- Check controller: `kubectl get pods -n ingress-nginx`
- For KinD, ensure port mappings are correct
- Wait up to 2 minutes for LoadBalancer provisioning

**404 Not Found:**
- Verify service exists: `kubectl get svc -n web-apps`
- Check paths match exactly (case-sensitive)
- Ensure ingressClassName is set to `nginx`

**TLS not working:**
- Verify secret exists: `kubectl get secret secure-tls -n web-apps`
- Check cert/key format
- Review ingress logs for TLS errors

**Canary not routing:**
- Ensure base ingress exists first
- Check canary annotations on correct ingress
- Verify weights add up correctly

## Cleanup

```bash
kubectl delete namespace web-apps
# Keep cluster for next lab or:
kind delete cluster --name ingress-workshop
```

## Key Takeaways

1. **IngressController** is the actual implementation (NGINX pod)
2. **Ingress resources** define routing rules
3. **Host-based routing** uses domain names
4. **Path-based routing** uses URL paths
5. **Annotations** enable advanced NGINX features
6. **TLS secrets** provide SSL certificates
7. **Canary deployments** enable gradual rollouts
8. **ingressClassName** links Ingress to controller

## Next Steps

- **[Lab 03: MetalLB](../lab-03-metallb/)** - Load balancer for bare metal
- Explore cert-manager for automatic TLS
- Study OAuth2 proxy for authentication

## Additional Resources

- [NGINX Ingress Documentation](https://kubernetes.github.io/ingress-nginx/)
- [Ingress Annotations](https://kubernetes.github.io/ingress-nginx/user-guide/nginx-configuration/annotations/)
- [TLS/HTTPS Configuration](https://kubernetes.github.io/ingress-nginx/user-guide/tls/)
