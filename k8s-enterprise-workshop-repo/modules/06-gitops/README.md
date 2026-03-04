# Module 06: GitOps

## Overview

Implement GitOps practices with ArgoCD and Flux for declarative, automated, and auditable deployments.

## Learning Objectives

- Understand GitOps principles and benefits
- Deploy and configure ArgoCD/Flux
- Create multi-environment promotion pipelines
- Implement progressive delivery with Argo Rollouts
- Manage secrets in GitOps workflows
- Deploy applications across multiple clusters

## GitOps Principles

1. **Declarative**: Entire system described declaratively
2. **Versioned**: Canonical source stored in Git
3. **Automated**: Automatically applied from Git
4. **Reconciled**: Software agents ensure correctness

## ArgoCD Architecture

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/example/app
    targetRevision: HEAD
    path: k8s/overlays/production
  destination:
    server: https://kubernetes.default.svc
    namespace: production
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
    - CreateNamespace=true
```

## Labs

1. **[Lab 01: ArgoCD Setup](../../labs/06-gitops/lab-01-argocd)** - Install and configure
2. **[Lab 02: Application Deployment](../../labs/06-gitops/lab-02-apps)** - Deploy applications
3. **[Lab 03: Multi-Environment](../../labs/06-gitops/lab-03-environments)** - Promotion pipelines
4. **[Lab 04: Argo Rollouts](../../labs/06-gitops/lab-04-rollouts)** - Progressive delivery
5. **[Lab 05: Secrets Management](../../labs/06-gitops/lab-05-secrets)** - Sealed Secrets

## Projects

1. **[Complete GitOps Pipeline](../../projects/06-gitops/project-01-pipeline)** - End-to-end workflow
2. **[Multi-Environment Delivery](../../projects/06-gitops/project-02-multi-env)** - Dev/Staging/Prod
3. **[Policy Validation](../../projects/06-gitops/project-03-policy)** - Automated compliance

---

**Git is the single source of truth.**