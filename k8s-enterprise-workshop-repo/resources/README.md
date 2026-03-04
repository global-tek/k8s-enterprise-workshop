# Workshop Resources

This directory contains production-ready Kubernetes manifests and example configurations for all workshop modules. These resources are designed to be reference implementations that can be directly applied to your cluster or used as templates for your own deployments.

## Directory Structure

```
resources/
├── 01-foundation/          # Basic Kubernetes resources
├── 02-networking/          # Network policies and ingress
├── 03-security/            # Security policies and configurations
├── 04-observability/       # Monitoring and alerting rules
├── 05-service-mesh/        # Service mesh configurations
├── 06-gitops/              # GitOps application definitions
├── 07-disaster-recovery/   # Backup and restore configurations
└── 08-advanced-topics/     # Advanced Kubernetes features
```

## Module 01: Foundation

**Files:**
- `sample-app-manifest.yaml` - Complete application deployment with namespace, ConfigMap, Secret, Deployment, Service, and HPA
- `rbac-examples.yaml` - Role-Based Access Control examples including Roles, ClusterRoles, RoleBindings, and ServiceAccounts
- `resource-quotas.yaml` - Resource quotas and limit ranges for namespace governance

**Use Cases:**
- Deploy a sample application: `kubectl apply -f 01-foundation/sample-app-manifest.yaml`
- Set up RBAC policies: `kubectl apply -f 01-foundation/rbac-examples.yaml`
- Enforce resource limits: `kubectl apply -f 01-foundation/resource-quotas.yaml -n <namespace>`

## Module 02: Networking

**Files:**
- `network-policies.yaml` - Network policies for pod-to-pod communication control
- `ingress-examples.yaml` - Ingress configurations with TLS, canary deployments, and rate limiting
- `service-examples.yaml` - Various Service types (ClusterIP, NodePort, LoadBalancer, ExternalName, Headless)

**Use Cases:**
- Apply network segmentation: `kubectl apply -f 02-networking/network-policies.yaml`
- Configure ingress with TLS: Use `ingress-examples.yaml` after installing cert-manager
- Create services: `kubectl apply -f 02-networking/service-examples.yaml`

**Prerequisites:**
- CNI that supports NetworkPolicy (Calico, Cilium, Weave)
- Ingress controller (nginx-ingress)
- cert-manager for TLS certificates

## Module 03: Security

**Files:**
- `pod-security-standards.yaml` - Pod Security Standards (PSS) policies and compliant/non-compliant examples
- `vault-examples.yaml` - HashiCorp Vault integration with Kubernetes authentication and External Secrets

**Use Cases:**
- Enforce Pod Security Standards: `kubectl label namespace <name> pod-security.kubernetes.io/enforce=restricted`
- Deploy Vault-integrated pods: `kubectl apply -f 03-security/vault-examples.yaml`

**Prerequisites:**
- Kubernetes 1.23+ for Pod Security Admission
- HashiCorp Vault installed and configured
- External Secrets Operator (for ExternalSecret resources)

## Module 04: Observability

**Files:**
- `prometheus-rules.yaml` - PrometheusRule definitions with alerts and SLO recording rules
- `servicemonitor-examples.yaml` - ServiceMonitor and PodMonitor for metrics collection

**Use Cases:**
- Add custom alerts: `kubectl apply -f 04-observability/prometheus-rules.yaml`
- Monitor applications: `kubectl apply -f 04-observability/servicemonitor-examples.yaml`

**Prerequisites:**
- Prometheus Operator (kube-prometheus-stack)
- Applications exposing metrics in Prometheus format

**Alert Rules Included:**
- HighErrorRate (>5%)
- HighLatency (p95 >1s)
- PodCrashLooping
- High resource usage (CPU >90%, Memory >90%)
- Deployment replica mismatches
- PV almost full (>85%)
- Node disk pressure

## Module 05: Service Mesh

**Files:**
- `virtual-service-examples.yaml` - Istio VirtualService with canary routing, traffic mirroring, retries, circuit breaking, and fault injection
- `authorization-policy.yaml` - Istio AuthorizationPolicy for mTLS and JWT-based authentication

**Use Cases:**
- Canary deployments: Apply the canary routing VirtualService
- Traffic mirroring: Test new versions with mirrored traffic
- Circuit breaking: Protect services with connection pool limits
- Zero-trust security: Apply authorization policies with mTLS and JWT

**Prerequisites:**
- Istio installed
- Namespace labeled for sidecar injection: `kubectl label namespace <name> istio-injection=enabled`
- Gateway configured for external traffic

## Module 06: GitOps

**Files:**
- `application-examples.yaml` - ArgoCD Applications, ApplicationSets with Git generators, and progressive rollout configurations

**Use Cases:**
- Deploy basic app: Apply the basic Application resource
- Helm-based deployments: Use the Helm Application example
- Multi-environment deployments: Use ApplicationSet with directory generator
- Multi-cluster deployments: Use ApplicationSet with cluster generator

**Prerequisites:**
- ArgoCD installed
- Git repository with manifests
- Cluster secrets configured in ArgoCD (for multi-cluster)

