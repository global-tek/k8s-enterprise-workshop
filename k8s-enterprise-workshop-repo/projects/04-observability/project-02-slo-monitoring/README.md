# Project 02: SLO-Based Monitoring and Alerting

## Project Overview

Implement Service Level Objective (SLO) based monitoring using the Google SRE methodology. Define SLIs, establish SLOs, calculate error budgets, and create intelligent alerting that focuses on user impact rather than component failures.

## Project Objectives

- Define meaningful SLIs (Service Level Indicators) for applications
- Establish realistic SLOs with error budgets
- Implement SLO tracking dashboards
- Configure burn rate alerts for early detection
- Create multi-window, multi-burn-rate alert policies
- Build error budget tracking and reporting
- Integrate with incident management workflows

## Technologies Used

- **Prometheus**: Metrics collection
- **Grafana**: SLO dashboards
- **Sloth**: SLO generation tool
- **AlertManager**: Alert routing
- **PagerDuty/Slack**: Incident notification
- **Recording rules**: Pre-aggregated SLI calculations

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                  SLO-Based Monitoring                        │
└─────────────────────────────────────────────────────────────┘

                        SLO Hierarchy
                              │
              ┌───────────────┼───────────────┐
              │               │               │
         ┌────▼────┐    ┌────▼────┐    ┌────▼────┐
         │  SLO 1  │    │  SLO 2  │    │  SLO 3  │
         │99.9% Av │    │99% Lat  │    │99% Err  │
         └────┬────┘    └────┬────┘    └────┬────┘
              │               │               │
         ┌────▼─────────────────────────────▼────┐
         │          SLI Measurements              │
         │  ┌──────────┐      ┌──────────┐       │
         │  │Good Evts │      │Total Evts│       │
         │  └──────────┘      └──────────┘       │
         └────┬────────────────────────┬──────────┘
              │                        │
         ┌────▼────────────────────────▼──────┐
         │   Prometheus Recording Rules       │
         │                                     │
         │  apiserver_request:availability:5m │
         │  apiserver_request:latency:5m     │
         │  frontend_request:errors:5m        │
         └─────────────────┬──────────────────┘
                           │
              ┌────────────┼────────────┐
              │            │            │
         ┌────▼────┐  ┌───▼────┐  ┌───▼────┐
         │ Burn    │  │ Error  │  │ SLO    │
         │ Rate    │  │ Budget │  │ Status │
         │ Alert   │  │ Track  │  │ Dashbrd│
         └─────────┘  └────────┘  └────────┘

Alert Strategy - Multi-Window Multi-Burn-Rate:
┌──────────────┬──────────┬──────────┬──────────┐
│ Severity     │ Window   │ Burn Rate│ Action   │
├──────────────┼──────────┼──────────┼──────────┤
│ Page         │ 1h + 5m  │ 14.4x    │ PagerDuty│
│ Ticket       │ 6h + 30m │ 6x       │ Slack    │
│ Warning      │ 3d + 6h  │ 1x       │ Email    │
└──────────────┴──────────┴──────────┴──────────┘

SLO Calculation:
┌─────────────────────────────────────┐
│ SLO = (Good Events / Total Events)  │
│     = 1 - (Error Rate)              │
│                                     │
│ Error Budget = 1 - SLO              │
│              = 0.001 (for 99.9%)   │
│                                     │
│ Remaining Budget = Budget - Actual  │
└─────────────────────────────────────┘
```

## Duration

3-4 hours

## Project Structure

```
projects/04-observability/project-02-slo-monitoring/
├── README.md
├── slos/
│   ├── api-availability.yaml
│   ├── api-latency.yaml
│   ├── frontend-errors.yaml
│   └── sloth-config.yaml
├── dashboards/
│   ├── slo-summary.json
│   ├── error-budget.json
│   └── burn-rate.json
├── alerts/
│   ├── slo-alerts.yaml
│   └── alertmanager-config.yaml
├── recording-rules/
│   └── sli-rules.yaml
└── docs/
    ├── slo-definitions.md
    └── runbooks/
        ├── availability-breach.md
        ├── latency-breach.md
        └── error-budget-exhausted.md
