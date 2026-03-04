# Project 02: Multi-Cluster Platform as a Service (PaaS)

## Project Overview

Build a comprehensive Platform as a Service (PaaS) that provides developers with self-service application deployment across multiple Kubernetes clusters. This platform combines Internal Developer Platform (IDP) concepts, cost management, policy enforcement, and advanced networking to create a complete enterprise PaaS solution.

## Project Objectives

- Deploy Backstage as the frontend IDP
- Implement multi-cluster application deployment
- Integrate cost tracking and showback
- Enforce security and compliance policies
- Provide developer self-service capabilities
- Implement automated scaling and optimization
- Create observability and troubleshooting tools
- Build tenant isolation and resource quotas

## Technologies Used

- **Backstage**: Internal Developer Platform
- **ArgoCD**: Multi-cluster GitOps
- **Crossplane**: Infrastructure provisioning
- **Kyverno**: Policy enforcement
- **OpenCost**: Cost attribution
- **Cilium**: Multi-cluster networking
- **Vault**: Secrets management
- **Prometheus/Grafana**: Observability

## Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│              Multi-Cluster Platform as a Service                      │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Developer Experience Layer (Backstage IDP)                     │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Developer Portal                                          │  │  │
│  │  │  ┌────────────┬────────────┬────────────┬──────────────┐ │  │  │
│  │  │  │ App        │ Database   │ Service    │ Cost         │ │  │  │
│  │  │  │ Catalog    │ Provisioning│ Mesh      │ Visibility   │ │  │  │
│  │  │  └────────────┴────────────┴────────────┴──────────────┘ │  │  │
│  │  │  ┌─────────────────────────────────────────────────────┐ │  │  │
│  │  │  │ Software Templates (Golden Paths)                   │ │  │  │
│  │  │  │  - Microservice   - Batch Job   - ML Model          │ │  │  │
│  │  │  │  - Static Site    - API Service - Event Consumer    │ │  │  │
│  │  │  └─────────────────────────────────────────────────────┘ │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                             ▲                                         │
│                             │ API Gateway                             │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Control Plane           │                                       │ │
│  │  ┌───────────────────────┴──────────────────────────────────┐  │ │
│  │  │ Platform Services                                         │  │ │
│  │  │                                                            │  │ │
│  │  │ ┌──────────────────────────────────────────────────────┐ │  │ │
│  │  │ │ Multi-Cluster Orchestration (ArgoCD)                 │ │  │ │
│  │  │ │  - Cluster registry (dev, staging, prod)             │ │  │ │
│  │  │ │  - ApplicationSets for multi-cluster deployment      │ │  │ │
│  │  │ │  - Progressive delivery                              │ │  │ │
│  │  │ └──────────────────────────────────────────────────────┘ │  │ │
│  │  │                                                            │  │ │
│  │  │ ┌──────────────────────────────────────────────────────┐ │  │ │
│  │  │ │ Infrastructure Provisioning (Crossplane)             │ │  │ │
│  │  │ │  - Database instances (RDS, CloudSQL)                │ │  │ │
│  │  │ │  - Object storage (S3, GCS)                          │ │  │ │
│  │  │ │  - Message queues (SQS, Pub/Sub)                     │ │  │ │
│  │  │ │  - Caching (ElastiCache, Memorystore)                │ │  │ │
│  │  │ └──────────────────────────────────────────────────────┘ │  │ │
│  │  │                                                            │  │ │
│  │  │ ┌──────────────────────────────────────────────────────┐ │  │ │
│  │  │ │ Policy Enforcement (Kyverno)                         │ │  │ │
│  │  │ │  - Resource quotas                                   │ │  │ │
│  │  │ │  - Security policies                                 │ │  │ │
│  │  │ │  - Cost limits                                       │ │  │ │
│  │  │ │  - Compliance requirements                           │ │  │ │
│  │  │ └──────────────────────────────────────────────────────┘ │  │ │
│  │  └────────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                             ▲                                         │
│                             │                                         │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Data Plane              │                                       │ │
│  │  ┌───────────────────────┴──────────────────────────────────┐  │ │
│  │  │ Kubernetes Clusters                                       │  │ │
│  │  │                                                            │  │ │
│  │  │ ┌────────────┬────────────┬────────────┬────────────────┐ │  │ │
│  │  │ │Development │ Staging    │ Production │ Production     │ │  │ │
│  │  │ │ (us-east-1)│ (us-west-2)│ (us-east-1)│ (eu-west-1)    │ │  │ │
│  │  │ │            │            │            │                │ │  │ │
│  │  │ │ Tenant A   │ Tenant A   │ Tenant A   │ Tenant A       │ │  │ │
│  │  │ │ Tenant B   │ Tenant B   │ Tenant B   │ Tenant B       │ │  │ │
│  │  │ │ Tenant C   │ Tenant C   │ Tenant C   │ Tenant C       │ │  │ │
│  │  │ └────────────┴────────────┴────────────┴────────────────┘ │  │ │
│  │  │                                                            │  │ │
│  │  │ Each Cluster Runs:                                         │  │ │
│  │  │  - Cilium (networking)                                     │  │ │
│  │  │  - OpenCost (cost tracking)                                │  │ │
│  │  │  - Kyverno (policy enforcement)                            │  │ │
│  │  │  - External Secrets (Vault integration)                    │  │ │
│  │  │  - Prometheus (metrics)                                    │  │ │
│  │  └────────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Shared Services                                                │  │
│  │  ┌──────────────┬──────────────┬──────────────┬─────────────┐  │  │
│  │  │ Vault        │ Harbor       │ Thanos       │ Grafana     │  │  │
│  │  │ (Secrets)    │ (Registry)   │ (Metrics)    │ (Dashboards)│  │  │
│  │  └──────────────┴──────────────┴──────────────┴─────────────┘  │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                                                                       │
│  Developer Workflow:                                                  │
│  1. Browse catalog → Select template                                 │
│  2. Fill parameters → Create application                             │
│  3. Platform provisions → GitOps repo + Infrastructure + Namespaces  │
│  4. ArgoCD deploys → Multi-cluster rollout                           │
│  5. Policies enforce → Security, quotas, compliance                  │
│  6. Cost tracking → Per-app attribution and alerts                   │
└──────────────────────────────────────────────────────────────────────┘
```

## Duration

24-28 hours

## Project Structure

```
projects/08-advanced-topics/project-02-paas-platform/
├── README.md
├── platform-control-plane/
│   ├── backstage/
│   │   ├── app-config.yaml
│   │   ├── templates/
│   │   │   ├── microservice-template/
│   │   │   ├── database-template/
│   │   │   └── batch-job-template/
│   │   ├── plugins/
│   │   │   ├── cost-plugin/
│   │   │   └── multi-cluster-plugin/
│   │   └── kubernetes/
│   │       └── deployment.yaml
│   ├── argocd/
│   │   ├── installation.yaml
│   │   ├── applicationsets/
│   │   │   ├── cluster-bootstrap.yaml
│   │   │   └── tenant-apps.yaml
│   │   └── clusters/
│   │       ├── dev-cluster.yaml
│   │       ├── staging-cluster.yaml
│   │       └── prod-cluster.yaml
│   ├── crossplane/
│   │   ├── installation.yaml
│   │   ├── providers/
│   │   │   ├── provider-aws.yaml
│   │   │   └── provider-gcp.yaml
│   │   └── compositions/
│   │       ├── database-composition.yaml
│   │       ├── storage-composition.yaml
│   │       └── messaging-composition.yaml
│   └── vault/
│       ├── installation.yaml
│       └── policies/
├── cluster-infrastructure/
│   ├── cilium/
│   │   └── values.yaml
│   ├── kyverno/
│   │   ├── installation.yaml
│   │   └── policies/
│   │       ├── tenant-quotas.yaml
│   │       ├── security-policies.yaml
│   │       └── cost-limits.yaml
│   ├── opencost/
│   │   └── values.yaml
│   └── external-secrets/
│       └── values.yaml
├── tenant-templates/
│   ├── namespace-template.yaml
│   ├── rbac-template.yaml
│   ├── network-policy-template.yaml
│   └── resource-quota-template.yaml
├── observability/
│   ├── thanos/
│   ├── grafana/
│   │   └── dashboards/
│   │       ├── platform-overview.json
│   │       ├── cost-dashboard.json
│   │       └── tenant-dashboard.json
│   └── prometheus/
│       └── rules/
└── automation/
    ├── tenant-provisioning/
    └── cost-optimization/
