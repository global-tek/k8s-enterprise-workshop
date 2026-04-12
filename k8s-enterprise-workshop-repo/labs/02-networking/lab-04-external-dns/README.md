# Lab 04: External DNS Automation

## Objective
Configure External DNS to automatically create and manage DNS records for Kubernetes Services and Ingresses.

## Duration
75 minutes

## Prerequisites
- Running Kubernetes cluster
- DNS provider account (AWS Route53, Cloudflare, or use CoreDNS for local testing)
- kubectl configured
- Completed Labs 01-03 recommended

## Learning Outcomes
- Deploy External DNS controller
- Configure DNS provider integration  
- Automatic DNS record creation from Services
- Automatic DNS record creation from Ingresses
- Manage DNS lifecycle with Kubernetes resources

## Architecture

```
┌────────────────────────────────────────────┐
│         DNS Provider (Route53/etc)         │
│  app.example.com → 192.168.1.240          │
│  api.example.com → 192.168.1.241          │
└────────────▲───────────────────────────────┘
             │
             │ Creates/Updates/Deletes
             │ DNS Records
             │
┌────────────┴───────────────────────────────┐
│      External DNS Controller Pod           │
│  - Watches Services & Ingresses            │
│  - Compares with DNS provider              │
│  - Reconciles differences                  │
└────────────┬───────────────────────────────┘
             │ Watches
             │
┌────────────▼───────────────────────────────┐
│     Kubernetes API Server                  │
│                                            │
│  Services (type: LoadBalancer)             │
│  Ingresses (with hostname)                 │
└────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Part A: Using CoreDNS (Local Testing)

This section uses CoreDNS for local testing without cloud provider.

### Step 1: Deploy CoreDNS for Testing

> **What:** Deploy CoreDNS for Testing.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
kubectl create namespace external-dns-test

cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: coredns-custom
  namespace: external-dns-test
data:
  Corefile: |
    workshop.local:53 {
        errors
        log
        file /etc/coredns/workshop.local.db workshop.local
        reload 10s
    }
  workshop.local.db: |
    ; workshop.local zone
    \$TTL 60
    @   IN  SOA ns.workshop.local. admin.workshop.local. (
                2024022801 ; serial
                3600       ; refresh
                1800       ; retry
                604800     ; expire
                60 )       ; minimum TTL
        IN  NS  ns.workshop.local.
    ns  IN  A   10.96.0.10
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: coredns-external
  namespace: external-dns-test
spec:
  replicas: 1
  selector:
    matchLabels:
      app: coredns-external
  template:
    metadata:
      labels:
        app: coredns-external
    spec:
      containers:
      - name: coredns
        image: coredns/coredns:1.11.1
        args: ["-conf", "/etc/coredns/Corefile"]
        volumeMounts:
        - name: config
          mountPath: /etc/coredns
        ports:
        - containerPort: 53
          protocol: UDP
        - containerPort: 53
          protocol: TCP
      volumes:
      - name: config
        configMap:
          name: coredns-custom
---
apiVersion: v1
kind: Service
metadata:
  name: coredns-external
  namespace: external-dns-test
spec:
  selector:
    app: coredns-external
  ports:
  - port: 53
    protocol: UDP
    targetPort: 53
  - port: 53
    protocol: TCP
    targetPort: 53
EOF
```

### Step 2: Install External DNS (CoreDNS Provider)

> **What:** Install External DNS (CoreDNS Provider).
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ServiceAccount
metadata:
  name: external-dns
  namespace: external-dns-test
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: external-dns
rules:
- apiGroups: [""]
  resources: ["services","endpoints","pods"]
  verbs: ["get","watch","list"]
- apiGroups: ["extensions","networking.k8s.io"]
  resources: ["ingresses"]
  verbs: ["get","watch","list"]
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: external-dns-viewer
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: external-dns
subjects:
- kind: ServiceAccount
  name: external-dns
  namespace: external-dns-test
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: external-dns
  namespace: external-dns-test
