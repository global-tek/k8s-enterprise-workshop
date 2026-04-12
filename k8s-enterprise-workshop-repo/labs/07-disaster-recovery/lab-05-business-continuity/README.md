# Lab 05: Business Continuity Automation

## Lab Overview

Implement automated business continuity processes for Kubernetes environments. This lab covers automated incident response, self-healing systems, runbook automation, service level objective (SLO) monitoring, and end-to-end business continuity planning.

## Lab Objectives

- Implement automated incident detection and response
- Configure self-healing mechanisms
- Automate runbook procedures
- Set up SLO/SLA monitoring and alerting
- Create automated failover and recovery workflows
- Implement automated communication and escalation
- Build business continuity dashboards

## Prerequisites

- Kubernetes cluster
- Prometheus and Grafana installed
- ArgoCD or similar GitOps tool
- Velero backup solution (from Lab 01)
- Slack/PagerDuty account (optional)

## Technologies Used

- **Prometheus**: Metrics and alerting
- **Alertmanager**: Alert routing
- **Argo Workflows**: Runbook automation
- **Kubernetes Operators**: Self-healing
- **Sloth**: SLO generation
- **Robusta**: Incident automation

## Lab Duration

2 hours

## Lab Structure

```
lab-05-business-continuity/
├── README.md
├── slo/
│   ├── slo-definitions.yaml
│   ├── error-budget.yaml
│   └── slo-alerts.yaml
├── automation/
│   ├── incident-response.yaml
│   ├── self-healing.yaml
│   └── runbook-workflows/
│       ├── database-recovery.yaml
│       ├── scale-up.yaml
│       └── failover.yaml
├── monitoring/
│   ├── business-metrics.yaml
│   ├── sla-dashboard.json
│   └── error-budget-dashboard.json
├── communication/
│   ├── alertmanager-config.yaml
│   ├── slack-integration.yaml
│   └── pagerduty-integration.yaml
└── recovery/
    ├── automated-recovery.yaml
    └── recovery-validation.yaml
```

## Exercise 1: SLO/SLA Definition and Monitoring (25 minutes)

### Step 1: Install Sloth for SLO Generation

> **What:** Install Sloth for SLO Generation.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
# Install Sloth
kubectl apply -f https://raw.githubusercontent.com/slok/sloth/main/deploy/kubernetes/raw/sloth.yaml

# Verify installation
kubectl get pods -n sloth-system

# Create namespace for SLO monitoring
kubectl create namespace slo-monitoring
```

### Step 2: Define Service Level Objectives

> **What:** Define Service Level Objectives.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
# Create SLO definitions
cat <<EOF | kubectl apply -f -
apiVersion: sloth.slok.dev/v1
kind: PrometheusServiceLevel
metadata:
  name: payment-service-slo
  namespace: slo-monitoring
spec:
  service: "payment-service"
  labels:
    tier: "critical"
    team: "payments"
  
  slos:
  # Availability SLO: 99.9% uptime (43 minutes downtime/month)
  - name: "availability"
    objective: 99.9
    description: "Payment service availability"
    sli:
      events:
        errorQuery: |
          sum(rate(http_requests_total{service="payment-service",code=~"5.."}[5m]))
        totalQuery: |
          sum(rate(http_requests_total{service="payment-service"}[5m]))
    alerting:
      name: PaymentServiceAvailability
      labels:
        category: "availability"
      annotations:
        summary: "Payment service SLO breach"
        runbook_url: "https://runbooks.example.com/payment-availability"
      pageAlert:
        labels:
          severity: critical
          page: "true"
      ticketAlert:
        labels:
          severity: warning
  
  # Latency SLO: 95% of requests < 500ms
  - name: "latency"
    objective: 95.0
    description: "Payment service latency"
    sli:
      events:
        errorQuery: |
          sum(rate(http_request_duration_seconds_bucket{service="payment-service",le="0.5"}[5m]))
        totalQuery: |
          sum(rate(http_request_duration_seconds_count{service="payment-service"}[5m]))
    alerting:
      name: PaymentServiceLatency
      labels:
        category: "latency"
      pageAlert:
        labels:
          severity: warning
  
  # Error Budget Alerts
  - name: "error-budget"
    objective: 99.5
    description: "Overall service quality"
    sli:
      events:
        errorQuery: |
          sum(rate(http_requests_total{service="payment-service",code=~"5.."}[5m]))
          + sum(rate(http_request_duration_seconds_bucket{service="payment-service",le="1"}[5m]))
        totalQuery: |
          sum(rate(http_requests_total{service="payment-service"}[5m]))
    alerting:
      name: ErrorBudgetExhaustion
      pageAlert:
        labels:
          severity: critical
          error_budget: "true"
      ticketAlert:
        labels:
          severity: warning
          error_budget: "true"
EOF
```

