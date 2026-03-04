#!/bin/bash
set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== Setting up MinIO for Velero Backup Storage ===${NC}"

# Install MinIO
echo -e "\n${YELLOW}Installing MinIO...${NC}"

kubectl create namespace minio --dry-run=client -o yaml | kubectl apply -f -

# Deploy MinIO
kubectl apply -f - <<EOF
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: minio-pvc
  namespace: minio
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 50Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: minio
  namespace: minio
spec:
  selector:
    matchLabels:
      app: minio
  template:
    metadata:
      labels:
        app: minio
    spec:
      containers:
      - name: minio
        image: minio/minio:latest
        args:
        - server
        - /data
        - --console-address
        - :9001
        env:
        - name: MINIO_ROOT_USER
          value: "minio"
        - name: MINIO_ROOT_PASSWORD
          value: "minio123"
        ports:
        - containerPort: 9000
          name: api
        - containerPort: 9001
          name: console
        volumeMounts:
        - name: data
          mountPath: /data
      volumes:
      - name: data
        persistentVolumeClaim:
          claimName: minio-pvc
---
apiVersion: v1
kind: Service
metadata:
  name: minio
  namespace: minio
spec:
  selector:
    app: minio
  ports:
  - name: api
    port: 9000
    targetPort: 9000
  - name: console
    port: 9001
    targetPort: 9001
  type: LoadBalancer
EOF

# Wait for MinIO
echo -e "\n${YELLOW}Waiting for MinIO to be ready...${NC}"
kubectl wait --for=condition=ready pod -l app=minio -n minio --timeout=120s

# Install MinIO client
echo -e "\n${YELLOW}Installing MinIO client...${NC}"
if ! command -v mc &> /dev/null; then
    wget https://dl.min.io/client/mc/release/linux-amd64/mc
    chmod +x mc
    sudo mv mc /usr/local/bin/
fi

# Configure MinIO client
echo -e "\n${YELLOW}Configuring MinIO client...${NC}"
kubectl port-forward -n minio svc/minio 9000:9000 &
sleep 5
PF_PID=$!

mc alias set myminio http://localhost:9000 minio minio123

# Create bucket
echo -e "\n${YELLOW}Creating velero bucket...${NC}"
mc mb myminio/velero -p

kill $PF_PID 2>/dev/null || true

# Create credentials for Velero
cat > /tmp/credentials-velero <<EOF
[default]
aws_access_key_id = minio
aws_secret_access_key = minio123
EOF

# Install Velero with MinIO
echo -e "\n${YELLOW}Installing Velero with MinIO backend...${NC}"

# Get MinIO service IP
MINIO_URL="http://minio.minio.svc.cluster.local:9000"

velero install \
    --provider aws \
    --plugins velero/velero-plugin-for-aws:v1.8.0 \
    --bucket velero \
    --secret-file /tmp/credentials-velero \
    --use-volume-snapshots=false \
    --backup-location-config region=minio,s3ForcePathStyle="true",s3Url=${MINIO_URL}

# Clean up credentials file
rm /tmp/credentials-velero

# Wait for Velero
echo -e "\n${YELLOW}Waiting for Velero to be ready...${NC}"
kubectl wait --for=condition=ready pod -l component=velero -n velero --timeout=120s

echo -e "\n${GREEN}=== MinIO Status ===${NC}"
kubectl get pods -n minio
kubectl get svc -n minio

echo -e "\n${GREEN}=== Velero Status ===${NC}"
kubectl get pods -n velero

echo -e "\n${GREEN}✓ MinIO and Velero installed successfully!${NC}"

echo -e "\n${YELLOW}Access MinIO Console:${NC}"
echo "  kubectl port-forward -n minio svc/minio 9001:9001"
echo "  URL: http://localhost:9001"
echo "  Username: minio"
echo "  Password: minio123"

echo -e "\n${YELLOW}Test backup:${NC}"
echo "  velero backup create test-backup --include-namespaces sample-app"
echo "  velero backup get"
echo "  velero backup describe test-backup --details"