```

## Implementation Steps

### Phase 1: Control Plane Setup (7 hours)

#### Step 1: Deploy Management Cluster Infrastructure

```bash
# Create management cluster namespace
kubectl create namespace platform-system

# Install ArgoCD for multi-cluster management
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# Configure ArgoCD with HA
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: argocd-cmd-params-cm
  namespace: argocd
data:
  application.namespaces: "*"
  server.insecure: "true"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: argocd-server
  namespace: argocd
spec:
  replicas: 3
EOF

# Install Crossplane for infrastructure provisioning
helm repo add crossplane-stable https://charts.crossplane.io/stable
helm repo update

helm install crossplane \
  crossplane-stable/crossplane \
  --namespace crossplane-system \
  --create-namespace \
  --set args='{--enable-composition-revisions}' \
  --set metrics.enabled=true

# Wait for Crossplane
kubectl wait --for=condition=Available deployment/crossplane -n crossplane-system --timeout=300s

# Install AWS provider
cat <<EOF | kubectl apply -f -
apiVersion: pkg.crossplane.io/v1
kind: Provider
metadata:
  name: provider-aws
spec:
  package: xpkg.upbound.io/upbound/provider-aws:v0.41.0
---
apiVersion: pkg.crossplane.io/v1
kind: ProviderConfig
metadata:
  name: default
