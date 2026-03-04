# Troubleshooting Guide

This guide helps you troubleshoot common issues encountered during the Enterprise Kubernetes Workshop.

## Table of Contents

- [Installation Issues](#installation-issues)
- [Cluster Creation Issues](#cluster-creation-issues)
- [Networking Issues](#networking-issues)
- [Resource Issues](#resource-issues)
- [Security Issues](#security-issues)
- [General Debugging](#general-debugging)

## Installation Issues

### Docker not starting

**Symptoms**: `Cannot connect to the Docker daemon`

**Solutions**:

1. **On macOS**: Start Docker Desktop application
   ```bash
   open /Applications/Docker.app
   ```

2. **On Linux**: Start Docker service
   ```bash
   sudo systemctl start docker
   sudo systemctl enable docker
   ```

3. **Check user permissions** (Linux):
   ```bash
   sudo usermod -aG docker $USER
   # Log out and back in
   ```

4. **Verify Docker is running**:
   ```bash
   docker ps
   ```

### kubectl not found after installation

**Symptoms**: `kubectl: command not found`

**Solutions**:

1. **Check PATH**:
   ```bash
   echo $PATH
   ls -la /usr/local/bin/kubectl
   ```

2. **Reinstall in correct location**:
   ```bash
   # macOS/Linux
   sudo mv kubectl /usr/local/bin/
   sudo chmod +x /usr/local/bin/kubectl
   ```

3. **Update shell configuration**:
   ```bash
   # Add to ~/.bashrc or ~/.zshrc
   export PATH="/usr/local/bin:$PATH"
   source ~/.bashrc  # or ~/.zshrc
   ```

### Kind fails to install

**Symptoms**: Permission denied or download fails

**Solutions**:

1. **Use sudo for installation**:
   ```bash
   sudo install -o root -g root -m 0755 kind /usr/local/bin/kind
   ```

2. **Check internet connection**:
   ```bash
   curl -I https://kind.sigs.k8s.io
   ```

3. **Manual installation**:
   ```bash
   wget https://kind.sigs.k8s.io/dl/v0.20.0/kind-linux-amd64
   chmod +x kind-linux-amd64
   sudo mv kind-linux-amd64 /usr/local/bin/kind
   ```

## Cluster Creation Issues

### Nodes not becoming Ready

**Symptoms**: Nodes stuck in `NotReady` state

**Diagnosis**:
```bash
# Check node status
kubectl get nodes -o wide

# Describe the node
kubectl describe node <node-name>

# Check kubelet logs
docker exec <node-name> journalctl -u kubelet -n 100
```

**Common Causes**:

1. **CNI not installed**:
   ```bash
   # Install Calico or other CNI
   kubectl apply -f https://docs.projectcalico.org/manifests/calico.yaml
   ```

2. **Resource constraints**:
   - Increase Docker memory/CPU in settings
   - Reduce number of nodes

3. **Networking issues**:
   ```bash
   # Check pod networking
   kubectl get pods -n kube-system
   
   # Look for CNI pods
   kubectl describe pod -n kube-system -l k8s-app=calico-node
   ```

### Kind cluster fails to create

**Symptoms**: Error during cluster creation

**Solutions**:

1. **Clean up previous clusters**:
   ```bash
   kind delete cluster --name <cluster-name>
   docker ps -a | grep kind | awk '{print $1}' | xargs docker rm -f
   ```

2. **Check Docker resources**:
   ```bash
   docker info | grep -E 'CPUs|Total Memory'
   ```

3. **Simplify cluster configuration**:
   ```yaml
   # Minimal config
   kind: Cluster
   apiVersion: kind.x-k8s.io/v1alpha4
   nodes:
   - role: control-plane
   - role: worker
   ```

4. **Check port conflicts**:
   ```bash
   # See if port 6443 is already in use
   lsof -i :6443
   netstat -an | grep 6443
   ```

### etcd unhealthy

**Symptoms**: `etcd cluster is unavailable or misconfigured`

**Diagnosis**:
```bash
# Check etcd pods
kubectl get pods -n kube-system | grep etcd

# Check etcd health
kubectl exec -n kube-system etcd-<node> -- sh -c \
  "ETCDCTL_API=3 etcdctl \
  --endpoints=localhost:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  endpoint health"

# Check etcd logs
kubectl logs -n kube-system etcd-<node>
```

**Solutions**:

1. **Restart etcd pod**:
   ```bash
   kubectl delete pod -n kube-system etcd-<node>
   ```

2. **Check certificate permissions**:
   ```bash
   docker exec <node> ls -la /etc/kubernetes/pki/etcd/
   ```

3. **Recreate cluster** if corruption persists

## Networking Issues

### Pods cannot reach each other

**Symptoms**: Connection timeout between pods

**Diagnosis**:
```bash
# Test pod-to-pod connectivity
kubectl run test-1 --image=nginx --restart=Never
kubectl run test-2 --image=busybox --rm -it --restart=Never \
  -- wget -O- test-1

# Check CNI plugin
kubectl get pods -n kube-system | grep -E 'calico|flannel|weave'

# Check network policies
kubectl get networkpolicies --all-namespaces
```

**Solutions**:

1. **Verify CNI is running**:
   ```bash
   kubectl get pods -n kube-system -l k8s-app=calico-node
   kubectl describe daemonset calico-node -n kube-system
   ```

2. **Check network policies**:
   ```bash
   # Temporarily remove all network policies
   kubectl delete networkpolicies --all -n <namespace>
   ```

3. **Restart CNI pods**:
   ```bash
   kubectl delete pod -n kube-system -l k8s-app=calico-node
   ```

### Services not accessible

**Symptoms**: Cannot reach service endpoints

**Diagnosis**:
```bash
# Check service
kubectl get svc
kubectl describe svc <service-name>

# Check endpoints
kubectl get endpoints <service-name>

# Check kube-proxy
kubectl get pods -n kube-system | grep kube-proxy
kubectl logs -n kube-system kube-proxy-<pod>
```

**Solutions**:

1. **Verify pod labels match service selector**:
   ```bash
   kubectl get pods --show-labels
   kubectl get svc <name> -o yaml | grep selector -A 5
   ```

2. **Check pod readiness**:
   ```bash
   kubectl get pods -o wide
   kubectl describe pod <pod-name>
   ```

3. **Restart kube-proxy**:
   ```bash
   kubectl delete pod -n kube-system -l k8s-app=kube-proxy
   ```

### DNS not working

**Symptoms**: Cannot resolve service names

**Diagnosis**:
```bash
# Test DNS
kubectl run dns-test --image=busybox --rm -it --restart=Never \
  -- nslookup kubernetes.default

# Check CoreDNS
kubectl get pods -n kube-system -l k8s-app=kube-dns
kubectl logs -n kube-system -l k8s-app=kube-dns
```

**Solutions**:

1. **Restart CoreDNS**:
   ```bash
   kubectl rollout restart deployment coredns -n kube-system
   ```

2. **Check CoreDNS ConfigMap**:
   ```bash
   kubectl get configmap coredns -n kube-system -o yaml
   ```

3. **Verify DNS service**:
   ```bash
   kubectl get svc kube-dns -n kube-system
   ```

## Resource Issues

### Pods stuck in Pending

**Symptoms**: Pod never gets scheduled

**Diagnosis**:
```bash
# Describe pod to see events
kubectl describe pod <pod-name>

# Check node resources
kubectl top nodes
kubectl describe nodes
```

**Common Causes**:

1. **Insufficient resources**:
   - Reduce resource requests
   - Add more nodes
   - Remove resource limits temporarily

2. **Node selector/affinity not matching**:
   ```bash
   # Check node labels
   kubectl get nodes --show-labels
   
   # Check pod spec
   kubectl get pod <name> -o yaml | grep -A 10 nodeSelector
   ```

3. **Taints preventing scheduling**:
   ```bash
   # Check node taints
   kubectl describe nodes | grep Taints
   
   # Remove taint if needed
   kubectl taint nodes <node> key:NoSchedule-
   ```

### OOMKilled pods

**Symptoms**: Pods restarting with OOMKilled status

**Diagnosis**:
```bash
# Check pod status
kubectl get pods
kubectl describe pod <pod-name>

# Check resource usage
kubectl top pods
```

**Solutions**:

1. **Increase memory limits**:
   ```yaml
   resources:
     limits:
       memory: "2Gi"  # Increase from 512Mi
   ```

2. **Optimize application**:
   - Profile memory usage
   - Fix memory leaks
   - Add resource monitoring

3. **Use HPA with memory metrics**

### Image pull failures

**Symptoms**: `ErrImagePull` or `ImagePullBackOff`

**Diagnosis**:
```bash
kubectl describe pod <pod-name>
kubectl get events --sort-by='.lastTimestamp'
```

**Solutions**:

1. **Verify image exists**:
   ```bash
   docker pull <image-name>
   ```

2. **Check image pull secrets**:
   ```yaml
   imagePullSecrets:
   - name: registry-credentials
   ```

3. **Use correct image syntax**:
   ```
   registry.io/repository/image:tag
   ```

4. **For private registries**:
   ```bash
   kubectl create secret docker-registry regcred \
     --docker-server=<registry> \
     --docker-username=<username> \
     --docker-password=<password> \
     --docker-email=<email>
   ```

## Security Issues

### RBAC denying access

**Symptoms**: `Forbidden` errors

**Diagnosis**:
```bash
# Check what you can do
kubectl auth can-i --list

# Test specific action
kubectl auth can-i create deployments -n default

# As specific user/group
kubectl auth can-i create deployments --as=user1 -n dev
```

**Solutions**:

1. **Check existing roles**:
   ```bash
   kubectl get roles,rolebindings -n <namespace>
   kubectl describe rolebinding <name> -n <namespace>
   ```

2. **Create appropriate role**:
   ```bash
   kubectl create role pod-reader \
     --verb=get,list,watch \
     --resource=pods \
     -n default
   ```

3. **Bind role to user/group**:
   ```bash
   kubectl create rolebinding read-pods \
     --role=pod-reader \
     --user=jane \
     -n default
   ```

### Admission webhook failures

**Symptoms**: Resources fail to create with admission webhook error

**Diagnosis**:
```bash
# Check webhooks
kubectl get validatingwebhookconfigurations
kubectl get mutatingwebhookconfigurations

# Check webhook pods
kubectl get pods -n <webhook-namespace>
```

**Solutions**:

1. **Delete problematic webhook temporarily**:
   ```bash
   kubectl delete validatingwebhookconfigurations <name>
   ```

2. **Check webhook service**:
   ```bash
   kubectl get svc -n <namespace>
   ```

3. **Review webhook logs**:
   ```bash
   kubectl logs -n <namespace> <webhook-pod>
   ```

## General Debugging

### Get comprehensive cluster info

```bash
# Cluster info
kubectl cluster-info
kubectl cluster-info dump > cluster-dump.txt

# All resources
kubectl get all --all-namespaces

# System pods
kubectl get pods -n kube-system

# Events
kubectl get events --all-namespaces --sort-by='.lastTimestamp'
```

### Enable verbose logging

```bash
# kubectl with verbose output
kubectl get pods -v=8

# Component logs
kubectl logs -n kube-system kube-apiserver-<node>
kubectl logs -n kube-system kube-controller-manager-<node>
kubectl logs -n kube-system kube-scheduler-<node>
```

### Debug pod

```bash
# Create debug container in pod (1.23+)
kubectl debug <pod-name> -it --image=busybox

# Create debug pod on node
kubectl debug node/<node-name> -it --image=ubuntu

# Exec into running container
kubectl exec -it <pod-name> -- /bin/sh

# Copy files from pod
kubectl cp <pod-name>:/path/to/file ./local-file
```

### Check resource limits

```bash
# Cluster capacity
kubectl describe nodes | grep -A 5 "Allocated resources"

# Namespace quotas
kubectl describe quota -n <namespace>

# LimitRanges
kubectl describe limitrange -n <namespace>
```

## Still Having Issues?

1. **Check module-specific troubleshooting** in each module's README
2. **Search existing issues** on GitHub
3. **Review Kubernetes documentation** for the specific feature
4. **Ask in the community** (discussions, Slack, Discord)
5. **Open an issue** with:
   - Clear description
   - Steps to reproduce
   - Environment details
   - Relevant logs/output

## Useful Commands

```bash
# Quick health check script
#!/bin/bash
echo "=== Nodes ===" && kubectl get nodes
echo "=== System Pods ===" && kubectl get pods -n kube-system
echo "=== All Pods ===" && kubectl get pods --all-namespaces | grep -v Running
echo "=== Recent Events ===" && kubectl get events --all-namespaces --sort-by='.lastTimestamp' | tail -20
echo "=== Top Nodes ===" && kubectl top nodes
echo "=== Top Pods ===" && kubectl top pods --all-namespaces | sort -k 3 -rn | head -20
```

---

**Remember**: Most issues can be diagnosed with `kubectl describe` and `kubectl logs`. Always check these first!
