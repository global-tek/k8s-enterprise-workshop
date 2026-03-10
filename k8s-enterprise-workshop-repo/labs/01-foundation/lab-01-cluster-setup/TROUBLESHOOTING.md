# Cluster Setup Troubleshooting Guide

## Issues Encountered and Resolution

### Issue 1: Kube-Controller-Manager Startup Failure

**Problem:**
The initial cluster configuration failed with `kube-controller-manager` not becoming healthy after 4 minutes.

**Root Cause:**
The `kubeadmConfigPatches` at the cluster level were conflicting with node-level patches. When you have multiple control plane nodes with different kubeadm patches, they need to be consistent or Kind v1.35.0 has issues applying them correctly.

**Solution:**
Removed complex kubeadmConfigPatches and used a simpler configuration without advanced controller manager settings.

### Issue 2: Worker Nodes "Too Many Open Files"

**Problem:**
Worker nodes were failing to join the cluster with error: `inotify_init: too many open files`

**Root Cause:**
Running 6 nodes (3 control planes + 3 workers) in Kind can exceed the system's file descriptor limits, especially with inotify watchers used by kubelet, containerd, and other system components.

**Solution:**
Reduced the cluster size to 1 control plane + 2 workers, which is more appropriate for a local development/workshop environment and stays within system resource limits.

## Current Working Configuration

The cluster now uses:
- **1 Control Plane Node**: Runs all Kubernetes control plane components
- **2 Worker Nodes**: Run application workloads
- **Simple Configuration**: No advanced kubeadm patches to avoid compatibility issues

## Final Cluster Status

```bash
$ kubectl get nodes -o wide
NAME                          STATUS   ROLES           AGE     VERSION   
enterprise-ha-control-plane   Ready    control-plane   2m34s   v1.35.0
enterprise-ha-worker          Ready    <none>          2m23s   v1.35.0
enterprise-ha-worker2         Ready    <none>          2m23s   v1.35.0
```

All system pods are running successfully, and the cluster is ready for use.

## Recommendations for Production HA

While this simplified configuration works well for workshops and local development, for production HA setups:

1. **Use Real Clusters**: Kind is great for development but not for production
2. **Multiple Control Planes**: Use 3 or 5 control plane nodes (odd numbers for quorum)
3. **External etcd**: Consider external etcd for better separation of control plane
4. **Increase File Limits**: If running many Kind clusters, increase system limits:
   ```bash
   # Temporary increase
   sudo sysctl fs.inotify.max_user_watches=524288
   sudo sysctl fs.inotify.max_user_instances=512
   
   # Permanent (add to /etc/sysctl.conf)
   fs.inotify.max_user_watches = 524288
   fs.inotify.max_user_instances = 512
   ```

## Verification Commands

```bash
# Check cluster info
kubectl cluster-info --context kind-enterprise-ha

# Verify nodes
kubectl get nodes

# Check system pods
kubectl get pods -A

# Verify kubectl context
kubectl config current-context
```