### Step 3: Configure Error Budget Tracking

> **What:** Configure Error Budget Tracking.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: error-budget-config
  namespace: slo-monitoring
data:
  budget-policy.yaml: |
    # Error budget policy
    budgets:
      payment-service:
        slo: 99.9                    # 99.9% SLO
        window: 30d                  # 30-day rolling window
        budget_minutes: 43.2         # 43.2 minutes/month allowed downtime
        
        policies:
          # 100% budget remaining - all changes allowed
          - remaining: 100
            actions:
              - deploy_major_version
              - schema_migrations
              - load_tests
          
          # 75-100% budget remaining
          - remaining: 75
            actions:
              - deploy_minor_version
              - feature_flags_enable
          
          # 50-75% budget remaining
          - remaining: 50
            actions:
              - deploy_patches_only
            restrictions:
              - no_schema_changes
              - require_approval
          
          # 25-50% budget remaining - freeze non-critical changes
          - remaining: 25
            actions:
              - hotfix_only
            restrictions:
              - change_freeze
              - engineering_lead_approval
          
          # <25% budget remaining - lockdown
          - remaining: 0
            actions:
              - emergency_fixes_only
            restrictions:
              - complete_change_freeze
              - vp_approval_required
            alerts:
              - page_oncall
              - exec_notification
EOF
```

## Exercise 2: Automated Incident Response (30 minutes)

### Step 4: Install Robusta for Incident Automation

> **What:** Install Robusta for Incident Automation.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
# Install Robusta
helm repo add robusta https://robusta-charts.storage.googleapis.com
helm repo update

# Generate Robusta config
cat <<EOF > robusta-values.yaml
sinksConfig:
- slack_sink:
    name: main_slack_sink
    api_key: xoxb-your-slack-bot-token  # Replace with your token
    slack_channel: incidents

globalConfig:
  cluster_name: production-cluster

enablePrometheusStack: false  # Using existing Prometheus

playbookRepos:
  custom_playbooks:
    url: "https://github.com/yourorg/robusta-playbooks.git"

customPlaybooks:
- triggers:
  - on_pod_crash_loop:
      restart_reason: "CrashLoopBackOff"
  actions:
  - logs_enricher: {}
  - pod_events_enricher: {}
  - create_finding:
      title: "Pod CrashLoopBackOff"
      aggregation_key: "pod_crash_loop"
  - custom_auto_remediation: {}

- triggers:
  - on_prometheus_alert:
      alert_name: HighErrorRate
  actions:
  - logs_enricher: {}
  - prometheus_enricher:
      queries:
      - query: "rate(http_requests_total{code=~'5..'}[5m])"
        label: "Error Rate"
  - auto_scale_deployment:
      scale_up_by: 2

- triggers:
  - on_prometheus_alert:
      alert_name: DatabaseConnectionFailure
  actions:
  - restart_deployment: {}
  - notify_slack:
      channel: "#incidents"
      message: "Database connection failure - restarting pods"
EOF

helm install robusta robusta/robusta \
  -f robusta-values.yaml \
  --namespace robusta \
  --create-namespace
```

### Step 5: Create Automated Runbooks

> **What:** Create Automated Runbooks.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
# Install Argo Workflows for runbook automation
kubectl create namespace argo
kubectl apply -n argo -f https://github.com/argoproj/argo-workflows/releases/download/v3.5.0/install.yaml

# Create database recovery runbook
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: WorkflowTemplate
metadata:
  name: database-recovery
  namespace: argo