spec:
  replicas: 1
  selector:
    matchLabels:
      app: external-dns
  template:
    metadata:
      labels:
        app: external-dns
    spec:
      serviceAccountName: external-dns
      containers:
      - name: external-dns
        image: registry.k8s.io/external-dns/external-dns:v0.14.0
        args:
        - --source=service
        - --source=ingress
        - --domain-filter=workshop.local
        - --provider=coredns
        - --coredns-prefix=/etc/coredns
        - --log-level=debug
        volumeMounts:
        - name: coredns-config
          mountPath: /etc/coredns
      volumes:
      - name: coredns-config
        configMap:
          name: coredns-custom
EOF
```

### Step 3: Create Test Service with DNS Annotation

> **What:** Create Test Service with DNS Annotation.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: webapp
  namespace: external-dns-test
spec:
  replicas: 2
  selector:
    matchLabels:
      app: webapp
  template:
    metadata:
      labels:
        app: webapp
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
  name: webapp
  namespace: external-dns-test
  annotations:
    external-dns.alpha.kubernetes.io/hostname: webapp.workshop.local
spec:
  type: LoadBalancer  # Requires MetalLB from Lab 03
  selector:
    app: webapp
  ports:
  - port: 80
    targetPort: 80
EOF
```

### Step 4: Verify DNS Record Creation

> **What:** Verify DNS Record Creation.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
# Watch External DNS logs
kubectl logs -n external-dns-test -l app=external-dns -f
```

Look for log entries showing DNS record creation.

**Check if record exists:**
```bash
kubectl exec -n external-dns-test -it $(kubectl get pod -n external-dns-test -l app=coredns-external -o jsonpath='{.items[0].metadata.name}') -- cat /etc/coredns/workshop.local.db
```

You should see an A record for `webapp.workshop.local`!

### Step 5: Test DNS Resolution

> **What:** Test DNS Resolution.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


Update your local DNS or use dig:

```bash
# Get CoreDNS service IP
COREDNS_IP=$(kubectl get svc coredns-external -n external-dns-test -o jsonpath='{.spec.clusterIP}')

# Query using kubectl exec
kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup webapp.workshop.local $COREDNS_IP
```

### Step 6: Create Ingress with Automatic DNS

> **What:** Create Ingress with Automatic DNS.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: webapp-ingress
  namespace: external-dns-test
  annotations:
    kubernetes.io/ingress.class: nginx
spec:
  rules:
  - host: ingress.workshop.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: webapp
            port:
              number: 80
EOF
```

**Verify DNS record:**
```bash
kubectl logs -n external-dns-test -l app=external-dns --tail=30
```

### Part B: Cloud Provider (AWS Route53 Example)

For production use with AWS:

### Step 7: Configure AWS Credentials

> **What:** Configure AWS Credentials.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
# Create AWS credentials secret
kubectl create secret generic external-dns-aws \
  --from-literal=aws-access-key-id=YOUR_ACCESS_KEY \
  --from-literal=aws-secret-access-key=YOUR_SECRET_KEY \
  -n external-dns-test
```

### Step 8: Deploy External DNS for AWS Route53

> **What:** Deploy External DNS for AWS Route53.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: external-dns-aws
  namespace: external-dns-test
spec:
  replicas: 1
  selector:
    matchLabels:
      app: external-dns-aws
  template:
    metadata:
      labels:
        app: external-dns-aws
    spec:
      serviceAccountName: external-dns
      containers:
      - name: external-dns
        image: registry.k8s.io/external-dns/external-dns:v0.14.0
        args:
        - --source=service
        - --source=ingress
        - --domain-filter=example.com  # Your domain
        - --provider=aws
        - --aws-zone-type=public
        - --registry=txt
        - --txt-owner-id=k8s-cluster-01
        - --log-level=info
        env:
        - name: AWS_ACCESS_KEY_ID
          valueFrom:
            secretKeyRef:
              name: external-dns-aws
              key: aws-access-key-id
        - name: AWS_SECRET_ACCESS_KEY
          valueFrom:
            secretKeyRef:
              name: external-dns-aws
              key: aws-secret-access-key
        - name: AWS_REGION
          value: us-east-1
EOF
```

