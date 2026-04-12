# Lab 03: Platform Engineering and Internal Developer Platforms

## Lab Overview

Build an Internal Developer Platform (IDP) using Backstage, Port, or similar tools to provide developers with self-service capabilities, standardized templates, and golden paths for application deployment in Kubernetes.

## Lab Objectives

- Set up Backstage as an Internal Developer Platform
- Create software templates for common application patterns
- Integrate with Kubernetes clusters
- Implement self-service workflows
- Add catalog discovery and documentation
- Create custom plugins
- Integrate with CI/CD pipelines

## Prerequisites

- Kubernetes cluster (v1.27+)
- kubectl configured
- Node.js 18+ and yarn
- PostgreSQL database
- GitHub/GitLab account for SCM integration

## Duration

120-150 minutes

## Lab Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│                   Internal Developer Platform                         │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Backstage Frontend (React)                                     │  │
│  │  ┌──────────┬──────────┬──────────┬──────────┬──────────────┐  │  │
│  │  │ Software │ Docs     │ Tech     │ API      │ Kubernetes   │  │  │
│  │  │ Catalog  │ Portal   │ Radar    │ Docs     │ Plugin       │  │  │
│  │  └──────────┴──────────┴──────────┴──────────┴──────────────┘  │  │
│  └──────────────────────────────────────────────────────────────────  │
│                             ▲                                         │
│                             │ REST API                                │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Backstage Backend       │                                       │ │
│  │  ┌──────────────────────┴───────────────────────────────────┐  │ │
│  │  │ Core Services                                             │  │ │
│  │  │  - Catalog          - Scaffolder       - TechDocs        │  │ │
│  │  │  - Auth              - Search           - Kubernetes      │  │ │
│  │  │  - Permissions      - Proxy             - CI/CD           │  │ │
│  │  └───────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                             ▲                                         │
│                             │                                         │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Integrations            │                                       │ │
│  │  ┌──────────┬────────────┴───┬───────────┬────────────────────┐ │ │
│  │  │ GitHub/  │ Kubernetes     │ ArgoCD    │ Vault/Secrets      │ │ │
│  │  │ GitLab   │ Clusters       │           │                    │ │ │
│  │  │          │                │           │                    │ │ │
│  │  │ - SCM    │ - Multiple     │ - Deploy  │ - API keys         │ │ │
│  │  │ - CI/CD  │   clusters     │ - Sync    │ - DB creds         │ │ │
│  │  │ - Issues │ - Resources    │ - Status  │ - Certificates     │ │ │
│  │  └──────────┴────────────────┴───────────┴────────────────────┘ │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                                                                       │
│  Developer Workflows:                                                 │
│  1. Browse catalog → Discover APIs, components, docs                 │
│  2. Create from template → Scaffolder generates code + infra          │
│  3. Auto-provision → K8s namespace, ArgoCD app, CI pipeline          │
│  4. Self-service → Deploy, scale, manage without ops team            │
└──────────────────────────────────────────────────────────────────────┘
```

## Setup

### Step 1: Install Backstage

> **What:** Install Backstage.
> **Why:** This lays the foundation for an internal developer platform before you add templates and self-service.


```bash
# Create Backstage app
npx @backstage/create-app@latest

# Follow prompts:
# - App name: internal-developer-platform
# - Database: PostgreSQL

cd internal-developer-platform

# Install dependencies
yarn install

# Configure PostgreSQL
# Edit app-config.yaml
cat <<EOF >> app-config.yaml
backend:
  database:
    client: pg
    connection:
      host: postgres.backstage.svc.cluster.local
      port: 5432
      user: backstage
      password: \${POSTGRES_PASSWORD}
      database: backstage
  cors:
    origin: http://localhost:3000
    methods: [GET, HEAD, PATCH, POST, PUT, DELETE]
    credentials: true

