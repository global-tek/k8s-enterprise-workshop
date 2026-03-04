# Module 07: Disaster Recovery

## Overview

Implement comprehensive backup, restore, and disaster recovery strategies for Kubernetes.

## Learning Objectives

- Deploy Velero for cluster backups
- Configure automated backup schedules
- Perform disaster recovery scenarios
- Backup and restore etcd
- Implement cross-cluster migration
- Test failover procedures

## Velero Backup Strategy

```yaml
apiVersion: velero.io/v1
kind: Backup
metadata:
  name: daily-backup
  namespace: velero
spec:
  includedNamespaces:
  - production
  - staging
  excludedResources:
  - events
  - events.events.k8s.io
  storageLocation: default
  volumeSnapshotLocations:
  - default
  ttl: 720h0m0s  # 30 days
---
apiVersion: velero.io/v1
kind: Schedule
metadata:
  name: daily-backup
  namespace: velero
spec:
  schedule: "0 1 * * *"  # 1 AM daily
  template:
    includedNamespaces:
    - production
    - staging
    ttl: 720h0m0s
```

## Labs

1. **[Lab 01: Velero Setup](../../labs/07-disaster-recovery/lab-01-velero)** - Install Velero
2. **[Lab 02: Backup/Restore](../../labs/07-disaster-recovery/lab-02-backup)** - Backup workflows
3. **[Lab 03: etcd Backup](../../labs/07-disaster-recovery/lab-03-etcd)** - etcd operations
4. **[Lab 04: Cluster Migration](../../labs/07-disaster-recovery/lab-04-migration)** - Cross-cluster
5. **[Lab 05: DR Testing](../../labs/07-disaster-recovery/lab-05-testing)** - Failover drills

## Projects

1. **[Automated Backup System](../../projects/07-disaster-recovery/project-01-backup)** - Complete automation
2. **[Multi-Region DR](../../projects/07-disaster-recovery/project-02-multi-region)** - Geographic redundancy
3. **[Zero-Downtime Migration](../../projects/07-disaster-recovery/project-03-migration)** - Live migration

---

**Hope for the best, plan for the worst.**