```

## Implementation Steps

### Phase 1: Define SLIs and SLOs (45 minutes)

#### Step 1: Identify Critical User Journeys

```yaml
# Critical User Journeys (CUJs)
journeys:
  - name: "View Product Page"
    steps:
      - Frontend loads
      - Product API responds
      - Reviews API responds
    target_users: All customers
    
  - name: "Place Order"
    steps:
      - Add to cart
      - Checkout
      - Payment processing
      - Order confirmation
    target_users: Purchasing customers
    
  - name: "Search Products"
    steps:
      - Search query
      - Results displayed
      - Filtering works
    target_users: Browsing customers
```

#### Step 2: Define SLIs

```bash
cat <<EOF > slos/sli-definitions.yaml
# Service Level Indicators
slis:
  # Availability SLI
  - name: api_availability
    description: "Percentage of successful HTTP requests"
    metric:
      good_events: 'sum(rate(http_requests_total{status_code!~"5.."}[5m]))'
      total_events: 'sum(rate(http_requests_total[5m]))'
    type: availability
    
  # Latency SLI (P99 < 500ms)
  - name: api_latency
    description: "Percentage of requests served under 500ms"
    metric:
      good_events: |
        sum(rate(http_request_duration_seconds_bucket{le="0.5"}[5m]))
      total_events: |
        sum(rate(http_request_duration_seconds_count[5m]))
    type: latency
    threshold: 0.5
    
  # Error Rate SLI
  - name: error_rate
    description: "Percentage of requests without errors"
    metric:
      good_events: |
        sum(rate(http_requests_total{status_code!~"5.."}[5m]))
      total_events: |
        sum(rate(http_requests_total[5m]))
    type: errors
EOF
```

#### Step 3: Establish SLOs

```bash
cat <<EOF > slos/slo-definitions.yaml
# Service Level Objectives
slos:
  # Critical API - 99.9% availability
  - name: critical-api-availability
    service: api-gateway
    sli: api_availability
    objective: 99.9
    window: 30d
    alerting:
      page_rate: 14.4  # Page if burning 14.4x
      ticket_rate: 6   # Ticket if burning 6x
    
  # Frontend - 99.5% availability
  - name: frontend-availability
    service: frontend
    sli: api_availability
    objective: 99.5
    window: 30d
    
  # API Latency - 99% under 500ms
  - name: api-latency-p99
    service: api-gateway
    sli: api_latency
    objective: 99.0
    window: 30d
    
  # Payment - 99.99% availability (most critical)
  - name: payment-availability
    service: payment
    sli: api_availability
    objective: 99.99
    window: 30d
    alerting:
      page_rate: 10
      ticket_rate: 3
EOF
```

### Phase 2: Implement SLO Tracking (60 minutes)

#### Step 4: Install Sloth

```bash
# Sloth generates Prometheus rules and alerts from SLO specs

# Install sloth CLI
VERSION="v0.11.0"
curl -Lo sloth https://github.com/slok/sloth/releases/download/${VERSION}/sloth-linux-amd64
chmod +x sloth
sudo mv sloth /usr/local/bin/

# Or install in Kubernetes
kubectl create namespace sloth
kubectl apply -f https://raw.githubusercontent.com/slok/sloth/main/deploy/kubernetes/raw/sloth.yaml
```

#### Step 5: Create Sloth SLO Spec

```bash
cat <<EOF > slos/sloth-api-availability.yaml
version: "prometheus/v1"
service: "api-gateway"
labels:
  team: "platform"
  tier: "critical"
slos:
  - name: "api-requests-availability"
    objective: 99.9
    description: "API Gateway availability SLO"
    sli:
      events:
        error_query: |
          sum(rate(http_requests_total{service="api-gateway",status_code=~"5.."}[{{.window}}]))
        total_query: |
          sum(rate(http_requests_total{service="api-gateway"}[{{.window}}]))
    alerting:
      name: ApiGatewayAvailability
      labels:
        category: availability
        runbook: "https://runbooks.example.com/api-availability"
      annotations:
        summary: "API Gateway SLO breach"
      page_alert:
        labels:
          severity: critical
          pagerduty: "true"
      ticket_alert:
        labels:
          severity: warning
          slack: "true"
EOF
```

#### Step 6: Generate Prometheus Rules

```bash
# Generate recording rules and alerts from SLO
sloth generate -i slos/sloth-api-availability.yaml -o generated/api-slo.yaml

# Example generated output:
cat generated/api-slo.yaml
```

Expected output:
```yaml
# Auto-generated by sloth
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: api-gateway-slo
  namespace: monitoring