spec:
  entrypoint: recover-database
  
  templates:
  - name: recover-database
    steps:
    # Step 1: Verify issue
    - - name: check-database-health
        template: health-check
    
    # Step 2: Attempt soft recovery
    - - name: restart-pods
        template: restart-database-pods
        when: "{{steps.check-database-health.outputs.result}} == unhealthy"
    
    # Step 3: Wait and recheck
    - - name: wait-for-recovery
        template: wait
        arguments:
          parameters:
          - name: duration
            value: "60"
    
    - - name: recheck-health
        template: health-check
    
    # Step 4: Escalate to restore from backup
    - - name: restore-from-backup
        template: velero-restore
        when: "{{steps.recheck-health.outputs.result}} == unhealthy"
    
    # Step 5: Notify outcome
    - - name: notify
        template: send-notification
        arguments:
          parameters:
          - name: status
            value: "{{steps.recheck-health.outputs.result}}"
  
  # Template definitions
  - name: health-check
    script:
      image: postgres:15
      command: [bash]
      source: |
        #!/bin/bash
        if pg_isready -h postgres-service -p 5432; then
          echo "healthy"
        else
          echo "unhealthy"
        fi
  
  - name: restart-database-pods
    script:
      image: bitnami/kubectl:latest
      command: [bash]
      source: |
        kubectl rollout restart statefulset postgres -n database
        kubectl rollout status statefulset postgres -n database --timeout=300s
  
  - name: wait
    inputs:
      parameters:
      - name: duration
    suspend:
      duration: "{{inputs.parameters.duration}}"
  
  - name: velero-restore
    script:
      image: velero/velero:v1.12.0
      command: [bash]
      source: |
        #!/bin/bash
        LATEST_BACKUP=$(velero backup get -l database=postgres -o name | head -1)
        velero restore create auto-recovery-$(date +%s) \
          --from-backup $LATEST_BACKUP \
          --wait
  
  - name: send-notification
    inputs:
      parameters:
      - name: status
    script:
      image: curlimages/curl:latest
      command: [sh]
      source: |
        curl -X POST https://slack.com/api/chat.postMessage \
          -H "Authorization: Bearer $SLACK_TOKEN" \
          -H "Content-Type: application/json" \
          -d '{
            "channel": "#incidents",
            "text": "Database recovery workflow completed. Status: {{inputs.parameters.status}}"
          }'
EOF
```

### Step 6: Create Auto-Scaling Runbook

> **What:** Create Auto-Scaling Runbook.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: argoproj.io/v1alpha1
kind: WorkflowTemplate
metadata:
  name: auto-scale-response
  namespace: argo
spec:
  entrypoint: scale-on-load
  arguments:
    parameters:
    - name: service
    - name: namespace
    - name: target_replicas
  
  templates:
  - name: scale-on-load
    steps:
    # Get current state
    - - name: get-current-replicas
        template: get-replicas
    
    # Scale deployment
    - - name: scale-deployment
        template: scale
        arguments:
          parameters:
          - name: replicas
            value: "{{workflow.parameters.target_replicas}}"
    
    # Wait for rollout
    - - name: wait-for-rollout
        template: wait-rollout
    
    # Validate scaling helped
    - - name: validate-metrics
        template: check-metrics
    
    # Rollback if metrics didn't improve
    - - name: rollback
        template: scale
        arguments:
          parameters:
          - name: replicas
            value: "{{steps.get-current-replicas.outputs.result}}"
        when: "{{steps.validate-metrics.outputs.result}} == failed"
  
  - name: get-replicas
    script:
      image: bitnami/kubectl:latest
      command: [bash]
      source: |
        kubectl get deployment {{workflow.parameters.service}} \
          -n {{workflow.parameters.namespace}} \
          -o jsonpath='{.spec.replicas}'
  
  - name: scale
    inputs:
      parameters:
      - name: replicas
    script:
      image: bitnami/kubectl:latest
      command: [bash]
      source: |
        kubectl scale deployment {{workflow.parameters.service}} \
          -n {{workflow.parameters.namespace}} \
          --replicas={{inputs.parameters.replicas}}
  
  - name: wait-rollout
    script:
      image: bitnami/kubectl:latest
      command: [bash]
      source: |
        kubectl rollout status deployment/{{workflow.parameters.service}} \
          -n {{workflow.parameters.namespace}} \
          --timeout=300s
  
  - name: check-metrics
    script:
      image: prom/prometheus:latest
      command: [sh]
      source: |
        # Query Prometheus to check if latency improved
        LATENCY=$(promtool query instant \
          http://prometheus:9090 \
          'histogram_quantile(0.95, rate(http_request_duration_seconds_bucket{service="{{workflow.parameters.service}}"}[5m]))')
        
        if [ $(echo "$LATENCY < 0.5" | bc) -eq 1 ]; then
          echo "success"
        else
          echo "failed"
        fi
EOF
```