spec:
  credentials:
    source: Secret
    secretRef:
      namespace: crossplane-system
      name: aws-creds
      key: creds
EOF

# Create AWS credentials
kubectl create secret generic aws-creds \
  -n crossplane-system \
  --from-literal=creds="[default]
aws_access_key_id = YOUR_ACCESS_KEY
aws_secret_access_key = YOUR_SECRET_KEY"
```

#### Step 2: Deploy Backstage Internal Developer Platform

```bash
# Create Backstage configuration
cat <<'EOF' > backstage-app-config.yaml
app:
  title: Enterprise PaaS Platform
  baseUrl: https://platform.example.com

organization:
  name: Platform Engineering

backend:
  baseUrl: https://platform.example.com
  listen:
    port: 7007
  database:
    client: pg
    connection:
      host: ${POSTGRES_HOST}
      port: 5432
      user: ${POSTGRES_USER}
      password: ${POSTGRES_PASSWORD}
      database: backstage
  
  cors:
    origin: https://platform.example.com
    credentials: true

auth:
  providers:
    github:
      development:
        clientId: ${AUTH_GITHUB_CLIENT_ID}
        clientSecret: ${AUTH_GITHUB_CLIENT_SECRET}

catalog:
  import:
    entityFilename: catalog-info.yaml
  rules:
    - allow: [Component, System, API, Resource, Location, User, Group, Template]
  locations:
    - type: url
      target: https://github.com/YOUR_ORG/platform-catalog/blob/main/all.yaml

# Multi-cluster Kubernetes plugin
kubernetes:
  serviceLocatorMethod:
    type: 'multiTenant'
  clusterLocatorMethods:
    - type: 'config'
      clusters:
        - url: https://dev-k8s-api.example.com
          name: development
          authProvider: 'serviceAccount'
          skipTLSVerify: false
          caData: ${K8S_DEV_CA}
          serviceAccountToken: ${K8S_DEV_TOKEN}
        - url: https://staging-k8s-api.example.com
          name: staging
          authProvider: 'serviceAccount'
          caData: ${K8S_STAGING_CA}
          serviceAccountToken: ${K8S_STAGING_TOKEN}
        - url: https://prod-k8s-api.example.com
          name: production
          authProvider: 'serviceAccount'
          caData: ${K8S_PROD_CA}
          serviceAccountToken: ${K8S_PROD_TOKEN}

# ArgoCD integration
argocd:
  appLocatorMethods:
    - type: 'config'
      instances:
        - name: production
          url: https://argocd.example.com
          token: ${ARGOCD_AUTH_TOKEN}

# Cost management plugin
costInsights:
  engineerCost: 200000
  products:
    development:
      name: Development
      icon: DevIcon
    staging:
      name: Staging
      icon: StagingIcon
    production:
      name: Production
      icon: ProdIcon
  metrics:
    - kind: COST_TOTAL
      name: Monthly Cost
    - kind: COST_RATIO
      name: Cost per Service
EOF

# Deploy Backstage
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backstage
  namespace: platform-system