spec:
  groups:
  - name: sloth-slo-sli-recordings-api-gateway-api-requests-availability
    interval: 30s
    rules:
    # SLI Recording (5m)
    - record: slo:sli_error:ratio_rate5m
      expr: |
        sum(rate(http_requests_total{service="api-gateway",status_code=~"5.."}[5m]))
        /
        sum(rate(http_requests_total{service="api-gateway"}[5m]))
      labels:
        service: api-gateway
        slo: api-requests-availability
    
    # SLI Recording (30m)
    - record: slo:sli_error:ratio_rate30m
      expr: |
        sum(rate(http_requests_total{service="api-gateway",status_code=~"5.."}[30m]))
        /
        sum(rate(http_requests_total{service="api-gateway"}[30m]))
      labels:
        service: api-gateway
        slo: api-requests-availability
    
    # ... more time windows ...
    
  - name: sloth-slo-meta-recordings-api-gateway-api-requests-availability
    interval: 30s
    rules:
    # Error Budget Remaining
    - record: slo:current_burn_rate:ratio
      expr: |
        slo:sli_error:ratio_rate5m{service="api-gateway",slo="api-requests-availability"}
        / on() group_left
        (1 - 0.999)  # (1 - SLO target)
      labels:
        service: api-gateway
        slo: api-requests-availability
    
    # Error Budget (30 days)
    - record: slo:period_error_budget:ratio
      expr: |
        1 - 0.999
      labels:
        service: api-gateway
        slo: api-requests-availability
    
  - name: sloth-slo-alerts-api-gateway-api-requests-availability
    interval: 30s
    rules:
    # Page Alert (1h window, 5m burn, 14.4x burn rate)
    - alert: ApiGatewayAvailabilityPageSLO
      expr: |
        (
          max(slo:sli_error:ratio_rate5m{service="api-gateway",slo="api-requests-availability"}) > (14.4 * 0.001)
          and
          max(slo:sli_error:ratio_rate1h{service="api-gateway",slo="api-requests-availability"}) > (14.4 * 0.001)
        )
      for: 2m
      labels:
        severity: critical
        category: availability
        pagerduty: "true"
      annotations:
        summary: "API Gateway SLO breach (page)"
        description: "Error budget is burning at 14.4x rate"
        runbook_url: "https://runbooks.example.com/api-availability"
    
    # Ticket Alert (6h window, 30m burn, 6x burn rate)
    - alert: ApiGatewayAvailabilityTicketSLO
      expr: |
        (
          max(slo:sli_error:ratio_rate30m{service="api-gateway",slo="api-requests-availability"}) > (6 * 0.001)
          and
          max(slo:sli_error:ratio_rate6h{service="api-gateway",slo="api-requests-availability"}) > (6 * 0.001)
        )
      for: 15m
      labels:
        severity: warning
        category: availability
        slack: "true"
      annotations:
        summary: "API Gateway SLO breach (ticket)"
        description: "Error budget is burning at 6x rate"
EOF
```

#### Step 7: Apply Generated Rules

```bash
kubectl apply -f generated/api-slo.yaml

