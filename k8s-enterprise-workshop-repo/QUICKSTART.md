# Quick Start

Get started with the Enterprise Kubernetes Workshop in 5 minutes!

## Step 1: Navigate to the Workshop

\`\`\`bash
cd ~/k8s-enterprise-workshop/k8s-enterprise-workshop-repo
\`\`\`

## Step 2: Install Prerequisites

\`\`\`bash
./scripts/install-prerequisites.sh
\`\`\`

## Step 3: Create Your First Cluster

\`\`\`bash
./scripts/01-foundation/create-kind-cluster.sh workshop standard
\`\`\`

## Step 4: Verify Setup

\`\`\`bash
kubectl get nodes
kubectl top nodes
\`\`\`

## Step 5: Start Learning!

\`\`\`bash
cat modules/01-foundation/README.md
cd labs/01-foundation/lab-01-cluster-setup
cat README.md
\`\`\`

## What's Next?

- Read the [Complete Getting Started Guide](docs/GETTING_STARTED.md)
- Review the [Workshop Summary](WORKSHOP_SUMMARY.md)
- Check out the [Main README](README.md)

**Happy Learning! 🚀**
