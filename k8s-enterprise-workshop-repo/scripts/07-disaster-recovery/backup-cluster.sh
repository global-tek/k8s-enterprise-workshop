#!/bin/bash
set -euo pipefail

# Backup cluster resources
BACKUP_NAME=${1:-"cluster-backup-$(date +%Y%m%d-%H%M%S)"}
NAMESPACE=${2:-""}

echo "Creating backup: ${BACKUP_NAME}"

if [ -z "$NAMESPACE" ]; then
  echo "Backing up all namespaces..."
  velero backup create "${BACKUP_NAME}" \
    --exclude-namespaces kube-system,kube-public,kube-node-lease \
    --wait
else
  echo "Backing up namespace: ${NAMESPACE}"
  velero backup create "${BACKUP_NAME}" \
    --include-namespaces "${NAMESPACE}" \
    --wait
fi

echo ""
echo "Backup created successfully!"
echo ""
echo "View backup details:"
echo "  velero backup describe ${BACKUP_NAME}"
echo ""
echo "View backup logs:"
echo "  velero backup logs ${BACKUP_NAME}"
echo ""
echo "To restore:"
echo "  velero restore create --from-backup ${BACKUP_NAME}"
