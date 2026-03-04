# Enterprise Kubernetes Workshop

A comprehensive, hands-on workshop for mastering enterprise-ready Kubernetes deployments. This workshop provides in-depth understanding through progressive learning modules, real-world projects, and practical labs.

## 🎯 Workshop Overview

This workshop is designed to transform you from a Kubernetes user into an enterprise Kubernetes architect. Through 8 comprehensive modules, you'll build production-grade skills covering infrastructure, security, networking, observability, service mesh, GitOps, disaster recovery, and advanced topics.

### Target Audience
- DevOps Engineers transitioning to Kubernetes
- Platform Engineers building enterprise infrastructure
- Site Reliability Engineers (SREs)
- Solution Architects designing cloud-native systems
- Experienced developers moving to container orchestration

### Prerequisites
- Basic understanding of containers and Docker
- Familiarity with Linux command line
- Understanding of networking concepts
- Access to a development machine (8GB RAM minimum, 16GB recommended)
- Basic knowledge of YAML and configuration management

## 📚 Workshop Structure

### Modules (Theory & Concepts)
Each module contains detailed explanations, architecture diagrams, and best practices.

### Labs (Guided Exercises)
Step-by-step instructions to build specific capabilities with detailed explanations.

### Projects (Real-World Applications)
Comprehensive projects that integrate multiple concepts into production-like scenarios.

### Resources
Templates, manifests, configurations, and reference materials.

### Scripts
Automation scripts for cluster setup, deployment, and testing.

## 🗂️ Learning Path

### Module 01: Foundation (Weeks 1-2)
**Topics**: Cluster architecture, HA configurations, storage, scheduling, resource management

**Key Skills**:
- Deploy and manage multi-node HA clusters using KinD and kubeadm
- Configure advanced scheduling with taints, tolerations, and affinity
- Implement persistent storage with CSI drivers
- Manage resource quotas and limit ranges
- Configure RBAC for least-privilege access

**Projects**:
1. Multi-tenant cluster with namespace isolation
2. HA cluster with external etcd
3. Custom scheduler for specialized workloads

### Module 02: Networking (Weeks 3-4)
**Topics**: CNI plugins, network policies, load balancing, ingress, DNS

**Key Skills**:
- Deploy and configure Calico for network policy enforcement
- Implement MetalLB for bare-metal load balancing
- Configure Ingress controllers (NGINX, Traefik)
- Set up external DNS and CoreDNS customization
- Deploy K8GB for global load balancing across clusters

**Projects**:
1. Zero-trust networking with network policies
2. Multi-cluster service discovery
3. Global traffic distribution system

### Module 03: Security (Weeks 5-6)
**Topics**: Pod Security Standards, admission controllers, OPA, secrets management, runtime security

**Key Skills**:
- Implement Pod Security Standards and admission webhooks
- Deploy OPA Gatekeeper for policy enforcement
- Configure Validating Admission Policies (VAP)
- Integrate HashiCorp Vault and External Secrets Operator
- Implement runtime security with KubeArmor/Falco
- Enable audit logging and security monitoring

**Projects**:
1. Secure multi-tenant platform with policy enforcement
2. Secrets management pipeline with Vault
3. Runtime threat detection system

### Module 04: Observability (Weeks 7-8)
**Topics**: Monitoring, logging, tracing, alerting

**Key Skills**:
- Deploy Prometheus and Grafana stack
- Implement centralized logging with OpenSearch/EFK
- Configure distributed tracing with Jaeger
- Set up AlertManager with multiple notification channels
- Create custom metrics and dashboards
- Implement ServiceMonitors and PodMonitors

**Projects**:
1. Complete observability platform
2. SRE dashboard with SLI/SLO tracking
3. Automated incident response system

### Module 05: Service Mesh (Weeks 9-10)
**Topics**: Istio, traffic management, mTLS, authorization

**Key Skills**:
- Deploy and configure Istio service mesh
- Implement traffic routing and splitting
- Configure mTLS for service-to-service encryption
- Set up fine-grained authorization with OPA
- Deploy Kiali for mesh visualization
- Implement circuit breakers and retries

**Projects**:
1. Microservices platform with advanced traffic management
2. Zero-trust service mesh with mTLS
3. Multi-cluster mesh deployment

### Module 06: GitOps (Weeks 11-12)
**Topics**: ArgoCD, Flux, CI/CD pipelines, progressive delivery

**Key Skills**:
- Implement GitOps with ArgoCD/Flux
- Create multi-environment promotion pipelines
- Configure automated rollbacks and health checks
- Implement progressive delivery with Argo Rollouts
- Set up application secrets synchronization
- Deploy multi-cluster applications

**Projects**:
1. Complete GitOps deployment pipeline
2. Multi-environment application delivery
3. Automated compliance and policy validation

### Module 07: Disaster Recovery (Weeks 13-14)
**Topics**: Backup/restore, cluster migration, etcd operations, business continuity

**Key Skills**:
- Implement Velero for cluster backups
- Configure automated backup schedules
- Perform disaster recovery scenarios
- Backup and restore etcd clusters
- Implement cross-cluster migration
- Test failover procedures