catalog:
  import:
    entityFilename: catalog-info.yaml
    pullRequestBranchName: backstage-integration
  rules:
    - allow: [Component, System, API, Resource, Location, User, Group]
  locations:
    # Load catalog from GitHub
    - type: url
      target: https://github.com/YOUR_ORG/backstage-catalog/blob/main/catalog-info.yaml
      rules:
        - allow: [Component, System, API, Location]

# Kubernetes integration
kubernetes:
  serviceLocatorMethod:
    type: 'multiTenant'
  clusterLocatorMethods:
    - type: 'config'
      clusters:
        - url: https://kubernetes.default.svc
          name: production
          authProvider: 'serviceAccount'
          skipTLSVerify: false
          skipMetricsLookup: false
        - url: https://staging-k8s-api.example.com
          name: staging
          authProvider: 'serviceAccount'
          serviceAccountToken: \${K8S_STAGING_TOKEN}
EOF
```

### Step 2: Deploy PostgreSQL

> **What:** Deploy PostgreSQL.
> **Why:** This lays the foundation for an internal developer platform before you add templates and self-service.


```bash
# Create namespace
kubectl create namespace backstage

# Deploy PostgreSQL
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: postgres
  namespace: backstage
spec:
  serviceName: postgres
  replicas: 1
  selector:
    matchLabels:
      app: postgres
  template:
    metadata:
      labels:
        app: postgres
    spec:
      containers:
      - name: postgres
        image: postgres:15
        ports:
        - containerPort: 5432
        env:
        - name: POSTGRES_DB
          value: backstage
        - name: POSTGRES_USER
          value: backstage
        - name: POSTGRES_PASSWORD
          valueFrom:
            secretKeyRef:
              name: postgres-secrets
              key: password
        volumeMounts:
        - name: data
          mountPath: /var/lib/postgresql/data
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 10Gi
---
apiVersion: v1
kind: Service
metadata:
  name: postgres
  namespace: backstage
spec:
  selector:
    app: postgres
  ports:
  - port: 5432
  clusterIP: None
---
apiVersion: v1
kind: Secret
metadata:
  name: postgres-secrets
  namespace: backstage
stringData:
  password: "securepassword123"
EOF
```

## Software Templates

### Step 3: Create Service Template

> **What:** Create Service Template.
> **Why:** This lays the foundation for an internal developer platform before you add templates and self-service.


```bash
# Create template directory
mkdir -p templates/nodejs-service

# Create template manifest
cat <<'EOF' > templates/nodejs-service/template.yaml
apiVersion: scaffolder.backstage.io/v1beta3
kind: Template
metadata:
  name: nodejs-service
  title: Node.js Microservice
  description: Create a production-ready Node.js microservice with Kubernetes manifests
  tags:
    - nodejs
    - microservice
    - express