spec:
  replicas: 3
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
        ports:
        - containerPort: 7007
        envFrom:
        - secretRef:
            name: backstage-secrets
        volumeMounts:
        - name: app-config
          mountPath: /app/app-config.yaml
          subPath: app-config.yaml
      volumes:
      - name: app-config
        configMap:
          name: backstage-config
---
apiVersion: v1
kind: Service
metadata:
  name: backstage
  namespace: platform-system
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
  namespace: platform-system
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - platform.example.com
    secretName: backstage-tls
  rules:
  - host: platform.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: backstage
            port:
              number: 80
EOF
```

### Phase 2: Software Templates (6 hours)

#### Step 3: Create Microservice Template

```bash
# Create comprehensive microservice template
cat <<'EOF' > templates/microservice/template.yaml
apiVersion: scaffolder.backstage.io/v1beta3
kind: Template
metadata:
  name: microservice-multi-cluster
  title: Multi-Cluster Microservice
  description: Deploy a microservice to multiple clusters with cost tracking
  tags:
    - microservice
    - multi-cluster
    - recommended
spec:
  owner: platform-team
  type: service
  
  parameters:
    - title: Service Information
      required:
        - name
        - owner
        - tenant
      properties:
        name:
          title: Service Name
          type: string
          description: Name of the microservice
          pattern: '^[a-z0-9-]+$'
        owner:
          title: Owner
          type: string
          ui:field: OwnerPicker
        tenant:
          title: Tenant
          type: string
          description: Organization/team tenant
          enum:
            - team-a
            - team-b
            - team-c
        description:
          title: Description
          type: string
    
    - title: Technical Configuration
      required:
        - language
        - port
      properties:
        language:
          title: Language/Framework
          type: string
          enum:
            - nodejs-express
            - python-fastapi
            - go-gin
            - java-springboot
          enumNames:
            - Node.js (Express)
            - Python (FastAPI)
            - Go (Gin)
            - Java (Spring Boot)
        port:
          title: Service Port
          type: number
          default: 8080
        database:
          title: Database Required
          type: boolean
          default: false
        databaseType:
          title: Database Type
          type: string
          enum:
            - postgresql
            - mysql
            - mongodb
          dependencies:
            database:
              const: true
        cache:
          title: Cache Required
          type: boolean
          default: false
        storage:
          title: Object Storage Required
          type: boolean
          default: false
    
    - title: Deployment Configuration
      required:
        - environments
      properties:
        environments:
          title: Target Environments
          type: array
          items:
            type: string
            enum:
              - development
              - staging
              - production
          uniqueItems: true
          minItems: 1
          default: ["development"]
        replicas:
          title: Production Replicas
          type: number
          minimum: 2
          maximum: 20
          default: 3
        autoscaling:
          title: Enable Autoscaling
          type: boolean
          default: true
        minReplicas:
          title: Min Replicas
          type: number
          default: 2
          dependencies:
            autoscaling:
              const: true
        maxReplicas:
          title: Max Replicas
          type: number
          default: 10
          dependencies:
            autoscaling:
              const: true
    
    - title: Cost Management
      properties:
        costCenter:
          title: Cost Center
          type: string
          description: For cost allocation
        monthlyBudget:
          title: Monthly Budget (USD)
          type: number
          description: Alert when exceeded

  steps:
    # Step 1: Fetch template
    - id: fetch-base
      name: Fetch Base Template
      action: fetch:template
      input:
        url: ./skeleton
        values:
          name: ${{ parameters.name }}
          owner: ${{ parameters.owner }}
          tenant: ${{ parameters.tenant }}
          language: ${{ parameters.language }}
          port: ${{ parameters.port }}
    
    # Step 2: Create GitHub repository
    - id: publish
      name: Publish to GitHub
      action: publish:github
      input:
        allowedHosts: ['github.com']
        description: ${{ parameters.description }}
        repoUrl: github.com?owner=YOUR_ORG&repo=${{ parameters.name }}
        repoVisibility: private
        defaultBranch: main
    
    # Step 3: Provision infrastructure with Crossplane
    - id: create-infrastructure
      name: Provision Infrastructure
      action: catalog:write
      input:
        entity:
          apiVersion: backstage.io/v1alpha1
          kind: Resource
          metadata:
            name: ${{ parameters.name }}-infra
            annotations:
              crossplane.io/claim-ref: ${{ parameters.name }}
          spec:
            type: infrastructure
            owner: ${{ parameters.owner }}
    
    - id: database-provision
      name: Provision Database
      action: crossplane:create
      if: ${{ parameters.database }}
      input:
        apiVersion: database.example.com/v1alpha1
        kind: PostgreSQLInstance
        metadata:
          name: ${{ parameters.name }}-db
        spec:
          parameters:
            size: small
            version: "15"
          compositionSelector:
            matchLabels:
              provider: aws
    
    # Step 4: Create multi-cluster ArgoCD ApplicationSet
    - id: create-argocd-apps
      name: Create ArgoCD ApplicationSet
      action: argocd:create-applicationset
      input:
        name: ${{ parameters.name }}
        generators:
          - list:
              elements: ${{ parameters.environments | json }}
        template:
          metadata:
            name: '${{ parameters.tenant }}-${{ parameters.name }}-{{element}}'
            namespace: argocd
          spec:
            project: ${{ parameters.tenant }}
            source:
              repoURL: ${{ steps.publish.output.remoteUrl }}
              targetRevision: main
              path: kubernetes/{{element}}
            destination:
              server: '{{cluster}}'
              namespace: ${{ parameters.tenant }}-${{ parameters.name }}
            syncPolicy:
              automated:
                prune: true
                selfHeal: true
              syncOptions:
                - CreateNamespace=true
    
    # Step 5: Apply cost tracking labels
    - id: setup-cost-tracking
      name: Setup Cost Tracking
      action: kubernetes:apply
      input:
        manifestPath: cost-tracking.yaml
        values:
          name: ${{ parameters.name }}
          tenant: ${{ parameters.tenant }}
          costCenter: ${{ parameters.costCenter }}
          monthlyBudget: ${{ parameters.monthlyBudget }}
    
    # Step 6: Register in catalog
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
      - title: ArgoCD Applications
        url: https://argocd.example.com/applications?search=${{ parameters.name }}
      - title: Cost Dashboard
        url: https://platform.example.com/cost-insights?service=${{ parameters.name }}
      - title: Catalog Entry
        icon: catalog
        entityRef: ${{ steps.register.output.entityRef }}
