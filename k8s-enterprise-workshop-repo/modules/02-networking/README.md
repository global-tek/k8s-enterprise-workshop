# Module 02: Networking

## Overview

Master Kubernetes networking from CNI plugins to ingress controllers, service meshes, and global load balancing.

## Learning Objectives

- Understand Kubernetes networking model and CNI
- Implement network policies for zero-trust networking
- Deploy and configure load balancers (MetalLB)
- Manage ingress controllers and traffic routing
- Configure DNS with CoreDNS and External DNS
- Deploy K8GB for multi-cluster global load balancing

## Topics Covered

### 1. Kubernetes Networking Model

#### The CNI (Container Network Interface)
- Pod-to-pod communication without NAT
- Each pod gets its own IP address
- Network plugins: Calico, Cilium, Flannel, Weave

```
┌─────────────────────────────────────────────┐
│             Kubernetes Cluster              │
│                                             │
│  ┌──────────┐         ┌──────────┐         │
│  │  Pod A   │         │  Pod B   │         │
│  │10.244.1.5│◄───────►│10.244.2.8│         │
│  └──────────┘         └──────────┘         │
│       │                     │               │
│  ┌────▼─────┐         ┌────▼─────┐         │
│  │ Node 1   │         │ Node 2   │         │
│  │192.168.1.│         │192.168.1.│         │
│  │    10    │         │    11    │         │
│  └──────────┘         └──────────┘         │
└─────────────────────────────────────────────┘
```

### 2. Network Policies

Zero-trust networking with fine-grained controls:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: api-allow-from-frontend
  namespace: production
spec:
  podSelector:
    matchLabels:
      app: api
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: production
    - podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 8080
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: database
    ports:
    - protocol: TCP
      port: 5432
  - to:  # Allow DNS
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

### 3. Service Types

**ClusterIP**: Internal cluster communication
**NodePort**: Expose on static port on each node  
**LoadBalancer**: Cloud provider load balancer
**ExternalName**: DNS CNAME record

### 4. Ingress Controllers

NGINX Ingress example:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: app-ingress
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - app.example.com
    secretName: app-tls
  rules:
  - host: app.example.com
    http:
      paths:
      - path: /api
        pathType: Prefix
        backend:
          service:
            name: api-service
            port:
              number: 8080
      - path: /
        pathType: Prefix
        backend:
          service:
            name: frontend-service
            port:
              number: 80
```

### 5. MetalLB for Bare Metal

Provides LoadBalancer IPs in non-cloud environments:

```yaml
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: production-pool
  namespace: metallb-system
spec:
  addresses:
  - 192.168.1.240-192.168.1.250
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: production-l2
  namespace: metallb-system
spec:
  ipAddressPools:
  - production-pool
```

### 6. CoreDNS Customization

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: coredns
  namespace: kube-system
data:
  Corefile: |
    .:53 {
        errors
        health {
            lameduck 5s
        }
        ready
        kubernetes cluster.local in-addr.arpa ip6.arpa {
            pods insecure
            fallthrough in-addr.arpa ip6.arpa
            ttl 30
        }
        prometheus :9153
        forward . /etc/resolv.conf {
            max_concurrent 1000
        }
        cache 30
        loop
        reload
        loadbalance
    }
    
    example.com:53 {
        forward . 8.8.8.8 8.8.4.4
        cache 30
    }
```

### 7. External DNS

Automatically create DNS records for Services and Ingresses:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: external-dns
  namespace: kube-system
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: external-dns
  namespace: kube-system
spec:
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
        image: k8s.gcr.io/external-dns/external-dns:v0.13.5
        args:
        - --source=service
        - --source=ingress
        - --domain-filter=example.com
        - --provider=aws  # or cloudflare, google, etc.
        - --registry=txt
        - --txt-owner-id=k8s-cluster-01
```

### 8. K8GB - Global Load Balancing

Multi-cluster global server load balancing:

```yaml
apiVersion: k8gb.absa.oss/v1beta1
kind: Gslb
metadata:
  name: app-gslb
  namespace: production
spec:
  ingress:
    ingressClassName: nginx
    rules:
    - host: app.example.com
      http:
        paths:
        - path: /
          backend:
            service:
              name: app-service
              port:
                number: 80
  strategy:
    type: roundRobin  # or failover, geoip
    primaryGeoTag: us-east
    splitBrainThresholdSeconds: 300
```

## Labs

1. **[Lab 01: CNI and Network Policies](../../labs/02-networking/lab-01-cni)** - Deploy Calico and implement policies
2. **[Lab 02: Ingress Controller](../../labs/02-networking/lab-02-ingress)** - Setup NGINX ingress
3. **[Lab 03: MetalLB](../../labs/02-networking/lab-03-metallb)** - Configure load balancer
4. **[Lab 04: External DNS](../../labs/02-networking/lab-04-external-dns)** - Automate DNS management
5. **[Lab 05: K8GB](../../labs/02-networking/lab-05-k8gb)** - Multi-cluster load balancing

## Projects

1. **[Zero-Trust Network](../../projects/02-networking/project-01-zero-trust)** - Implement complete network segmentation
2. **[Multi-Cluster Service Discovery](../../projects/02-networking/project-02-multi-cluster)** - Cross-cluster networking
3. **[Global Traffic Distribution](../../projects/02-networking/project-03-global-lb)** - K8GB with failover

## Best Practices

- **Default deny all traffic** then explicitly allow
- **Segment by namespace** and use labels
- **Monitor network flows** with tools like Hubble
- **Use service mesh** for advanced traffic management
- **Implement health checks** for all services
- **Use TLS everywhere** possible

## Tools

- **Calico**: Network policies and observability
- **Cilium**: eBPF-based networking
- **NGINX Ingress**: Production-grade ingress
- **Traefik**: Cloud-native ingress controller
- **MetalLB**: Load balancer for bare metal
- **External DNS**: Automated DNS management
- **K8GB**: Global load balancing

## Assessment

1. Explain the Kubernetes networking model
2. How do network policies differ from firewall rules?
3. When would you use NodePort vs LoadBalancer?
4. What is the role of CoreDNS in a cluster?
5. How does K8GB achieve global load balancing?

## Next Steps

Proceed to **[Module 03: Security](../03-security/README.md)** to secure your network and cluster.

---

**Networking is the foundation of distributed systems.**