# Verify recording rules
kubectl get prometheusrules -n monitoring api-gateway-slo -o yaml
```

### Phase 3: Create SLO Dashboards (45 minutes)

#### Step 8: Build Error Budget Dashboard

```bash
# Create Grafana dashboard for error budget tracking
cat <<'EOF' > dashboards/error-budget.json
{
  "dashboard": {
    "title": "Error Budget Dashboard",
    "uid": "error-budget",
    "timezone": "browser",
    "panels": [
      {
        "title": "Error Budget Remaining",
        "gridPos": {"h": 8, "w": 12, "x": 0, "y": 0},
        "targets": [
          {
            "expr": "1 - (sum(slo:sli_error:ratio_rate30d{service=\"api-gateway\"}) / (1 - 0.999))",
            "legendFormat": "{{ service }} - {{ slo }}"
          }
        ],
        "type": "graph",
        "yaxes": [
          {"format": "percentunit", "max": 1, "min": 0}
        ],
        "thresholds": [
          {"value": 0, "colorMode": "critical"},
          {"value": 0.2, "colorMode": "warning"},
          {"value": 0.5, "colorMode": "ok"}
        ]
      },
      {
        "title": "30-Day Error Budget Burn Rate",
        "gridPos": {"h": 8, "w": 12, "x": 12, "y": 0},
        "targets": [
          {
            "expr": "slo:current_burn_rate:ratio{service=\"api-gateway\"}",
            "legendFormat": "Current burn rate"
          }
        ],
        "type": "graph",
        "alert": {
          "conditions": [
            {
              "evaluator": {"params": [1], "type": "gt"},
              "query": {"params": ["A", "5m", "now"]}
            }
          ],
          "message": "Burning error budget faster than sustainable rate"
        }
      },
      {
        "title": "SLO Compliance (30d)",
        "gridPos": {"h": 8, "w": 8, "x": 0, "y": 8},
        "targets": [
          {
            "expr": "1 - avg(slo:sli_error:ratio_rate30d)",
            "instant": true
          }
        ],
        "type": "stat",
        "options": {
          "reduceOptions": {"calcs": ["lastNotNull"]},
          "textMode": "value_and_name"
        },
        "fieldConfig": {
          "defaults": {
            "unit": "percentunit",
            "thresholds": {
              "steps": [
                {"value": 0, "color": "red"},
                {"value": 0.999, "color": "green"}
              ]
            }
          }
        }
      },
      {
        "title": "Error Budget Timeline",
        "gridPos": {"h": 8, "w": 24, "x": 0, "y": 16},
        "targets": [
          {
            "expr": "1 - (sum(slo:sli_error:ratio_rate30d) / (1 - 0.999))",
            "legendFormat": "Error Budget Remaining"
          },
          {
            "expr": "vector(0.25)",
            "legendFormat": "25% Threshold (Warning)"
          },
          {
            "expr": "vector(0)",
            "legendFormat": "0% (Budget Exhausted)"
          }
        ],
        "type": "graph"
      }
    ]
  }
}
EOF

# Import to Grafana
kubectl create configmap grafana-dashboard-error-budget \
  --from-file=error-budget.json \
  -n monitoring \
  -o yaml --dry-run=client | kubectl apply -f -
```

#### Step 9: Create SLO Summary Dashboard

```bash
cat <<'EOF' > dashboards/slo-summary.json
{
  "dashboard": {
    "title": "SLO Summary",
    "panels": [
      {
        "title": "All SLOs Compliance",
        "targets": [
          {
            "expr": "1 - slo:sli_error:ratio_rate30d",
            "legendFormat": "{{ service }} - {{ slo }}"
          }
        ],
        "type": "bargauge",
        "options": {
          "orientation": "horizontal",
          "displayMode": "gradient"
        },
        "fieldConfig": {
          "defaults": {
            "unit": "percentunit",
            "min": 0.99,
            "max": 1,
            "thresholds": {
              "steps": [
                {"value": 0.99, "color": "red"},
                {"value": 0.995, "color": "yellow"},
                {"value": 0.999, "color": "green"}
              ]
            }
          }
        }
      },
      {
        "title": "Active SLO Violations",
        "targets": [
          {
            "expr": "ALERTS{alertname=~\".*SLO\",alertstate=\"firing\"}",
            "format": "table"
          }
        ],
        "type": "table"
      }
    ]
  }
}
EOF
```

### Phase 4: Advanced Alerting (45 minutes)

#### Step 10: Multi-Window Multi-Burn-Rate Alerts

```bash
# Implementing Google's SRE alerting strategy
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: advanced-slo-alerts
  namespace: monitoring
