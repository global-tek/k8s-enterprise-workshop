# Lab 04: AlertManager - Alerting and Notifications

## Objective
Configure Prometheus AlertManager to detect issues through metric-based alerts, route notifications to appropriate channels, and implement on-call workflows.

## Duration
75 minutes

## Prerequisites
- Kubernetes cluster with Prometheus installed (Lab 01)
- kubectl installed
- Helm installed
- Slack webhook URL (optional)
- Understanding of Prometheus alerting rules

## Learning Outcomes
- Configure AlertManager for multi-channel notifications
- Create alerting rules with PromQL
- Implement alert routing and grouping
- Set up silences and inhibitions
- Integrate with Slack, PagerDuty, email
- Test and validate alerting pipeline
- Implement alert best practices

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                    Prometheus Server                          │
│                                                               │
│  ┌────────────────────────────────────────────────────┐     │
│  │         Alerting Rules                             │     │
│  │  - High CPU usage > 80%                            │     │
│  │  - Pod restarts > 5                                │     │
│  │  - Deployment replicas != desired                  │     │
│  └────────────────┬───────────────────────────────────┘     │
│                   │                                           │
│                   │ Fires alerts                             │
│                   │                                           │
└───────────────────┼───────────────────────────────────────────┘
                    │
                    ▼
┌──────────────────────────────────────────────────────────────┐
│              AlertManager                                     │
│                                                               │
│  ┌────────────────────────────────────────────────────┐     │
│  │         Routing Rules                              │     │
│  │  - Team A: Slack channel #team-a                   │     │
│  │  - Team B: PagerDuty                               │     │
│  │  - Critical: Page on-call                          │     │
│  └────────────────┬───────────────────────────────────┘     │
│                   │                                           │
│  ┌────────────────▼───────────────────────────────────┐     │
│  │     Grouping, Throttling, Silencing                │     │
│  │  - Group by: cluster, namespace, alertname         │     │
│  │  - Repeat interval: 3h                             │     │
│  └────────────────┬───────────────────────────────────┘     │
└───────────────────┼───────────────────────────────────────────┘
                    │
        ┌───────────┼────────────┐
        │           │            │
        ▼           ▼            ▼
  ┌─────────┐ ┌──────────┐ ┌──────────┐
  │  Slack  │ │PagerDuty │ │  Email   │
  └─────────┘ └──────────┘ └──────────┘
```

## Step-by-Step Instructions

### Step 1: Verify Prometheus and AlertManager

> **What:** Verify Prometheus and AlertManager.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
# Check existing Prometheus/AlertManager from Lab 01
kubectl get pods -n monitoring

# Should see:
# - prometheus-kube-prometheus-prometheus-0
# - alertmanager-kube-prometheus-alertmanager-0

# Access AlertManager UI
kubectl port-forward -n monitoring svc/kube-prometheus-alertmanager 9093:9093 &

echo "AlertManager UI: http://localhost:9093"
```

### Step 2: Configure AlertManager for Slack

> **What:** Configure AlertManager for Slack.
> **Why:** This configures alert routing and notifications before you test paging workflows.


Create Slack webhook:
1. Go to https://api.slack.com/apps
2. Create New App > From scratch
3. Add "Incoming Webhooks" > Activate
4. Create webhook for desired channel
5. Copy webhook URL

```bash
# Create secret with Slack webhook
SLACK_WEBHOOK="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"

kubectl create secret generic alertmanager-slack-webhook \
  -n monitoring \
  --from-literal=url="$SLACK_WEBHOOK"
```

Configure AlertManager:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: alertmanager-kube-prometheus-alertmanager
  namespace: monitoring