## Exercise 3: Self-Healing Systems (25 minutes)

### Step 7: Implement Self-Healing with Custom Operator

> **What:** Implement Self-Healing with Custom Operator.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
# Create self-healing operator using kubebuilder pattern
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ServiceAccount
metadata:
  name: self-healing-operator
  namespace: kube-system
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: self-healing-operator
rules:
- apiGroups: [""]
  resources: ["pods", "services", "events"]
  verbs: ["get", "list", "watch", "delete"]
- apiGroups: ["apps"]
  resources: ["deployments", "statefulsets"]
  verbs: ["get", "list", "watch", "patch", "update"]
- apiGroups: ["batch"]
  resources: ["jobs"]
  verbs: ["create"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: self-healing-operator
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: self-healing-operator
subjects:
- kind: ServiceAccount
  name: self-healing-operator
  namespace: kube-system
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: self-healing-operator
  namespace: kube-system
spec:
  replicas: 1
  selector:
    matchLabels:
      app: self-healing-operator
  template:
    metadata:
      labels:
        app: self-healing-operator
    spec:
      serviceAccountName: self-healing-operator
      containers:
      - name: operator
        image: python:3.11-slim
        command:
        - python
        - -u
        - /operator.py
        volumeMounts:
        - name: operator-code
          mountPath: /operator.py
          subPath: operator.py
      volumes:
      - name: operator-code
        configMap:
          name: self-healing-operator-code
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: self-healing-operator-code
  namespace: kube-system
data:
  operator.py: |
    #!/usr/bin/env python3
    import os
    import time
    from kubernetes import client, config, watch
    
    config.load_incluster_config()
    v1 = client.CoreV1Api()
    apps_v1 = client.AppsV1Api()
    
    print("Self-healing operator started")
    
    def handle_crash_loop(pod):
        """Handle pods in CrashLoopBackOff"""
        namespace = pod.metadata.namespace
        pod_name = pod.metadata.name
        
        print(f"Detected CrashLoopBackOff: {namespace}/{pod_name}")
        
        # Get deployment/statefulset owner
        owner = pod.metadata.owner_references[0] if pod.metadata.owner_references else None
        if not owner:
            return
        
        if owner.kind == "ReplicaSet":
            # Get deployment from replicaset
            rs = apps_v1.read_namespaced_replica_set(owner.name, namespace)
            if rs.metadata.owner_references:
                deployment_name = rs.metadata.owner_references[0].name
                
                # Restart deployment
                print(f"Restarting deployment: {namespace}/{deployment_name}")
                deployment = apps_v1.read_namespaced_deployment(deployment_name, namespace)
                deployment.spec.template.metadata.annotations = {
                    "kubectl.kubernetes.io/restartedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ")
                }
                apps_v1.patch_namespaced_deployment(deployment_name, namespace, deployment)
    
    def handle_oom_killed(pod):
        """Handle OOMKilled pods by increasing memory"""
        namespace = pod.metadata.namespace
        pod_name = pod.metadata.name
        
        print(f"Detected OOMKilled: {namespace}/{pod_name}")
        
        # Get deployment and increase memory limits
        owner = pod.metadata.owner_references[0] if pod.metadata.owner_references else None
        if owner and owner.kind == "ReplicaSet":
            rs = apps_v1.read_namespaced_replica_set(owner.name, namespace)
            if rs.metadata.owner_references:
                deployment_name = rs.metadata.owner_references[0].name
                deployment = apps_v1.read_namespaced_deployment(deployment_name, namespace)
                
                # Increase memory by 50%
                for container in deployment.spec.template.spec.containers:
                    if container.resources and container.resources.limits:
                        current_memory = container.resources.limits.get("memory", "256Mi")
                        # Parse and increase (simplified)
                        new_memory = str(int(current_memory.replace("Mi", "")) * 1.5) + "Mi"
                        container.resources.limits["memory"] = new_memory
                        container.resources.requests["memory"] = new_memory
                        
                        print(f"Increasing memory: {current_memory} -> {new_memory}")
                
                apps_v1.patch_namespaced_deployment(deployment_name, namespace, deployment)
    
    # Watch pods for issues
    w = watch.Watch()
    for event in w.stream(v1.list_pod_for_all_namespaces, timeout_seconds=0):
        pod = event['object']
        
        # Skip system namespaces
        if pod.metadata.namespace in ['kube-system', 'kube-public']:
            continue
        
        # Check for CrashLoopBackOff
        if pod.status.container_statuses:
            for container_status in pod.status.container_statuses:
                state = container_status.state
                
                if state.waiting and state.waiting.reason == "CrashLoopBackOff":
                    handle_crash_loop(pod)
                
                if state.terminated and state.terminated.reason == "OOMKilled":
                    handle_oom_killed(pod)
