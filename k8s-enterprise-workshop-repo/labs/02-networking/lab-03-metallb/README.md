# Lab 03: MetalLB Load Balancer

## Objective
Deploy MetalLB to provide LoadBalancer-type Services in bare-metal and on-premises Kubernetes clusters.

## Duration
60 minutes

## Prerequisites
- Running Kubernetes cluster
- kubectl configured
- Understanding of Service types
- Completed Labs 01-02 recommended

## Learning Outcomes
- Understand LoadBalancer service limitations
- Deploy Metal LB in Layer 2 mode
- Configure IP address pools
- Create LoadBalancer services
- Test failover and high availability

## Architecture

```
┌─────────────────────────────────────────────────────┐
│              External Network                        │
│              192.168.1.0/24                         │
└────────────────────┬────────────────────────────────┘
                     │
          ┌──────────┼──────────┐
          │   MetalLB Speaker   │ (DaemonSet on all nodes)          │   Announces VIP via │
          │   ARP/NDP (Layer 2) │
          └──────────┬──────────┘
                     │
    ┌────────────────┼────────────────┐
    ▼                ▼                ▼
┌─────────┐     ┌─────────┐     ┌─────────┐
│ Node 1  │     │ Node 2  │     │ Node 3  │
└─────────┘     └─────────┘     └─────────┘
    │                │                │
    └────────────────┼────────────────┘
                     │
              VIP: 192.168.1.240
                     │
              ┌──────▼──────┐
              │  Service    │
              │  Pod Pool   │
              └─────────────┘
```

## Step-by-Step Instructions

### Step 1: Verify Current State

> **What:** Verify Current State.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


Check if you already have LoadBalancer support:

```bash
kubectl create deployment test-lb --image=nginx:alpine
kubectl expose deployment test-lb --port=80 --type=LoadBalancer
kubectl get svc test-lb
```

**Expected**: EXTERNAL-IP shows `<pending>` (no LoadBalancer provider)

```bash
kubectl delete svc test-lb
kubectl delete deployment test-lb
```

### Step 2: Prepare MetalLB Namespace

> **What:** Prepare MetalLB Namespace.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


```bash
kubectl get namespace metallb-system || kubectl create namespace metallb-system
```

### Step 3: Install MetalLB

> **What:** Install MetalLB.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


Using manifest:

```bash
kubectl apply -f https://raw.githubusercontent.com/metallb/metallb/v0.14.3/config/manifests/metallb-native.yaml
```

**Wait for pods to be ready:**
```bash
kubectl wait --namespace metallb-system \
  --for=condition=ready pod \
  --selector=app=metallb \
  --timeout=120s
```

**Verify installation:**
```bash
kubectl get pods -n metallb-system
kubectl get all -n metallb-system
```

Expected pods:
- controller (1 replica)
- speaker (DaemonSet - 1 per node)

### Step 4: Configure IP Address Pool

> **What:** Configure IP Address Pool.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


Determine your network subnet (for KinD, use Docker network):

```bash
# For KinD clusters
docker network inspect kind | grep Subnet
```

Create an IP pool configuration:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: workshop-pool
  namespace: metallb-system
spec:
  addresses:
  - 172.18.255.200-172.18.255.250  # Adjust to your network!
  # For kubeadm/bare-metal: 192.168.1.240-192.168.1.250
EOF
```

**Important**: Ensure these IPs are:
1. In the same subnet as your nodes
2. Not used by DHCP
3. Routable from your machine

### Step 5: Configure L2 Advertisement

> **What:** Configure L2 Advertisement.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: workshop-l2
  namespace: metallb-system
spec:
  ipAddressPools:
  - workshop-pool
EOF
```

**Verify configurations:**
```bash
kubectl get ipaddresspool -n metallb-system
kubectl get l2advertisement -n metallb-system
kubectl describe ipaddresspool workshop-pool -n metallb-system
```

### Step 6: Deploy Test Applications

> **What:** Deploy Test Applications.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


Create test namespace and applications:

```bash
kubectl create namespace loadbalancer-test

# Application 1: Web server
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-app
  namespace: loadbalancer-test
spec:
  replicas: 3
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
  name: web-loadbalancer
  namespace: loadbalancer-test
spec:
  type: LoadBalancer
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
EOF

# Application 2: API server
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api-app
  namespace: loadbalancer-test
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
        - "-text=API LoadBalancer Service"
        - "-listen=:8080"
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: api-loadbalancer
  namespace: loadbalancer-test
spec:
  type: LoadBalancer
  selector:
    app: api
  ports:
  - port: 8080
    targetPort: 8080
EOF
```

### Step 7: Verify LoadBalancer IP Assignment

> **What:** Verify LoadBalancer IP Assignment.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


```bash
kubectl get svc -n loadbalancer-test -w
```

Wait until EXTERNAL-IP shows an actual IP (not `<pending>`):