type: Opaque
stringData:
  alertmanager.yaml: |
    global:
      resolve_timeout: 5m
      slack_api_url_file: /etc/alertmanager/secrets/alertmanager-slack-webhook/url
    
    route:
      group_by: ['namespace', 'alertname']
      group_wait: 30s
      group_interval: 5m
      repeat_interval: 12h
      receiver: 'default-receiver'
      routes:
      
      # Critical alerts to PagerDuty and Slack
      - match:
          severity: critical
        receiver: 'critical-alerts'
        continue: true
      
      # Warning alerts to Slack only
      - match:
          severity: warning
        receiver: 'warning-alerts'
      
      # Platform team alerts
      - match:
          team: platform
        receiver: 'platform-team'
      
      # Application team alerts
      - match:
          team: application
        receiver: 'app-team'
    
    receivers:
    - name: 'default-receiver'
      slack_configs:
      - channel: '#alerts-default'
        title: '{{ template "slack.default.title" . }}'
        text: '{{ template "slack.default.text" . }}'
        send_resolved: true
    
    - name: 'critical-alerts'
      slack_configs:
      - channel: '#alerts-critical'
        title: 'CRITICAL: {{ template "slack.default.title" . }}'
        text: '{{ template "slack.default.text" . }}'
        send_resolved: true
        color: danger
    
    - name: 'warning-alerts'
      slack_configs:
      - channel: '#alerts-warning'
        title: 'Warning: {{ .GroupLabels.alertname }}'
        text: |
          *Severity:* {{ .CommonLabels.severity }}
          *Namespace:* {{ .CommonLabels.namespace }}
          *Summary:* {{ .CommonAnnotations.summary }}
          *Description:* {{ .CommonAnnotations.description }}
        send_resolved: true
        color: warning
    
    - name: 'platform-team'
      slack_configs:
      - channel: '#team-platform'
        send_resolved: true
    
    - name: 'app-team'
      slack_configs:
      - channel: '#team-application'
        send_resolved: true
    
    inhibit_rules:
    - source_match:
        severity: 'critical'
      target_match:
        severity: 'warning'
      equal: ['namespace', 'alertname']
    
    - source_match:
        alertname: 'KubePodCrashLooping'
      target_match:
        alertname: 'KubePodNotReady'
      equal: ['namespace', 'pod']
EOF

# Reload AlertManager
kubectl delete pod -n monitoring -l app.kubernetes.io/name=alertmanager
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=alertmanager -n monitoring --timeout=120s
```

### Step 3: Create Custom Alerting Rules

> **What:** Create Custom Alerting Rules.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: custom-alerts
  namespace: monitoring
  labels:
    release: kube-prometheus
spec:
  groups:
  - name: custom-app-alerts
    interval: 30s
    rules:
    
    # Alert: High CPU usage
    - alert: HighCPUUsage
      expr: |
        sum by (namespace, pod) (
          rate(container_cpu_usage_seconds_total{container!=""}[5m])
        ) > 0.8
      for: 5m
      labels:
        severity: warning
        team: platform
      annotations:
        summary: "High CPU usage detected"
        description: "Pod {{ \$labels.pod }} in namespace {{ \$labels.namespace }} has CPU usage above 80% for 5 minutes."
    
    # Alert: High memory usage
    - alert: HighMemoryUsage
      expr: |
        sum by (namespace, pod) (
          container_memory_usage_bytes{container!=""}
        ) / sum by (namespace, pod) (
          container_spec_memory_limit_bytes{container!=""}
        ) > 0.9
      for: 5m
      labels:
        severity: warning
        team: platform
      annotations:
        summary: "High memory usage detected"
        description: "Pod {{ \$labels.pod }} in namespace {{ \$labels.namespace }} is using {{ \$value | humanizePercentage }} of memory limit."
    
    # Alert: Pod restart loop
    - alert: PodRestartLoop
      expr: |
        rate(kube_pod_container_status_restarts_total[15m]) > 0
      for: 5m
      labels:
        severity: critical
        team: application
      annotations:
        summary: "Pod is restarting frequently"
        description: "Pod {{ \$labels.pod }} in namespace {{ \$labels.namespace }} has restarted {{ \$value }} times in the last 15 minutes."
    
    # Alert: Deployment replicas mismatch
    - alert: DeploymentReplicasMismatch
      expr: |
        kube_deployment_spec_replicas !=
        kube_deployment_status_replicas_available
      for: 10m
      labels:
        severity: warning
        team: platform
      annotations:
        summary: "Deployment has mismatched replicas"
        description: "Deployment {{ \$labels.deployment }} in namespace {{ \$labels.namespace }} has {{ \$value }} available replicas while {{ \$labels.spec_replicas }} are desired."
    
    # Alert: Node disk pressure
    - alert: NodeDiskPressure
      expr: |
        kube_node_status_condition{condition="DiskPressure",status="true"} == 1
      for: 5m
      labels:
        severity: critical
        team: platform
      annotations:
        summary: "Node has disk pressure"
        description: "Node {{ \$labels.node }} is experiencing disk pressure."
    
    # Alert: High API server latency
    - alert: HighAPIServerLatency
      expr: |
        histogram_quantile(0.99,
          sum by (le) (rate(apiserver_request_duration_seconds_bucket[5m]))
        ) > 1
      for: 10m
      labels:
        severity: warning
        team: platform
      annotations:
        summary: "API server latency is high"
        description: "99th percentile latency is {{ \$value }}s for API server requests."
    
    # Alert: Certificate expiration
    - alert: CertificateExpiringSoon
      expr: |
        (certmanager_certificate_expiration_timestamp_seconds - time()) / 86400 < 30
      for: 1h
      labels:
        severity: warning
        team: platform
      annotations:
        summary: "Certificate expiring soon"
        description: "Certificate {{ \$labels.name }} in namespace {{ \$labels.namespace }} will expire in {{ \$value }} days."
    
    # Alert: PVC almost full
    - alert: PersistentVolumeAlmostFull
      expr: |
        kubelet_volume_stats_available_bytes /
        kubelet_volume_stats_capacity_bytes < 0.1
      for: 5m
      labels:
        severity: warning
        team: platform
      annotations:
        summary: "PVC is almost full"
        description: "PVC {{ \$labels.persistentvolumeclaim }} in namespace {{ \$labels.namespace }} is {{ \$value | humanizePercentage }} full."
EOF

# Verify rules loaded
kubectl get prometheusrule -n monitoring
```