EOF
```

### Step 8: Configure Horizontal Pod Autoscaler (HPA) with Custom Metrics

> **What:** Configure Horizontal Pod Autoscaler (HPA) with Custom Metrics.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
# Deploy application with HPA
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-service
  namespace: default
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web-service
  template:
    metadata:
      labels:
        app: web-service
    spec:
      containers:
      - name: web
        image: nginx:1.25
        resources:
          requests:
            cpu: 100m
            memory: 128Mi
          limits:
            cpu: 500m
            memory: 512Mi
---
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: web-service-hpa
  namespace: default
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: web-service
  minReplicas: 2
  maxReplicas: 10
  metrics:
  # CPU-based scaling
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
  # Memory-based scaling
  - type: Resource
    resource:
      name: memory
      target:
        type: Utilization
        averageUtilization: 80
  # Custom metric: requests per second
  - type: Pods
    pods:
      metric:
        name: http_requests_per_second
      target:
        type: AverageValue
        averageValue: "100"
  behavior:
    scaleUp:
      stabilizationWindowSeconds: 60
      policies:
      - type: Percent
        value: 50
        periodSeconds: 60
      - type: Pods
        value: 2
        periodSeconds: 60
      selectPolicy: Max
    scaleDown:
      stabilizationWindowSeconds: 300
      policies:
      - type: Percent
        value: 10
        periodSeconds: 60
      selectPolicy: Min
EOF
```

## Exercise 4: Communication and Escalation (20 minutes)

### Step 9: Configure Alertmanager with Escalation

> **What:** Configure Alertmanager with Escalation.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: alertmanager-config
  namespace: monitoring
data:
  alertmanager.yml: |
    global:
      slack_api_url: 'https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK'
      pagerduty_url: 'https://events.pagerduty.com/v2/enqueue'
    
    route:
      receiver: 'default'
      group_by: ['alertname', 'cluster', 'service']
      group_wait: 10s
      group_interval: 10s
      repeat_interval: 12h
      
      routes:
      # Critical alerts - immediate page
      - match:
          severity: critical
        receiver: 'pagerduty-critical'
        continue: true
        group_wait: 0s
        repeat_interval: 5m
      
      # High severity - Slack + page after 5 min
      - match:
          severity: high
        receiver: 'slack-high'
        routes:
        - match:
            severity: high
          receiver: 'pagerduty-high'
          continue: false
          group_wait: 5m
      
      # Warning - Slack only
      - match:
          severity: warning
        receiver: 'slack-warning'
      
      # Error budget alerts - special handling
      - match:
          error_budget: 'true'
        receiver: 'error-budget-team'
        routes:
        - match_re:
            remaining_budget: '^[0-9]\.|^0\.'  # <10% remaining
          receiver: 'pagerduty-critical'
    
    receivers:
    - name: 'default'
      slack_configs:
      - channel: '#alerts'
        title: 'Alert: {{ .GroupLabels.alertname }}'
        text: '{{ range .Alerts }}{{ .Annotations.description }}{{ end }}'
    
    - name: 'pagerduty-critical'
      pagerduty_configs:
      - routing_key: 'YOUR_PAGERDUTY_INTEGRATION_KEY'
        severity: 'critical'
        description: '{{ .GroupLabels.alertname }}'
        details:
          firing: '{{ .Alerts.Firing | len }}'
          resolved: '{{ .Alerts.Resolved | len }}'
    
    - name: 'pagerduty-high'
      pagerduty_configs:
      - routing_key: 'YOUR_PAGERDUTY_INTEGRATION_KEY'
        severity: 'error'
    
    - name: 'slack-high'
      slack_configs:
      - channel: '#incidents'
        color: 'danger'
        title: '🚨 High Severity Alert'
        text: |
          *Alert:* {{ .GroupLabels.alertname }}
          *Severity:* {{ .CommonLabels.severity }}
          *Summary:* {{ .CommonAnnotations.summary }}
          *Description:* {{ .CommonAnnotations.description }}
          *Runbook:* {{ .CommonAnnotations.runbook_url }}
    
    - name: 'slack-warning'
      slack_configs:
      - channel: '#monitoring'
        color: 'warning'
        title: '⚠️ Warning Alert'
    
    - name: 'error-budget-team'
      slack_configs:
      - channel: '#error-budget'
        title: '💰 Error Budget Alert'
        text: |
          *Service:* {{ .CommonLabels.service }}
          *SLO:* {{ .CommonLabels.slo }}
          *Remaining Budget:* {{ .CommonLabels.remaining_budget }}%
          
          Error budget depleting! Review deployment freeze policy.
    
    inhibit_rules:
    # Inhibit warning if critical is firing
    - source_match:
        severity: 'critical'
      target_match:
        severity: 'warning'
      equal: ['alertname', 'cluster', 'service']