spec:
  groups:
  - name: slo-burn-rate-alerts
    interval: 30s
    rules:
    
    # Critical: 2% budget consumed in 1 hour (14.4x burn rate)
    # Alert if both 1h and 5m windows show high burn
    - alert: ErrorBudgetBurnCritical
      expr: |
        (
          slo:sli_error:ratio_rate5m > (14.4 * (1 - 0.999))
          and
          slo:sli_error:ratio_rate1h > (14.4 * (1 - 0.999))
        )
      for: 2m
      labels:
        severity: critical
        pagerduty: "true"
      annotations:
        summary: "Critical error budget burn rate"
        description: "Burning {{ \$value | humanizePercentage }} of 30d budget per hour"
        impact: "At current rate, error budget exhausted in {{ 100 / 14.4 | humanizeDuration }}"
        runbook_url: "https://runbooks.example.com/critical-burn"
    
    # High: 5% budget consumed in 6 hours (6x burn rate)
    - alert: ErrorBudgetBurnHigh
      expr: |
        (
          slo:sli_error:ratio_rate30m > (6 * (1 - 0.999))
          and
          slo:sli_error:ratio_rate6h > (6 * (1 - 0.999))
        )
        and
        (
          slo:sli_error:ratio_rate5m < (14.4 * (1 - 0.999))
          or
          slo:sli_error:ratio_rate1h < (14.4 * (1 - 0.999))
        )
      for: 15m
      labels:
        severity: warning
        slack: "true"
      annotations:
        summary: "High error budget burn rate"
        description: "Burning {{ \$value | humanizePercentage }} of budget"
    
    # Medium: 10% budget in 3 days (1x burn rate)
    - alert: ErrorBudgetBurnMedium
      expr: |
        (
          slo:sli_error:ratio_rate6h > (1 * (1 - 0.999))
          and
          slo:sli_error:ratio_rate3d > (1 * (1 - 0.999))
        )
      for: 1h
      labels:
        severity: info
        email: "true"
      annotations:
        summary: "Sustained error budget consumption"
        description: "Error budget burning at expected rate but consistently"
    
    # Error Budget Exhaustion Warning
    - alert: ErrorBudgetLow
      expr: |
        (
          1 - (sum(slo:sli_error:ratio_rate30d) / (1 - 0.999))
        ) < 0.25
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "Error budget running low"
        description: "Only {{ \$value | humanizePercentage }} of error budget remaining"
        action: "Consider feature freeze or rollback"
EOF
```

#### Step 11: Configure AlertManager for SLO Alerts

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: alertmanager-slo-config
  namespace: monitoring
stringData:
  alertmanager.yaml: |
    global:
      resolve_timeout: 5m
      pagerduty_url: https://events.pagerduty.com/v2/enqueue
      slack_api_url: https://hooks.slack.com/services/YOUR/WEBHOOK
    
    route:
      receiver: 'default'
      group_by: ['alertname', 'service', 'slo']
      group_wait: 10s
      group_interval: 5m
      repeat_interval: 12h
      
      routes:
      # Critical SLO violations → Page
      - match:
          severity: critical
          pagerduty: "true"
        receiver: 'pagerduty-critical'
        group_wait: 0s
        repeat_interval: 5m
      
      # Warning → Slack
      - match:
          severity: warning
          slack: "true"
        receiver: 'slack-warnings'
        repeat_interval: 4h
      
      # Info → Email
      - match:
          severity: info
        receiver: 'email-info'
        repeat_interval: 24h
    
    receivers:
    - name: 'default'
      slack_configs:
      - channel: '#slo-alerts'
        title: '{{ template "slack.default.title" . }}'
        text: |
          {{ range .Alerts }}
          *SLO*: {{ .Labels.slo }}
          *Service*: {{ .Labels.service }}
          *Severity*: {{ .Labels.severity }}
          *Summary*: {{ .Annotations.summary }}
          *Impact*: {{ .Annotations.impact }}
          *Runbook*: {{ .Annotations.runbook_url }}
          {{ end }}
    
    - name: 'pagerduty-critical'
      pagerduty_configs:
      - service_key: 'YOUR_PAGERDUTY_INTEGRATION_KEY'
        description: '{{ .GroupLabels.alertname }}: {{ .Annotations.summary }}'
        details:
          service: '{{ .GroupLabels.service }}'
          slo: '{{ .GroupLabels.slo }}'
          burn_rate: '{{ .Annotations.impact }}'
          runbook: '{{ .Annotations.runbook_url }}'
    
    - name: 'slack-warnings'
      slack_configs:
      - channel: '#slo-warnings'
        color: 'warning'
        title: 'SLO Warning: {{ .GroupLabels.slo }}'
    
    - name: 'email-info'
      email_configs:
      - to: 'sre-team@example.com'
        from: 'alertmanager@example.com'
        smarthost: 'smtp.gmail.com:587'
        auth_username: 'alertmanager@example.com'
        auth_identity: 'alertmanager@example.com'
        auth_password: 'app-password'
        headers:
          Subject: 'SLO Info: {{ .GroupLabels.slo }}'
EOF
```

### Phase 5: Testing and Validation (30 minutes)

#### Step 12: Simulate SLO Violations

```bash
# Deploy fault injector
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: fault-injector
  namespace: shop
spec:
  containers:
  - name: injector
    image: curlimages/curl
    command:
    - /bin/sh
    - -c
    - |
      # Inject 10% errors for 10 minutes
      while true; do
        # 90% success
       for i in \$(seq 1 9); do
          curl -s http://frontend/orders > /dev/null
        done
        
        # 10% error (simulate by calling non-existent endpoint)
        curl -s http://frontend/nonexistent > /dev/null
        
        sleep 1
      done
EOF

# Monitor burn rate
watch -n 5 'kubectl exec -n monitoring prometheus-0 -- \
  promtool query instant http://localhost:9090 \
  "slo:current_burn_rate:ratio{service=\"frontend\"}"'
```