EOF

# Create skeleton files for template
mkdir -p templates/microservice/skeleton/{kubernetes/{development,staging,production},src}

# Kubernetes manifests (example for production)
cat <<'EOF' > templates/microservice/skeleton/kubernetes/production/deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${{ values.name }}
  labels:
    app: ${{ values.name }}
    tenant: ${{ values.tenant }}
    cost-center: ${{ values.costCenter }}
spec:
  replicas: ${{ values.replicas }}
  selector:
    matchLabels:
      app: ${{ values.name }}
  template:
    metadata:
      labels:
        app: ${{ values.name }}
        tenant: ${{ values.tenant }}
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "${{ values.port }}"
    spec:
      serviceAccountName: ${{ values.name }}
      containers:
      - name: app
        image: YOUR_REGISTRY/${{ values.name }}:latest
        ports:
        - containerPort: ${{ values.port }}
          name: http
        env:
        - name: PORT
          value: "${{ values.port }}"
        - name: ENVIRONMENT
          value: "production"
        {% if values.database %}
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: ${{ values.name }}-db-credentials
              key: url
        {% endif %}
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
            memory: 256Mi
          limits:
            cpu: 1000m
            memory: 1Gi
---
{% if values.autoscaling %}
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: ${{ values.name }}
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: ${{ values.name }}
  minReplicas: ${{ values.minReplicas }}
  maxReplicas: ${{ values.maxReplicas }}
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
{% endif %}
EOF
```

### Phase 3: Multi-Tenant Policies (5 hours)

#### Step 4: Implement Tenant Isolation with Kyverno

```bash
# Install Kyverno on all clusters
helm install kyverno kyverno/kyverno \
  --namespace kyverno \
  --create-namespace \
  --set replicaCount=3

# Create tenant quota policy
cat <<EOF | kubectl apply -f -
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: tenant-resource-quotas
  annotations:
    policies.kyverno.io/title: Enforce Tenant Resource Quotas
    policies.kyverno.io/description: Automatically create resource quotas for tenant namespaces
