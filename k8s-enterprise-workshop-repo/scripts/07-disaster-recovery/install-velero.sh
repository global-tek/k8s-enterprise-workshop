#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Installing Velero for Backup and Restore ===${NC}"

# Check for required environment variables
if [ -z "${AWS_ACCESS_KEY_ID:-}" ] || [ -z "${AWS_SECRET_ACCESS_KEY:-}" ]; then
    echo -e "${RED}ERROR: AWS credentials not set!${NC}"
    echo "Please set AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY environment variables"
    echo ""
    echo "Example:"
    echo "  export AWS_ACCESS_KEY_ID=your-access-key"
    echo "  export AWS_SECRET_ACCESS_KEY=your-secret-key"
    echo ""
    echo -e "${YELLOW}Or use MinIO for local testing:${NC}"
    echo "  ./setup-minio-backup.sh"
    exit 1
fi

BUCKET_NAME=${VELERO_BUCKET:-"velero-backups-$(date +%s)"}
REGION=${AWS_REGION:-"us-east-1"}

echo -e "\n${YELLOW}Configuration:${NC}"
echo "  S3 Bucket: ${BUCKET_NAME}"
echo "  Region: ${REGION}"

# Create S3 bucket (if using AWS)
echo -e "\n${YELLOW}Creating S3 bucket...${NC}"
aws s3 mb s3://${BUCKET_NAME} --region ${REGION} || echo "Bucket already exists or using alternative storage"

# Create credentials file
cat > /tmp/credentials-velero <<EOF
[default]
aws_access_key_id = ${AWS_ACCESS_KEY_ID}
aws_secret_access_key = ${AWS_SECRET_ACCESS_KEY}
EOF

# Install Velero
echo -e "\n${YELLOW}Installing Velero...${NC}"

# Download velero CLI if not present
if ! command -v velero &> /dev/null; then
    echo -e "${YELLOW}Downloading Velero CLI...${NC}"
    VELERO_VERSION="v1.12.0"
    wget https://github.com/vmware-tanzu/velero/releases/download/${VELERO_VERSION}/velero-${VELERO_VERSION}-linux-amd64.tar.gz
    tar -xvf velero-${VELERO_VERSION}-linux-amd64.tar.gz
    sudo mv velero-${VELERO_VERSION}-linux-amd64/velero /usr/local/bin/
    rm -rf velero-${VELERO_VERSION}-linux-amd64*
fi

# Install Velero server components
velero install \
    --provider aws \
    --plugins velero/velero-plugin-for-aws:v1.8.0 \
    --bucket ${BUCKET_NAME} \
    --backup-location-config region=${REGION} \
    --snapshot-location-config region=${REGION} \
    --secret-file /tmp/credentials-velero \
    --use-volume-snapshots=true \
    --wait

# Clean up credentials file
rm /tmp/credentials-velero

# Wait for Velero to be ready
echo -e "\n${YELLOW}Waiting for Velero to be ready...${NC}"
kubectl wait --for=condition=ready pod -l component=velero -n velero --timeout=120s

# Show Velero status
echo -e "\n${GREEN}=== Velero Status ===${NC}"
kubectl get pods -n velero

echo -e "\n${GREEN}=== Backup Locations ===${NC}"
velero backup-location get

echo -e "\n${GREEN}=== Volume Snapshot Locations ===${NC}"
velero snapshot-location get

echo -e "\n${GREEN}✓ Velero installed successfully!${NC}"

echo -e "\n${YELLOW}Test Velero:${NC}"
echo "  # Create a test backup"
echo "  velero backup create test-backup --include-namespaces sample-app"
echo ""
echo "  # Check backup status"
echo "  velero backup describe test-backup"
echo ""
echo "  # List all backups"
echo "  velero backup get"
echo ""
echo "  # Restore from backup"
echo "  velero restore create --from-backup test-backup"

echo -e "\n${YELLOW}Create scheduled backups:${NC}"
echo "  kubectl apply -f ../../resources/07-disaster-recovery/velero-backup-examples.yaml"

echo -e "\n${YELLOW}Simulate disaster:${NC}"
echo "  kubectl delete namespace sample-app"
echo "  velero restore create sample-app-restore --from-backup <backup-name>"