#### Step 13: Verify Alert Firing

```bash
# Check AlertManager
kubectl port-forward -n monitoring svc/alertmanager 9093:9093

# Visit http://localhost:9093
# Should see ErrorBudgetBurnCritical alert

# Check Slack/PagerDuty for notifications
```

#### Step 14: Validate Error Budget Calculation

```bash
# Query error budget remaining
kubectl exec -n monitoring prometheus-0 -- \
  promtool query instant http://localhost:9090 \
  '1 - (sum(slo:sli_error:ratio_rate30d{service="frontend"}) / (1 - 0.999))'

# Should show < 100% due to injected errors

# Query burn rate
kubectl exec -n monitoring prometheus-0 -- \
  promtool query instant http://localhost:9090 \
  'slo:current_burn_rate:ratio{service="frontend"}'

# Should show > 1.0 (burning faster than sustainable)
```

## Deliverables

### 1. SLO Definitions
- [ ] 3+ SLIs defined (availability, latency, errors)
- [ ] SLOs established with realistic targets (99%, 99.9%, 99.99%)
- [ ] Error budgets calculated (0.01, 0.001, 0.0001)

### 2. Monitoring Infrastructure
- [ ] Prometheus recording rules for SLIs
- [ ] Multi-window burn rate calculations
- [ ] Error budget tracking metrics

### 3. Dashboards
- [ ] SLO summary dashboard
- [ ] Error budget dashboard
- [ ] Burn rate visualization
- [ ] Service-level SLO details

### 4. Alerts
- [ ] Multi-window multi-burn-rate alerts
- [ ] Page alert (14.4x burn in 1h)
- [ ] Ticket alert (6x burn in 6h)
- [ ] Warning alert (1x burn in 3d)
- [ ] Error budget low alert (<25%)

### 5. Documentation
- [ ] SLO definitions document
- [ ] Runbooks for each SLO violation
- [ ] Error budget policy
- [ ] Incident response procedures

## Runbook Example

```markdown
# Runbook: API Availability SLO Breach

## Alert: ErrorBudgetBurnCritical

### Severity: Critical (Page)

### Summary
API Gateway availability SLO is burning error budget at 14.4x the sustainable rate. At this rate, the entire 30-day error budget will be exhausted in 2 hours.

### Impact
- User-facing API experiencing elevated error rates
- Customer transactions may be failing
- SLO breach imminent if not resolved

### Triage Steps

1. **Check recent deployments**
   ```bash
   kubectl rollout history deployment/api-gateway -n production
   ```
   
2. **View error distribution**
   ```bash
   # Grafana: API Error Breakdown dashboard
   # Look for error codes, endpoints, clients
   ```

3. **Check dependencies**
   ```bash
   # Are backend services healthy?
   kubectl get pods -n production
   ```

### Resolution Steps

**If recent deployment:**
```bash
# Rollback immediately
kubectl rollout undo deployment/api-gateway -n production
```

**If dependency failure:**
```bash
# Enable circuit breaker
kubectl apply -f circuit-breaker-config.yaml
```

**If traffic spike:**
```bash
# Scale up
kubectl scale deployment/api-gateway --replicas=10 -n production
```

### Post-Incident

1. Update postmortem template
2. Calculate error budget consumed
3. Decide on feature freeze if <25% budget remaining
```

## Key Learnings

- SLOs must align with user experience, not system metrics
- Multi-window alerts reduce noise and false positives
- Error budgets enable data-driven risk decisions
- Burn rate alerts detect issues before SLO breach
- Recording rules improve query performance
- Runbooks are essential for effective incident response

## References

- [Google SRE Book - SLIs, SLOs, and SLAs](https://sre.google/sre-book/service-level-objectives/)
- [Google SRE Workbook - Alerting on SLOs](https://sre.google/workbook/alerting-on-slos/)
- [Sloth Documentation](https://sloth.dev/)
- [Multi-Window Multi-Burn-Rate Alerts](https://sre.google/workbook/alerting-on-slos/#6-multiwindow-multi-burn-rate-alerts)