**Features:**
- Automated sync with prune and self-heal
- Sync waves for progressive rollouts
- Health assessments
- Directory and cluster-based generators

## Module 07: Disaster Recovery

**Files:**
- `velero-backup-examples.yaml` - Velero Backup, Restore, Schedule, BackupStorageLocation, and VolumeSnapshotLocation resources

**Use Cases:**
- Create manual backup: `kubectl apply -f 07-disaster-recovery/velero-backup-examples.yaml` (full-cluster-backup)
- Schedule daily backups: Apply the daily-backup Schedule
- Restore from backup: Apply the Restore resource
- Backup with hooks: Use pre/post backup hooks for database consistency

**Prerequisites:**
- Velero installed
- Backup storage configured (S3, MinIO, GCS, Azure Blob)
- Volume snapshot provider for PV backups

**Backup Features:**
- Full cluster or namespace-specific backups
- TTL for automatic cleanup (30 days default)
- Backup hooks for application consistency
- Volume snapshots for PV data
- Scheduled backups with cron expressions

## Module 08: Advanced Topics

**Files:**
- `custom-resource-examples.yaml` - Custom Resource Definitions (CRD), KEDA ScaledObject, VPA, and Karpenter Provisioner

**Use Cases:**
- Create CRD: Apply the Application CRD definition
- Event-driven autoscaling: Apply KEDA ScaledObject (requires KEDA installed)
- Vertical scaling: Apply VPA resource (requires VPA installed)
- Advanced node autoscaling: Apply Karpenter Provisioner (requires Karpenter installed)

**Prerequisites:**
- KEDA for event-driven autoscaling
- VPA for vertical pod autoscaling
- Karpenter for advanced node provisioning (AWS EKS)
- Prometheus for metric-based scaling

**Features:**
- Custom CRD with validation and status subresource
- KEDA: Multiple trigger sources (Prometheus, CPU)
- VPA: Automatic resource recommendations
- Karpenter: Spot instances, instance type flexibility, consolidation

## General Usage Guidelines

### Applying Resources

1. **Review first**: Always review the YAML files before applying to ensure they match your environment
2. **Namespace considerations**: Some resources are namespace-scoped, others are cluster-scoped
3. **Dependencies**: Check prerequisites for each module
4. **Customization**: Modify values (like image tags, resource limits, domains) for your environment

### Common Patterns

```bash
# Apply a specific resource
kubectl apply -f resources/MODULE/FILE.yaml

# Apply all resources in a module
kubectl apply -f resources/MODULE/

# Dry-run to see what would be created
kubectl apply -f resources/MODULE/FILE.yaml --dry-run=client

# View the resource definition
kubectl get -f resources/MODULE/FILE.yaml -o yaml

# Delete resources
kubectl delete -f resources/MODULE/FILE.yaml
```

### Validation

```bash
# Validate YAML syntax
yamllint resources/

# Validate against Kubernetes API
kubectl apply -f resources/MODULE/FILE.yaml --dry-run=server

# Check resource status
kubectl get all -n <namespace>
kubectl describe <resource-type> <name> -n <namespace>
```

### Best Practices

1. **Version Control**: Keep your customized versions in Git
2. **Environment Separation**: Use Kustomize or Helm for environment-specific configurations
3. **Secret Management**: Never commit secrets to Git; use sealed secrets, external secrets, or Vault
4. **Resource Limits**: Always set resource requests and limits
5. **Labels**: Use consistent labels for organization and selection
6. **Documentation**: Document any modifications you make

## Integration with Scripts

Many resources are complemented by installation and deployment scripts in the `scripts/` directory:

- Use scripts to install prerequisites (e.g., `scripts/04-observability/install-prometheus.sh`)
- Apply resources after prerequisites are met
- Use test scripts to validate configurations (e.g., `scripts/02-networking/test-network-policies.sh`)

## Troubleshooting

### Resource Not Accepted

```bash
# Check if CRD is installed
kubectl get crd <crd-name>

# Check Kubernetes version compatibility
kubectl version --short

# Validate resource definition
kubectl explain <resource-kind>
```

### Permission Errors

```bash
# Check your permissions
kubectl auth can-i create <resource-type>

# Check service account permissions
kubectl auth can-i create <resource-type> --as=system:serviceaccount:<namespace>:<sa-name>
```

### Resource Not Working

```bash
# Check resource status
kubectl get <resource-type> <name> -n <namespace> -o yaml

# Check events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'

# Check logs (for controllers)
kubectl logs -n <controller-namespace> -l <controller-label>
```

## Contributing

When adding new resources:

1. Follow Kubernetes best practices
2. Include comments explaining configuration options
3. Set sensible defaults
4. Document prerequisites
5. Test in a clean cluster
6. Update this README with usage examples

## Additional Resources

- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Kubernetes Best Practices](https://kubernetes.io/docs/concepts/configuration/overview/)
- [YAML Syntax](https://yaml.org/spec/)
- Workshop labs in `labs/` directory
- Workshop documentation in `docs/` directory