### Step 4: Test Alerts with Demo Application

> **What:** Test Alerts with Demo Application.
> **Why:** This configures alert routing and notifications before you test paging workflows.


Deploy an application that will trigger alerts:

```bash
# Create test namespace
kubectl create namespace alert-test

# Deploy CPU-intensive pod (will trigger HighCPUUsage)
cat <<EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cpu-stress
  namespace: alert-test
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cpu-stress
  template:
    metadata:
      labels:
        app: cpu-stress
    spec:
      containers:
      - name: stress
        image: polinux/stress
        resources:
          limits:
            cpu: "1"
            memory: "256Mi"
          requests:
            cpu: "100m"
            memory: "128Mi"
        command: ["stress"]
        args:
        - "--cpu"
        - "4"
        - "--timeout"
        - "600s"
EOF

# Deploy pod that will crash (triggers PodRestartLoop)
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: crash-loop
  namespace: alert-test
spec:
  containers:
  - name: crasher
    image: busybox
    command: ["/bin/sh"]
    args: ["-c", "echo Starting; sleep 10; exit 1"]
EOF
```

### Step 5: View Active Alerts

> **What:** View Active Alerts.
> **Why:** This configures alert routing and notifications before you test paging workflows.


Wait 5-10 minutes for alerts to fire, then:

```bash
# Check Prometheus alerts
kubectl port-forward -n monitoring svc/kube-prometheus-prometheus 9090:9090 &

# Open: http://localhost:9090/alerts
# Should see HighCPUUsage and PodRestartLoop alerts

# Check AlertManager
# Open: http://localhost:9093
# View grouped alerts and routing
```

### Step 6: Create Silence

> **What:** Create Silence.
> **Why:** This configures alert routing and notifications before you test paging workflows.


Silence alerts during maintenance:

```bash
# Via AlertManager UI:
# 1. Go to http://localhost:9093
# 2. Click "Silences" > "New Silence"
# 3. Add matchers:
#    - namespace = alert-test
# 4. Set duration: 1 hour
# 5. Add comment: "Testing alerts"
# 6. Click "Create"

# Or via API:
cat <<EOF | curl -X POST -H "Content-Type: application/json" \
  -d @- http://localhost:9093/api/v2/silences
{
  "matchers": [
    {
      "name": "namespace",
      "value": "alert-test",
      "isRegex": false
    }
  ],
  "startsAt": "$(date -u +%Y-%m-%dT%H:%M:%S.000Z)",
  "endsAt": "$(date -u -d '+1 hour' +%Y-%m-%dT%H:%M:%S.000Z)",
  "createdBy": "admin",
  "comment": "Testing alerts - maintenance window"
}
EOF
```