EOF
```

## Exercise 5: Business Continuity Dashboard (20 minutes)

### Step 10: Create Comprehensive BC Dashboard

> **What:** Create Comprehensive BC Dashboard.
> **Why:** This sets up SLOs, automation, and alerting before you rely on self-healing workflows.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: business-continuity-dashboard
  namespace: monitoring
data:
  bc-dashboard.json: |
    {
      "title": "Business Continuity Dashboard",
      "tags": ["business-continuity", "slo", "incidents"],
      "timezone": "browser",
      "panels": [
        {
          "title": "SLO Compliance (30 days)",
          "type": "stat",
          "targets": [{
            "expr": "slo:current_burn_rate:ratio{service='payment-service'} * 100"
          }],
          "fieldConfig": {
            "defaults": {
              "thresholds": {
                "steps": [
                  {"value": 0, "color": "red"},
                  {"value": 99.5, "color": "yellow"},
                  {"value": 99.9, "color": "green"}
                ]
              },
              "unit": "percent",
              "decimals": 2
            }
          }
        },
        {
          "title": "Error Budget Remaining",
          "type": "gauge",
          "targets": [{
            "expr": "slo:error_budget:ratio{service='payment-service'} * 100"
          }],
          "fieldConfig": {
            "defaults": {
              "thresholds": {
                "steps": [
                  {"value": 0, "color": "red"},
                  {"value": 25, "color": "orange"},
                  {"value": 50, "color": "yellow"},
                  {"value": 75, "color": "green"}
                ]
              },
              "unit": "percent"
            }
          }
        },
        {
          "title": "Active Incidents",
          "type": "stat",
          "targets": [{
            "expr": "count(ALERTS{alertstate='firing',severity=~'critical|high'})"
          }],
          "fieldConfig": {
            "defaults": {
              "thresholds": {
                "steps": [
                  {"value": 0, "color": "green"},
                  {"value": 1, "color": "yellow"},
                  {"value": 3, "color": "red"}
                ]
              }
            }
          }
        },
        {
          "title": "MTTR (Mean Time To Recovery)",
          "type": "stat",
          "targets": [{
            "expr": "avg(alert_resolution_duration_seconds{severity='critical'}) / 60"
          }],
          "fieldConfig": {
            "defaults": {
              "unit": "m",
              "thresholds": {
                "steps": [
                  {"value": 0, "color": "green"},
                  {"value": 15, "color": "yellow"},
                  {"value": 30, "color": "red"}
                ]
              }
            }
          }
        },
        {
          "title": "Backup Success Rate (24h)",
          "type": "stat",
          "targets": [{
            "expr": "sum(velero_backup_success_total{schedule!=\"\"}) / sum(velero_backup_total{schedule!=\"\"}) * 100"
          }],
          "fieldConfig": {
            "defaults": {
              "unit": "percent",
              "thresholds": {
                "steps": [
                  {"value": 0, "color": "red"},
                  {"value": 95, "color": "yellow"},
                  {"value": 99, "color": "green"}
                ]
              }
            }
          }
        },
        {
          "title": "Service Availability by Tier",
          "type": "table",
          "targets": [{
            "expr": "avg_over_time(up{tier=~'tier0|tier1|tier2'}[30d]) * 100",
            "format": "table"
          }]
        },
        {
          "title": "Incident Timeline",
          "type": "graph",
          "targets": [
            {
              "expr": "ALERTS{alertstate='firing'}",
              "legendFormat": "{{alertname}} - {{severity}}"
            }
          ]
        },
        {
          "title": "Recovery Automation Success Rate",
          "type": "stat",
          "targets": [{
            "expr": "sum(rate(recovery_workflow_success_total[24h])) / sum(rate(recovery_workflow_total[24h])) * 100"
          }]
        }
      ],
      "annotations": {
        "list": [
          {
            "datasource": "Prometheus",
            "enable": true,
            "expr": "ALERTS{alertstate='firing',severity='critical'}",
            "iconColor": "red",
            "name": "Critical Incidents",
            "titleFormat": "{{alertname}}",
            "textFormat": "{{annotations.description}}"
          },
          {
            "datasource": "Prometheus",
            "enable": true,
            "expr": "changes(kube_deployment_spec_replicas[5m]) > 0",
            "iconColor": "blue",
            "name": "Deployments",
            "titleFormat": "Deployment: {{deployment}}"
          }
        ]
      }
    }
EOF
```