spec:
  rules:
  - name: generate-quota
    match:
      any:
      - resources:
          kinds:
          - Namespace
          selector:
            matchLabels:
              tenant: "*"
    generate:
      apiVersion: v1
      kind: ResourceQuota
      name: tenant-quota
      namespace: "{{request.object.metadata.name}}"
      synchronize: true
      data:
        spec:
          hard:
            requests.cpu: "{{request.object.metadata.labels.\"quota.cpu\" || '10'}}"
            requests.memory: "{{request.object.metadata.labels.\"quota.memory\" || '20Gi'}}"
            requests.storage: "{{request.object.metadata.labels.\"quota.storage\" || '100Gi'}}"
            persistentvolumeclaims: "10"
            services.loadbalancers: "2"
EOF

# Cost limit policy
cat <<EOF | kubectl apply -f -
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: cost-limit-validation
  annotations:
    policies.kyverno.io/title: Validate Cost Limits
    policies.kyverno.io/description: Prevent deployments that exceed cost budgets
spec:
  validationFailureAction: enforce
  background: false
  rules:
  - name: check-cost-budget
    match:
      any:
      - resources:
          kinds:
          - Deployment
          - StatefulSet
    preconditions:
      all:
      - key: "{{request.object.metadata.annotations.\"cost.monthly-budget\" || '0'}}"
        operator: GreaterThan
        value: 0
    validate:
      message: >-
        Estimated monthly cost exceeds budget. 
        Estimated: {{request.object.metadata.annotations."cost.estimated-monthly"}}, 
        Budget: {{request.object.metadata.annotations."cost.monthly-budget"}}
      deny:
        conditions:
          any:
          - key: "{{request.object.metadata.annotations.\"cost.estimated-monthly\" || '0'}}"
            operator: GreaterThan
            value: "{{request.object.metadata.annotations.\"cost.monthly-budget\"}}"
EOF

# Security baseline policy
cat <<EOF | kubectl apply -f -
apiVersion: kyverno.io/v1
kind: ClusterPolicy
metadata:
  name: tenant-security-baseline
spec:
  validationFailureAction: enforce
  background: true
  rules:
  - name: require-security-context
    match:
      any:
      - resources:
          kinds:
          - Pod
    validate:
      message: "Pods must run as non-root with read-only root filesystem"
      pattern:
        spec:
          securityContext:
            runAsNonRoot: true
          containers:
          - securityContext:
              allowPrivilegeEscalation: false
              readOnlyRootFilesystem: true
              capabilities:
                drop:
                - ALL
EOF
```

### Phase 4: Cost Management Integration (4 hours)

#### Step 5: Deploy OpenCost with Multi-Tenant Attribution

```bash
# Install OpenCost on each cluster
helm install opencost opencost/opencost \
  --namespace opencost \
  --create-namespace \
  --set opencost.exporter.defaultClusterId=production \
  --set opencost.prometheus.existingPrometheusUrl=http://prometheus-server:80

# Create cost allocation script
cat <<'EOF' > cost-allocation.sh
#!/bin/bash
set -euo pipefail

OPENCOST_URL="http://opencost.opencost:9003"
GRAFANA_URL="https://grafana.example.com"

# Get cost by tenant
for TENANT in team-a team-b team-c; do
  COST=$(curl -s "${OPENCOST_URL}/allocation/compute?window=30d&aggregate=label:tenant&filter=tenant:${TENANT}" | \
    jq -r '.data[0].totalCost')
  
  # Check against budget
  BUDGET=$(kubectl get configmap tenant-budgets -o jsonpath="{.data.${TENANT}}")
  
  if (( $(echo "$COST > $BUDGET" | bc -l) )); then
    # Alert team
    curl -X POST https://hooks.slack.com/services/YOUR/WEBHOOK \
      -d "{\"text\": \"⚠️ Team ${TENANT} exceeded monthly budget! Cost: \$${COST}, Budget: \$${BUDGET}\"}"
  fi
  
  # Update dashboard annotation
  curl -X POST "${GRAFANA_URL}/api/annotations" \
    -H "Authorization: Bearer ${GRAFANA_TOKEN}" \
    -d "{
      \"text\": \"Monthly cost for ${TENANT}: \$${COST}\",
      \"tags\": [\"cost\", \"${TENANT}\"]
    }"
done
EOF

# Schedule as CronJob
kubectl apply -f - <<EOF
apiVersion: batch/v1
kind: CronJob
metadata:
  name: cost-allocation-report
  namespace: platform-system