**Projects**:
1. Automated backup and recovery system
2. Multi-region disaster recovery setup
3. Zero-downtime cluster migration

### Module 08: Advanced Topics (Weeks 15-16)
**Topics**: Multi-tenancy, vClusters, operators, custom controllers, platform engineering

**Key Skills**:
- Deploy virtual clusters with vCluster
- Build custom operators with Operator SDK
- Implement advanced multi-tenancy patterns
- Configure cluster API for cluster lifecycle
- Deploy Crossplane for infrastructure as code
- Implement platform engineering patterns

**Projects**:
1. Self-service platform with vClusters
2. Custom operator for application lifecycle
3. Complete platform engineering solution

## 🚀 Quick Start

### 1. Clone the Repository
```bash
git clone <your-repo-url>
cd k8s-enterprise-workshop-repo
```

### 2. Set Up Your Environment
```bash
# Install prerequisites
./scripts/install-prerequisites.sh

# Create your first cluster
./scripts/01-foundation/create-kind-cluster.sh
```

### 3. Start with Module 01
```bash
cd modules/01-foundation
cat README.md
```

### 4. Complete Your First Lab
```bash
cd labs/01-foundation/lab-01-cluster-setup
./setup.sh
```

## 📖 How to Use This Workshop

### For Self-Paced Learning
1. Start with Module 01 and progress sequentially
2. Read the module documentation thoroughly
3. Complete all labs in order
4. Build the module project to consolidate learning
5. Review resources and deepen understanding
6. Move to the next module

### For Instructors
- Each module is designed for 1-2 weeks of learning
- Labs can be completed in 1-3 hour sessions
- Projects are capstone exercises (4-8 hours)
- Assessment criteria included in project documentation
- Can be adapted for bootcamps or university courses

### For Teams
- Use as onboarding material for new platform engineers
- Adapt projects to match your organization's needs
- Fork and customize for internal training programs
- Contribute improvements back to the community

## 🛠️ Technical Requirements

### Development Machine
- **OS**: Linux (Ubuntu 20.04+), macOS (11+), or Windows with WSL2
- **CPU**: 4 cores minimum (8 recommended)
- **RAM**: 8GB minimum (16GB recommended for service mesh modules)
- **Disk**: 50GB free space
- **Network**: Stable internet connection for downloading images

### Software Prerequisites
- Docker or Podman
- kubectl (latest stable)
- Helm 3.x
- Git
- curl, jq, yq
- Optional: VS Code with Kubernetes extensions

### Cloud Resources (Optional)
Some advanced labs work better with cloud resources:
- AWS/GCP/Azure account (free tier sufficient)
- Domain name for DNS exercises (optional)
- Budget: $0-50/month for optional exercises

## 📋 Workshop Progress Tracking

Use the provided progress tracker to monitor your learning:

```bash
./scripts/check-progress.sh
```

Track your completion:
- [ ] Module 01: Foundation (0/3 projects)
- [ ] Module 02: Networking (0/3 projects)
- [ ] Module 03: Security (0/3 projects)
- [ ] Module 04: Observability (0/3 projects)
- [ ] Module 05: Service Mesh (0/3 projects)
- [ ] Module 06: GitOps (0/3 projects)
- [ ] Module 07: Disaster Recovery (0/3 projects)
- [ ] Module 08: Advanced Topics (0/3 projects)

## 🎓 Certification & Assessment

Upon completing all modules and projects, you'll have:
- Built 24 comprehensive projects
- Completed 50+ hands-on labs
- Gained production-ready Kubernetes skills

**Capstone Project**: Build a complete enterprise platform integrating all modules.

## 🤝 Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

### Ways to Contribute
- Fix errors or improve documentation
- Add new labs or projects
- Share your solutions and learnings
- Report issues or suggest improvements
- Translate content to other languages

## 📚 Additional Resources

### Related Repositories
- Original source: [Kubernetes-An-Enterprise-Guide-Third-Edition](https://github.com/PacktPublishing/Kubernetes-An-Enterprise-Guide-Third-Edition)

### Recommended Reading
- Kubernetes Official Documentation
- CNCF Cloud Native Glossary
- Kubernetes the Hard Way
- Production Kubernetes (O'Reilly)

### Community
- Join our Discord server
- Kubernetes Slack channels
- CNCF community groups
- Local Kubernetes meetups

## 📄 License

This workshop is licensed under the MIT License - see [LICENSE](LICENSE) for details.

## ⚠️ Disclaimer

This workshop is for educational purposes. Always follow your organization's security policies and best practices when deploying to production environments.

## 🙏 Acknowledgments

- Based on "Kubernetes: An Enterprise Guide, Third Edition" by Marc Boorshtein and Scott Surovich
- CNCF and the Kubernetes community
- All contributors to the ecosystem tools used in this workshop

---

**Ready to become an Enterprise Kubernetes expert? Start with [Module 01: Foundation](modules/01-foundation/README.md)!**