spec:
  owner: platform-team
  type: service
  
  parameters:
    - title: Service Information
      required:
        - name
        - description
        - owner
      properties:
        name:
          title: Service Name
          type: string
          description: Unique name for the service
          pattern: '^[a-z0-9-]+$'
          ui:field: EntityNamePicker
        description:
          title: Description
          type: string
          description: Brief description of the service
        owner:
          title: Owner
          type: string
          description: Team or individual owning this service
          ui:field: OwnerPicker
          ui:options:
            catalogFilter:
              kind: Group
    
    - title: Technical Configuration
      required:
        - port
        - replicas
      properties:
        port:
          title: Port
          type: number
          description: Port number for the service
          default: 3000
          enum: [3000, 8080, 8000]
        replicas:
          title: Replicas
          type: number
          description: Number of pod replicas
          default: 2
          minimum: 1
          maximum: 10
        database:
          title: Database
          type: string
          description: Database type (if needed)
          enum:
            - none
            - postgres
            - mongodb
            - mysql
          default: none
    
    - title: Environment
      required:
        - environment
      properties:
        environment:
          title: Target Environment
          type: string
          description: Deployment environment
          enum:
            - development
            - staging
            - production
          default: development

  steps:
    - id: fetch-base
      name: Fetch Base Template
      action: fetch:template
      input:
        url: ./skeleton
        values:
          name: ${{ parameters.name }}
          description: ${{ parameters.description }}
          owner: ${{ parameters.owner }}
          port: ${{ parameters.port }}
          replicas: ${{ parameters.replicas }}
          database: ${{ parameters.database }}
    
    - id: publish
      name: Publish to GitHub
      action: publish:github
      input:
        allowedHosts: ['github.com']
        description: ${{ parameters.description }}
        repoUrl: github.com?owner=YOUR_ORG&repo=${{ parameters.name }}
        defaultBranch: main
        repoVisibility: private
    
    - id: create-argocd-app
      name: Create ArgoCD Application
      action: argocd:create-app
      input:
        name: ${{ parameters.name }}
        namespace: ${{ parameters.environment }}
        repoUrl: ${{ steps.publish.output.remoteUrl }}
        path: kubernetes/
        project: default
        destination:
          server: https://kubernetes.default.svc
          namespace: ${{ parameters.environment }}
    
    - id: register
      name: Register Component
      action: catalog:register
      input:
        repoContentsUrl: ${{ steps.publish.output.repoContentsUrl }}
        catalogInfoPath: '/catalog-info.yaml'
  
  output:
    links:
      - title: Repository
        url: ${{ steps.publish.output.remoteUrl }}
      - title: ArgoCD
        url: https://argocd.example.com/applications/${{ parameters.name }}
      - title: Open in catalog
        icon: catalog
        entityRef: ${{ steps.register.output.entityRef }}
EOF

# Create skeleton files
mkdir -p templates/nodejs-service/skeleton

cat <<'EOF' > templates/nodejs-service/skeleton/catalog-info.yaml
apiVersion: backstage.io/v1alpha1
kind: Component
metadata:
  name: ${{ values.name }}
  description: ${{ values.description }}
  annotations:
    github.com/project-slug: YOUR_ORG/${{ values.name }}
    backstage.io/kubernetes-id: ${{ values.name }}
    argocd/app-name: ${{ values.name }}
  tags:
    - nodejs
    - microservice
  links:
    - url: https://github.com/YOUR_ORG/${{ values.name }}
      title: GitHub Repository
      icon: github
spec:
  type: service
  lifecycle: experimental
  owner: ${{ values.owner }}
  providesApis:
    - ${{ values.name }}-api
EOF

cat <<'EOF' > templates/nodejs-service/skeleton/package.json
{
  "name": "${{ values.name }}",
  "version": "1.0.0",
  "description": "${{ values.description }}",
  "main": "src/index.js",
  "scripts": {
    "start": "node src/index.js",
    "dev": "nodemon src/index.js",
    "test": "jest"
  },
  "dependencies": {
    "express": "^4.18.2",
    "prom-client": "^15.1.0"
  },
  "devDependencies": {
    "nodemon": "^3.0.2",
    "jest": "^29.7.0"
  }
}
EOF

cat <<'EOF' > templates/nodejs-service/skeleton/src/index.js
const express = require('express');
const promClient = require('prom-client');

const app = express();
const PORT = process.env.PORT || ${{ values.port }};

// Prometheus metrics
const register = new promClient.Registry();
promClient.collectDefaultMetrics({ register });

const httpRequestDuration = new promClient.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Duration of HTTP requests in seconds',
  labelNames: ['method', 'route', 'status_code'],
  registers: [register]
});

// Middleware
app.use(express.json());
app.use((req, res, next) => {
  const start = Date.now();
  res.on('finish', () => {
    const duration = (Date.now() - start) / 1000;
    httpRequestDuration.labels(req.method, req.route?.path || req.path, res.statusCode).observe(duration);
  });
  next();
});

// Routes
app.get('/health', (req, res) => {
  res.json({ status: 'healthy' });
});