spec:
  schedule: "0 9 * * *"  # Daily at 9 AM
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: reporter
            image: curlimages/curl:latest
            command:
            - /bin/sh
            - /scripts/cost-allocation.sh
            volumeMounts:
            - name: script
              mountPath: /scripts
          volumes:
          - name: script
            configMap:
              name: cost-scripts
              defaultMode: 0755
          restartPolicy: OnFailure
EOF
```

### Phase 5: Observability (2 hours)

#### Step 6: Deploy Platform Dashboards

```bash
# Create comprehensive platform dashboard
cat <<'EOF' > platform-dashboard.json
{
  "title": "Multi-Cluster PaaS Platform",
  "panels": [
    {
      "id": 1,
      "title": "Active Services by Tenant",
      "targets": [{
        "expr": "count(kube_deployment_labels{label_tenant=~'.+'}) by (label_tenant)"
      }],
      "type": "piechart"
    },
    {
      "id": 2,
      "title": "Cost by Tenant (Monthly)",
      "targets": [{
        "expr": "sum(node_total_hourly_cost) by (tenant) * 730"
      }],
      "type": "bargauge"
    },
    {
      "id": 3,
      "title": "Resource Utilization",
      "targets": [{
        "expr": "sum(kube_pod_container_resource_requests{resource='cpu'}) / sum(kube_node_status_allocatable{resource='cpu'})",
        "legendFormat": "CPU"
      }, {
        "expr": "sum(kube_pod_container_resource_requests{resource='memory'}) / sum(kube_node_status_allocatable{resource='memory'})",
        "legendFormat": "Memory"
      }],
      "type": "gauge"
    },
    {
      "id": 4,
      "title": "Deployments per Cluster",
      "targets": [{
        "expr": "count(argocd_app_info{sync_status='Synced'}) by (dest_server)"
      }],
      "type": "stat"
    },
    {
      "id": 5,
      "title": "Policy Violations",
      "targets": [{
        "expr": "sum(kyverno_policy_results_total{rule_result='fail'}) by (policy_name)"
      }],
      "type": "table"
    }
  ]
}
EOF

kubectl create configmap platform-dashboard \
  -n monitoring \
  --from-file=dashboard.json=platform-dashboard.json \
  --dry-run=client -o yaml | \
  kubectl label -f - grafana_dashboard=1 --local -o yaml | \
  kubectl apply -f -
```

## Testing

### Deploy Sample Application

```bash
# Use Backstage UI to create new microservice
# Or use API:

curl -X POST https://platform.example.com/api/scaffolder/v2/tasks \
  -H "Content-Type: application/json" \
  -d '{
    "templateRef": "template:default/microservice-multi-cluster",
    "values": {
      "name": "demo-api",
      "owner": "team-a",
      "tenant": "team-a",
      "description": "Demo API service",
      "language": "nodejs-express",
      "port": 3000,
      "database": true,
      "databaseType": "postgresql",
      "environments": ["development", "staging", "production"],
      "replicas": 3,
      "autoscaling": true,
      "minReplicas": 2,
      "maxReplicas": 10,
      "costCenter": "CC-123",
      "monthlyBudget": 500
    }
  }'

# Verify deployment
kubectl get applications -n argocd | grep demo-api
kubectl get pods -n team-a-demo-api --context=production
```

## Cleanup

```bash
# Delete all tenant applications
kubectl delete applications -n argocd -l tenant=team-a

# Uninstall platform components
helm uninstall crossplane -n crossplane-system
helm uninstall kyverno -n kyverno
kubectl delete -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
```

## Key Learnings

1. **Platform as a Service** - Complete self-service platform
2. **Multi-tenancy** - Isolation and resource quotas
3. **Cost management** - Attribution and budget enforcement
4. **Policy enforcement** - Automated compliance
5. **Multi-cluster** - Coordinated deployment
6. **Infrastructure as Code** - Crossplane compositions
7. **Developer experience** - Golden paths and templates
8. **Observability** - Comprehensive monitoring

## References

- [Backstage](https://backstage.io/)
- [Crossplane](https://www.crossplane.io/)
- [ArgoCD ApplicationSets](https://argo-cd.readthedocs.io/en/stable/user-guide/application-set/)
- [Kyverno](https://kyverno.io/)
- [Platform Engineering](https://platformengineering.org/)