```
NAME               TYPE           CLUSTER-IP      EXTERNAL-IP       PORT(S)
web-loadbalancer   LoadBalancer   10.96.123.45    172.18.255.200   80:30123/TCP
api-loadbalancer   LoadBalancer   10.96.234.56    172.18.255.201   8080:31456/TCP
```

### Step 8: Test External Access

> **What:** Test External Access.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


```bash
# Get Load Balancer IPs
WEB_LB=$(kubectl get svc web-loadbalancer -n loadbalancer-test -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
API_LB=$(kubectl get svc api-loadbalancer -n loadbalancer-test -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

echo "Web LB: $WEB_LB"
echo "API LB: $API_LB"

# Test connections
curl http://$WEB_LB
curl http://$API_LB:8080
```

✅ **Both should return responses!**

### Step 9: Test Load Distribution

> **What:** Test Load Distribution.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


```bash
# Multiple requests should hit different pods
for i in {1..10}; do
  curl -s http://$WEB_LB | grep "Server address"
done
```

You should see different pod IPs serving requests!

### Step 10: Test High Availability

> **What:** Test High Availability.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


**Check which node is announcing the IP:**

```bash
kubectl logs -n metallb-system -l component=speaker --tail=20 | grep announced
```

**Simulate node failure** (drain a node):

```bash
# Find which node has the speaker announcing the IP
SPEAKER_NODE=$(kubectl get pods -n metallb-system -l component=speaker -o wide | grep speaker | head -1 | awk '{print $7}')

echo "Draining node: $SPEAKER_NODE"
# kubectl drain $SPEAKER_NODE --ignore-daemonsets --delete-emptydir-data

# Watch service still responds
while true; do curl -s http://$WEB_LB | head -1; sleep 1; done
```

Another speaker pod will take over the ARP announcement!

### Step 11: Specific IP Address Assignment

> **What:** Specific IP Address Assignment.
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


Request a specific IP from the pool:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: fixed-ip-service
  namespace: loadbalancer-test
  annotations:
    metallb.universe.tf/loadBalancerIPs: 172.18.255.210
spec:
  type: LoadBalancer
  selector:
    app: web
  ports:
  - port: 8080
    targetPort: 80
EOF
```

**Verify assigned IP:**
```bash
kubectl get svc fixed-ip-service -n loadbalancer-test
```

### Step 12: IP Sharing (Advanced)

> **What:** IP Sharing (Advanced).
> **Why:** This adds LoadBalancer support on bare metal so Services can receive stable external IPs.


Multiple services can share the same IP with different ports:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: shared-ip-http
  namespace: loadbalancer-test
  annotations:
    metallb.universe.tf/allow-shared-ip: "shared-key"
spec:
  type: LoadBalancer
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: shared-ip-https
  namespace: loadbalancer-test
  annotations:
    metallb.universe.tf/allow-shared-ip: "shared-key"
spec:
  type: LoadBalancer
  selector:
    app: web
  ports:
  - port: 443
    targetPort: 80
EOF
```

Both services will get the SAME external IP!

```bash
kubectl get svc -n loadbalancer-test | grep shared
```

## Verification Checklist

- [ ] MetalLB controller and speakers running
- [ ] IPAddressPool created
- [ ] L2Advertisement configured
- [ ] Services receive external IPs
- [ ] External IPs are reachable
- [ ] Load distribution across pods works
- [ ] Specific IP assignment works
- [ ] IP sharing works (same IP, different ports)

## Troubleshooting

**Service stuck in `<pending>`:**
- Check MetalLB pods: `kubectl get pods -n metallb-system`
- Verify IP pool: `kubectl get ipaddresspool -n metallb-system`
- Check speaker logs: `kubectl logs -n metallb-system -l component=speaker`
- Ensure IP range is valid for your network

**Cannot reach external IP:**
- Verify IP is in same subnet as nodes
- Check L2Advertisement: `kubectl get l2advertisement -n metallb-system`
- Ensure no firewall blocking
- For KinD: docker network must allow it

**IPs exhausted:**
- View used IPs: `kubectl get svc --all-namespaces -o wide | grep LoadBalancer`
- Expand IP pool range
- Delete unused LoadBalancer services

## Cleanup

```bash
kubectl delete namespace loadbalancer-test
# MetalLB can stay for other labs
```

## Key Takeaways

1. **MetalLB provides LoadBalancer** for non-cloud environments
2. **Layer 2 mode** uses ARP/NDP (simpler, no BGP needed)
3. **IPAddressPool** defines available IPs
4. **L2Advertisement** announces IPs to network
5. **Speaker DaemonSet** handles ARP responses
6. **Multiple services** can share IPs using annotations
7. **Automatic failover** if speaker node fails

## Next Steps

- **[Lab 04: External DNS](../lab-04-external-dns/)** - Automate DNS records
- Explore MetalLB BGP mode for production
- Integrate with monitoring (Prometheus metrics)

## Additional Resources

- [MetalLB Documentation](https://metallb.universe.tf/)
- [MetalLB Configuration](https://metallb.universe.tf/configuration/)
- [Layer 2 vs BGP Mode](https://metallb.universe.tf/concepts/layer2/)