app.get('/ready', (req, res) => {
  res.json({ status: 'ready' });
});

app.get('/metrics', async (req, res) => {
  res.set('Content-Type', register.contentType);
  res.end(await register.metrics());
});

app.get('/api/hello', (req, res) => {
  res.json({ message: 'Hello from ${{ values.name }}!' });
});

app.listen(PORT, () => {
  console.log(\`${{ values.name }} listening on port \${PORT}\`);
});
EOF

mkdir -p templates/nodejs-service/skeleton/kubernetes

cat <<'EOF' > templates/nodejs-service/skeleton/kubernetes/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${{ values.name }}
  labels:
    app: ${{ values.name }}
spec:
  replicas: ${{ values.replicas }}
  selector:
    matchLabels:
      app: ${{ values.name }}
  template:
    metadata:
      labels:
        app: ${{ values.name }}
    spec:
      containers:
      - name: app
        image: YOUR_REGISTRY/${{ values.name }}:latest
        ports:
        - containerPort: ${{ values.port }}
          name: http
        env:
        - name: PORT
          value: "${{ values.port }}"
        - name: NODE_ENV
          value: "production"
        livenessProbe:
          httpGet:
            path: /health
            port: http
          initialDelaySeconds: 30
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: http
          initialDelaySeconds: 5
          periodSeconds: 5
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 500m
            memory: 512Mi
---
apiVersion: v1
kind: Service
metadata:
  name: ${{ values.name }}
spec:
  selector:
    app: ${{ values.name }}
  ports:
  - port: 80
    targetPort: http
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: ${{ values.name }}
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - ${{ values.name }}.example.com
    secretName: ${{ values.name }}-tls
  rules:
  - host: ${{ values.name }}.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: ${{ values.name }}
            port:
              number: 80
---
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: ${{ values.name }}
spec:
  selector:
    matchLabels:
      app: ${{ values.name }}
  endpoints:
  - port: http
    path: /metrics
    interval: 30s
EOF
```

### Step 4: Add Kubernetes Plugin

> **What:** Add Kubernetes Plugin.
> **Why:** This lays the foundation for an internal developer platform before you add templates and self-service.


```bash
# Install Kubernetes plugin
yarn --cwd packages/app add @backstage/plugin-kubernetes

# Configure plugin (edit packages/app/src/components/catalog/EntityPage.tsx)
cat <<'EOF' >> packages/app/src/components/catalog/EntityPage.tsx
import { EntityKubernetesContent } from '@backstage/plugin-kubernetes';

const serviceEntityPage = (
  <EntityLayout>
    {/* ... existing tabs ... */}
    
    <EntityLayout.Route path="/kubernetes" title="Kubernetes">
      <EntityKubernetesContent refreshIntervalMs={30000} />
    </EntityLayout.Route>
  </EntityLayout>
);
EOF

# Add backend plugin
yarn --cwd packages/backend add @backstage/plugin-kubernetes-backend

# Configure backend (packages/backend/src/plugins/kubernetes.ts)
cat <<'EOF' > packages/backend/src/plugins/kubernetes.ts
import { KubernetesBuilder } from '@backstage/plugin-kubernetes-backend';
import { Router } from 'express';
import { PluginEnvironment } from '../types';

export default async function createPlugin(
  env: PluginEnvironment,
): Promise<Router> {
  const { router } = await KubernetesBuilder.createBuilder({
    logger: env.logger,
    config: env.config,
  }).build();
  return router;
}
EOF
```

## Deploy Backstage

### Step 5: Build and Deploy to Kubernetes

> **What:** Build and Deploy to Kubernetes.
> **Why:** This lays the foundation for an internal developer platform before you add templates and self-service.


```bash
# Build Backstage
yarn tsc
yarn build:backend

# Create Docker image
cat <<'EOF' > packages/backend/Dockerfile
FROM node:18-bookworm-slim

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && \
    apt-get install -y --no-install-recommends python3 g++ build-essential && \
    yarn config set python /usr/bin/python3

USER node
WORKDIR /app

COPY --chown=node:node yarn.lock package.json packages/backend/dist/skeleton.tar.gz ./
RUN tar xzf skeleton.tar.gz && rm skeleton.tar.gz

RUN --mount=type=cache,target=/home/node/.cache/yarn,sharing=locked,uid=1000,gid=1000 \
    yarn install --frozen-lockfile --production --network-timeout 300000

COPY --chown=node:node packages/backend/dist/bundle.tar.gz app-config*.yaml ./
RUN tar xzf bundle.tar.gz && rm bundle.tar.gz

CMD ["node", "packages/backend", "--config", "app-config.yaml"]
EOF

# Build and push
yarn build-image --tag YOUR_REGISTRY/backstage:latest
docker push YOUR_REGISTRY/backstage:latest

# Deploy to Kubernetes
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backstage
  namespace: backstage
spec:
  replicas: 2
  selector:
    matchLabels:
      app: backstage
  template:
    metadata:
      labels:
        app: backstage
    spec:
      serviceAccountName: backstage
      containers:
      - name: backstage
        image: YOUR_REGISTRY/backstage:latest
        imagePullPolicy: Always
        ports:
        - containerPort: 7007
          name: http
        env:
        - name: POSTGRES_PASSWORD
          valueFrom:
            secretKeyRef:
              name: postgres-secrets
              key: password
        - name: NODE_ENV
          value: production
        resources:
          requests:
            cpu: 100m
            memory: 256Mi
          limits:
            cpu: 1000m
            memory: 1Gi
---
apiVersion: v1
kind: Service
metadata:
  name: backstage
  namespace: backstage
spec:
  selector:
    app: backstage
  ports:
  - port: 80
    targetPort: 7007
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: backstage
  namespace: backstage
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - backstage.example.com
    secretName: backstage-tls
  rules:
  - host: backstage.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: backstage
            port:
              number: 80
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: backstage
  namespace: backstage
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: backstage
rules:
- apiGroups:
  - ""
  resources:
  - pods
  - services
  - configmaps
  - secrets
  verbs:
  - get
  - list
  - watch
- apiGroups:
  - apps
  resources:
  - deployments
  - replicasets
  - statefulsets
  - daemonsets
  verbs:
  - get
  - list
  - watch
- apiGroups:
  - networking.k8s.io
  resources:
  - ingresses
  verbs:
  - get
  - list
  - watch
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: backstage
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: backstage
subjects:
- kind: ServiceAccount
  name: backstage
  namespace: backstage
EOF
```

## Testing

### Step 6: Create Service from Template

> **What:** Create Service from Template.
> **Why:** This lays the foundation for an internal developer platform before you add templates and self-service.


```bash
# Access Backstage
open https://backstage.example.com

# Navigate to Create → Choose Node.js Microservice template
# Fill in:
# - Name: hello-service
# - Description: Hello world microservice
# - Owner: platform-team
# - Port: 3000
# - Replicas: 2
# - Environment: development

# Click Create

# Verify:
# 1. GitHub repository created
# 2. ArgoCD application created
# 3. Service appears in catalog
# 4. Kubernetes resources deployed
```

## Cleanup

```bash
# Delete namespace
kubectl delete namespace backstage
```

## Key Learnings

1. **IDP benefits** - Self-service, standardization, productivity
2. **Backstage architecture** - Frontend, backend, plugins
3. **Software templates** - Golden paths for services
4. **Catalog system** - Centralized component registry
5. **Kubernetes integration** - Resource visualization
6. **Automation** - Scaffolding, provisioning, deployment
7. **Developer experience** - Reduced cognitive load

## References

- [Backstage Documentation](https://backstage.io/docs/overview/what-is-backstage)
- [Backstage Templates](https://backstage.io/docs/features/software-templates/)
- [Platform Engineering](https://platformengineering.org/)