### Step 7: Configure Email Alerts

> **What:** Configure Email Alerts.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
# Update AlertManager config with email receiver
kubectl get secret alertmanager-kube-prometheus-alertmanager -n monitoring -o yaml | \
  kubectl patch secret alertmanager-kube-prometheus-alertmanager -n monitoring --type merge -p '
stringData:
  alertmanager.yaml: |
    global:
      resolve_timeout: 5m
      smtp_smarthost: "smtp.gmail.com:587"
      smtp_from: "alerts@example.com"
      smtp_auth_username: "alerts@example.com"
      smtp_auth_password: "app-password-here"
    
    route:
      group_by: ["alertname", "namespace"]
      group_wait: 30s
      receiver: "email-default"
    
    receivers:
    - name: "email-default"
      email_configs:
      - to: "oncall@example.com"
        headers:
          Subject: "[{{ .Status | toUpper }}] {{ .GroupLabels.alertname }}"
'

# Reload AlertManager
kubectl delete pod -n monitoring -l app.kubernetes.io/name=alertmanager
```

### Step 8: Add PagerDuty Integration

> **What:** Add PagerDuty Integration.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
# Get PagerDuty integration key from PagerDuty console
PAGERDUTY_KEY="your-pagerduty-integration-key"

# Update AlertManager config
kubectl patch secret alertmanager-kube-prometheus-alertmanager -n monitoring --type merge -p "
stringData:
  alertmanager.yaml: |
    global:
      resolve_timeout: 5m
    
    route:
      group_by: ['alertname', 'cluster']
      receiver: 'default'
      routes:
      - match:
          severity: critical
        receiver: 'pagerduty'
    
    receivers:
    - name: 'default'
      slack_configs:
      - channel: '#alerts'
    
    - name: 'pagerduty'
      pagerduty_configs:
      - service_key: '$PAGERDUTY_KEY'
        description: '{{ .GroupLabels.alertname }}'
"

# Reload
kubectl delete pod -n monitoring -l app.kubernetes.io/name=alertmanager
```

### Step 9: Test Alert Routing

> **What:** Test Alert Routing.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
# Create alert with team label
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: test-routing
  namespace: monitoring
  labels:
    release: kube-prometheus
spec:
  groups:
  - name: test-routing
    rules:
    - alert: TestPlatformAlert
      expr: vector(1)
      labels:
        severity: warning
        team: platform
      annotations:
        summary: "Test alert for platform team"
    
    - alert: TestApplicationAlert
      expr: vector(1)
      labels:
        severity: warning
        team: application
      annotations:
        summary: "Test alert for application team"
EOF

# Check routing in AlertManager UI
# Each alert should route to its team's Slack channel
```

### Step 10: Implement Alert Templates

> **What:** Implement Alert Templates.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
cat <<EOF | kubectl create configmap alertmanager-templates -n monitoring --from-literal=template.tmpl="
{{ define "slack.default.title" }}
[{{ .Status | toUpper }}{{ if eq .Status \"firing\" }}:{{ .Alerts.Firing | len }}{{ end }}] {{ .GroupLabels.alertname }}
{{ end }}

{{ define "slack.default.text" }}
{{ range .Alerts }}
*Alert:* {{ .Labels.alertname }}
*Severity:* {{ .Labels.severity }}
*Namespace:* {{ .Labels.namespace }}
*Summary:* {{ .Annotations.summary }}
*Description:* {{ .Annotations.description }}
*Runbook:* {{ .Annotations.runbook_url }}
{{ end }}
{{ end }}

{{ define \"email.subject\" }}
[{{ .Status | toUpper }}] {{ .GroupLabels.alertname }} - {{ .GroupLabels.cluster }}
{{ end }}
"
EOF

# Reference templates in AlertManager config
# Add to global section:
# templates:
# - '/etc/alertmanager/templates/*.tmpl'
```

### Step 11: Monitor AlertManager Health

> **What:** Monitor AlertManager Health.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
# Check AlertManager metrics
kubectl port-forward -n monitoring svc/kube-prometheus-alertmanager 9093:9093 &

curl http://localhost:9093/metrics | grep alertmanager