## Validation

```bash
# Test end-to-end business continuity
cat <<'EOF' > bc-validation.sh
#!/bin/bash
set -euo pipefail

echo "=== Business Continuity Validation ==="

# 1. Verify SLO monitoring
echo "Checking SLO metrics..."
kubectl get prometheusservicelevels -n slo-monitoring

# 2. Test automated incident response
echo "Triggering test incident..."
kubectl delete pod -n default -l app=web-service --force --grace-period=0

# 3. Verify self-healing
echo "Monitoring self-healing..."
sleep 30
PODS=$(kubectl get pods -n default -l app=web-service --no-headers | grep Running | wc -l)
echo "Recovered pods: $PODS"

# 4. Check backup status
echo "Verifying backup health..."
velero backup get | grep -q Completed && echo "✓ Backups healthy"

# 5. Validate alerting
echo "Checking Alertmanager..."
kubectl get pods -n monitoring -l app=alertmanager

# 6. Test runbook execution
echo "Testing automated runbook..."
kubectl create -f - <<YAML
apiVersion: argoproj.io/v1alpha1
kind: Workflow
metadata:
  generateName: bc-test-
  namespace: argo
spec:
  workflowTemplateRef:
    name: database-recovery
YAML

echo "✓ Business Continuity validation complete"
EOF

chmod +x bc-validation.sh
./bc-validation.sh
```

## Key Learnings

1. **SLO/SLA monitoring** - Define and track service objectives
2. **Error budgets** - Balance reliability and innovation
3. **Automated response** - Runbooks as code with Argo Workflows
4. **Self-healing** - Operators and automation for recovery
5. **Communication** - Automated alerts and escalation
6. **Dashboards** - Visibility into business continuity posture
7. **Continuous testing** - Chaos and DR drills

## Troubleshooting

**SLO alerts not firing:**
```bash
# Check Sloth configuration
kubectl describe prometheusservicelevel -n slo-monitoring

# Verify Prometheus scraping SLO metrics
kubectl exec -n monitoring prometheus-0 -- promtool query instant \
  http://localhost:9090 'slo:error_budget:ratio'
```

**Automated runbooks not executing:**
```bash
# Check Argo Workflows
kubectl get workflows -n argo
kubectl logs -n argo workflow/<name>

# Verify RBAC permissions
kubectl auth can-i create workflows --as=system:serviceaccount:argo:argo
```

**Self-healing not working:**
```bash
# Check operator logs
kubectl logs -n kube-system deployment/self-healing-operator

# Verify ServiceAccount permissions
kubectl auth can-i patch deployments --as=system:serviceaccount:kube-system:self-healing-operator
```

## Cleanup

```bash
# Remove SLO monitoring
kubectl delete namespace slo-monitoring

# Remove Robusta
helm uninstall robusta -n robusta

# Remove Argo Workflows
kubectl delete namespace argo

# Remove self-healing operator
kubectl delete deployment self-healing-operator -n kube-system
```

## References

- [Sloth SLO Generator](https://github.com/slok/sloth)
- [Google SRE Book - SLO Chapter](https://sre.google/sre-book/service-level-objectives/)
- [Robusta Automation](https://docs.robusta.dev/)
- [Argo Workflows](https://argoproj.github.io/argo-workflows/)