### Step 9: Create Service with Real Domain

> **What:** Create Service with Real Domain.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: production-app
  namespace: external-dns-test
  annotations:
    external-dns.alpha.kubernetes.io/hostname: app.example.com
    external-dns.alpha.kubernetes.io/ttl: "300"
spec:
  type: LoadBalancer
  selector:
    app: webapp
  ports:
  - port: 80
    targetPort: 80
EOF
```

External DNS will create an A record in Route53 pointing to the LoadBalancer IP!

### Step 10: Advanced Annotations

> **What:** Advanced Annotations.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: multi-domain
  namespace: external-dns-test
  annotations:
    external-dns.alpha.kubernetes.io/hostname: app1.example.com,app2.example.com
    external-dns.alpha.kubernetes.io/ttl: "60"
    external-dns.alpha.kubernetes.io/alias: "true"  # Use ALIAS records (AWS)
spec:
  type: LoadBalancer
  selector:
    app: webapp
  ports:
  - port: 80
EOF
```

### Step 11: Monitor and Verify

> **What:** Monitor and Verify.
> **Why:** This automates DNS record management before you publish Services and Ingresses through hostnames.


```bash
# Check External DNS events
kubectl get events -n external-dns-test --sort-by='.lastTimestamp'

# View managed DNS records
kubectl logs -n external-dns-test -l app=external-dns --tail=50

# For AWS, check Route53 console or use AWS CLI
aws route53 list-resource-record-sets --hosted-zone-id YOUR_ZONE_ID | grep app.example.com
```

## Verification Checklist

- [ ] External DNS pod running
- [ ] ServiceAccount and RBAC configured
- [ ] DNS records created for LoadBalancer Services
- [ ] DNS records created for Ingresses
- [ ] DNS resolution working
- [ ] TTL values applied correctly
- [ ] Multiple hostnames supported
- [ ] Records deleted when resources removed

## Troubleshooting

**No DNS records created:**
- Check logs: `kubectl logs -n external-dns-test -l app=external-dns`
- Verify RBAC: `kubectl auth can-i list services --as=system:serviceaccount:external-dns-test:external-dns`
- Ensure annotations correct
- Check domain filter matches

**Permission errors (AWS):**
- Verify IAM policy includes Route53 permissions
- Check credentials secret exists
- Ensure hosted zone accessible

**Wrong IP in DNS:**
- Wait for LoadBalancer IP assignment
- Check service status: `kubectl get svc -n external-dns-test`
- Verify dns-controller sees correct IP in logs

**Records not updating:**
- Check TXT registry records (external-dns uses these for ownership)
- Verify txt-owner-id is consistent
- Review provider rate limits

## Cleanup

```bash
kubectl delete namespace external-dns-test
```

DNS records will be automatically cleaned up!

## Key Takeaways

1. **External DNS automates** DNS record lifecycle
2. **Annotations control** DNS behavior (hostname, TTL, etc)
3. **Multiple providers** supported (AWS, GCP, Azure, Cloudflare, etc)
4. **TXT records** track ownership
5. **Watches Services and Ingresses** for DNS needs
6. **Automatic cleanup** when resources deleted
7. **Domain filtering** limits scope of management

## Next Steps

- **[Lab 05: K8GB Multi-Cluster](../lab-05-k8gb/)** - Global load balancing
- Configure cert-manager with DNS validation
- Implement split-horizon DNS

## Additional Resources

- [External DNS Documentation](https://github.com/kubernetes-sigs/external-dns)
- [Provider Specific Setup](https://github.com/kubernetes-sigs/external-dns#supported-providers)
- [Annotations Reference](https://github.com/kubernetes-sigs/external-dns/blob/master/docs/annotations.md)