# Key metrics:
# - alertmanager_alerts: Number of active alerts
# - alertmanager_notifications_total: Notifications sent
# - alertmanager_notifications_failed_total: Failed notifications
```

### Step 12: Create Runbook Links

> **What:** Create Runbook Links.
> **Why:** This configures alert routing and notifications before you test paging workflows.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: alerts-with-runbooks
  namespace: monitoring
  labels:
    release: kube-prometheus
spec:
  groups:
  - name: documented-alerts
    rules:
    - alert: HighCPUUsageDocumented
      expr: sum by (namespace, pod) (rate(container_cpu_usage_seconds_total[5m])) > 0.8
      labels:
        severity: warning
      annotations:
        summary: "High CPU usage"
        description: "Pod {{ \$labels.pod }} has high CPU"
        runbook_url: "https://runbooks.example.com/HighCPUUsage"
        dashboard_url: "https://grafana.example.com/d/pod-metrics?var-pod={{ \$labels.pod }}"
EOF
```

## Verification Checklist

- [ ] AlertManager pod running
- [ ] Alerting rules loaded in Prometheus
- [ ] Alerts firing for test workloads
- [ ] Slack integration working
- [ ] Alert routing to correct receivers
- [ ] Silences suppressing alerts
- [ ] Inhibition rules preventing noise
- [ ] Email notifications sending (if configured)
- [ ] PagerDuty integration working (if configured)
- [ ] AlertManager UI accessible

## Troubleshooting

**Alerts not firing:**
- Check Prometheus rules: `kubectl get prometheusrule -n monitoring`
- View rule evaluation: http://localhost:9090/rules
- Check expression: Run PromQL query in Prometheus
- Verify `for` duration hasn't elapsed yet

**Notifications not sending:**
- Check AlertManager logs: `kubectl logs -n monitoring alertmanager-kube-prometheus-alertmanager-0`
- Verify receiver configuration
- Test webhook URL manually
- Check network policies allowing egress

**Duplicate notifications:**
- Adjust `group_wait` and `group_interval`
- Check routing rules for `continue: true`
- Review grouping labels

**Alerts not resolving:**
- Ensure alert condition evaluates to false
- Check `send_resolved: true` in receiver config
- Verify `resolve_timeout` in global config

## Cleanup

```bash
# Delete test workloads
kubectl delete namespace alert-test

# Stop port-forwards
pkill -f "kubectl port-forward"

# Remove custom rules (optional)
kubectl delete prometheusrule custom-alerts -n monitoring
kubectl delete prometheusrule test-routing -n monitoring
```

## Key Takeaways

1. **AlertManager** handles alert routing, grouping, and deduplication
2. **Routing rules** direct alerts to appropriate teams/channels
3. **Grouping** reduces alert fatigue by batching related alerts
4. **Inhibition** prevents duplicate alerts for related issues
5. **Silences** suppress alerts during maintenance
6. **Multiple receivers** support various notification channels
7. **Templates** customize alert messages
8. **Runbooks** provide remediation guidance
9. **Severity labels** prioritize alert handling
10. **Testing** alerts ensures on-call readiness

## Alert Best Practices

- **Actionable**: Every alert should require human intervention
- **Context**: Include namespace, pod, severity, runbook
- **Thresholds**: Set based on SLOs, not arbitrary values
- **For duration**: Prevent flapping with `for: 5m`
- **Grouping**: Group by namespace/team to reduce noise
- **Routing**: Send to team responsible for fixing
- **Escalation**: Critical alerts page on-call, warnings to Slack
- **Documentation**: Link to runbooks and dashboards

## Next Steps

- **[Lab 05: ServiceMonitors & Custom Metrics](../lab-05-custom-metrics/)** - Advanced monitoring
- Create SLO-based alerts
- Implement alert-based autoscaling
- Set up multi-cluster alerting
- Build alert analytics dashboard

## Additional Resources

- [AlertManager Documentation](https://prometheus.io/docs/alerting/latest/alertmanager/)
- [Alerting Rules](https://prometheus.io/docs/prometheus/latest/configuration/alerting_rules/)
- [Notification Templates](https://prometheus.io/docs/alerting/latest/notifications/)
- [Alert Best Practices](https://docs.google.com/document/d/199PqyG3UsyXlwieHaqbGiWVa8eMWi8zzAn0YfcApr8Q)
