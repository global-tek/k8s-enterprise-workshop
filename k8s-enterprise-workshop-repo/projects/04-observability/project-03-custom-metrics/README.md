# Project 03: Custom Metrics and Business KPI Tracking

## Project Overview

Implement custom application metrics and business KPI tracking beyond standard infrastructure metrics. Build custom Prometheus exporters, instrument applications with domain-specific metrics, and create business-focused dashboards that connect technical performance to business outcomes.

## Project Objectives

- Design and implement custom business metrics
- Build Prometheus exporters for third-party systems
- Instrument applications with domain-specific metrics
- Create business KPI dashboards for stakeholders
- Correlate technical metrics with business outcomes
- Implement RED (Rate, Errors, Duration) metrics for all services
- Track user journey completion rates

## Technologies Used

- **Prometheus**: Metrics collection and storage
- **Grafana**: Business dashboards
- **Custom Exporters**: Go/Python/Node.js exporters
- **Prometheus Client Libraries**: Instrumentation
- **StatsD/Telegraf**: Third-party metric bridge (optional)
- **PostgreSQL Exporter**: Database metrics
- **Redis Exporter**: Cache metrics

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│          Custom Metrics & Business KPIs Architecture         │
└─────────────────────────────────────────────────────────────┘

                    Business Layer
    ┌────────────────────────────────────────────┐
    │         Business KPI Dashboard             │
    │  - Revenue per minute                      │
    │  - Conversion rate                         │
    │  - Cart abandonment                        │
    │  - Average order value                     │
    │  - Customer satisfaction score             │
    └────────────────┬───────────────────────────┘
                     │
         ┌───────────┼───────────┐
         │           │           │
    ┌────▼────┐ ┌───▼────┐ ┌───▼────┐
    │e-commerce│ │Payment │ │Support │
    │ Metrics │ │ Metrics│ │ Metrics│
    └────┬────┘ └───┬────┘ └───┬────┘
         │          │          │
         └──────────┴──────────┘
                    │
              Application Layer
    ┌───────────────┴────────────────┐
    │   Custom Application Metrics    │
    │                                 │
    │  Frontend Service:              │
    │  - page_views_total             │
    │  - user_sessions_active         │
    │  - cart_items_total             │
    │                                 │
    │  Orders Service:                │
    │  - orders_total{status}         │
    │  - order_value_dollars          │
    │  - order_processing_duration    │
    │                                 │
    │  Inventory Service:             │
    │  - inventory_items{product}     │
    │  - stockouts_total              │
    │  - reorder_triggers_total       │
    └─────────────────────────────────┘
                    │
         ┌──────────┼──────────┐
         │          │          │
    ┌────▼────┐┌───▼────┐┌───▼────┐
    │ Custom  ││Payment ││Database│
    │Exporter ││Gateway ││Exporter│
    │         ││Exporter││        │
    └────┬────┘└───┬────┘└───┬────┘
         │         │         │
         └─────────┴─────────┘
                   │
            ┌──────▼──────┐
            │ Prometheus  │
            │             │
            │ - Scraping  │
            │ - Storage   │
            │ - Rules     │
            └─────────────┘

Metric Types:
┌──────────┬──────────┬──────────┬──────────┐
│ Counter  │ Gauge    │Histogram │ Summary  │
│(monotonic│(up/down) │(buckets) │(quantile)│
│increase) │          │          │          │
└──────────┴──────────┴──────────┴──────────┘
```

## Duration

4-5 hours

## Project Structure

```
projects/04-observability/project-03-custom-metrics/
├── README.md
├── exporters/
│   ├── payment-gateway-exporter/
│   │   ├── main.go
│   │   ├── Dockerfile
│   │   └── k8s/deployment.yaml
│   ├── business-metrics-exporter/
│   │   ├── exporter.py
│   │   ├── requirements.txt
│   │   ├── Dockerfile
│   │   └── k8s/deployment.yaml
│   └── order-stats-exporter/
│       ├── index.js
│       ├── package.json
│       └── Dockerfile
├── instrumentation/
│   ├── frontend/
│   │   └── metrics.js
│   ├── orders/
│   │   └── metrics.go
│   └── inventory/
│       └── metrics.py
├── dashboards/
│   ├── business-kpis.json
│   ├── user-journey.json
│   ├── revenue-metrics.json
│   └── red-metrics.json
├── prometheus/
│   ├── recording-rules.yaml
│   └── scrape-configs.yaml
└── docs/
    ├── metric-definitions.md
    └── kpi-playbook.md
```

## Implementation Steps

### Phase 1: Design Custom Metrics (30 minutes)

#### Step 1: Define Business KPIs

```yaml
# Business KPIs to track
kpis:
  revenue:
    - name: revenue_per_minute_dollars
      description: "Real-time revenue generation"
      type: gauge
      source: orders service
    
    - name: average_order_value_dollars
      description: "Average order value"
      type: gauge
      source: derived from orders_total and revenue_total
  
  conversion:
    - name: checkout_conversion_rate
      description: "Percentage of carts that complete checkout"
      type: gauge
      calculation: "(checkouts_completed / carts_created) * 100"
    
    - name: cart_abandonment_rate
      description: "Percentage of carts abandoned"
      type: gauge
      calculation: "1 - checkout_conversion_rate"
  
  engagement:
    - name: active_users_count
      description: "Currently active users"
      type: gauge
      source: frontend service
    
    - name: session_duration_seconds
      description: "Average session duration"
      type: histogram
      buckets: [60, 300, 900, 1800, 3600]
  
  operations:
    - name: inventory_stockouts_total
      description: "Products out of stock"
      type: counter
      source: inventory service
    
    - name: payment_failures_total
      description: "Failed payment transactions"
      type: counter
      labels: [reason, payment_method]
```

#### Step 2: Design Application Metrics (RED Method)

```yaml
# RED Metrics for each service
# Rate - Errors - Duration

services:
  frontend:
    rate:
      - http_requests_total{job="frontend"}
      - page_views_total{page}
    errors:
      - http_requests_total{job="frontend",status_code=~"5.."}
      - javascript_errors_total{page}
    duration:
      - http_request_duration_seconds{job="frontend"}
      - page_load_duration_seconds{page}
  
  orders:
    rate:
      - orders_created_total{status}
      - http_requests_total{job="orders"}
    errors:
      - orders_failed_total{reason}
      - http_requests_total{job="orders",status_code=~"5.."}
    duration:
      - order_processing_duration_seconds
      - http_request_duration_seconds{job="orders"}
  
  inventory:
    rate:
      - inventory_checks_total
      - inventory_updates_total{operation}
    errors:
      - inventory_errors_total{type}
      - stockouts_total{product}
    duration:
      - inventory_operation_duration_seconds{operation}
```

### Phase 2: Instrument Applications (90 minutes)

#### Step 3: Add Metrics to Frontend (Node.js)

```javascript
// instrumentation/frontend/metrics.js
const promClient = require('prom-client');

const register = new promClient.Registry();

// RED Metrics
const httpRequestsTotal = new promClient.Counter({
  name: 'http_requests_total',
  help: 'Total HTTP requests',
  labelNames: ['method', 'path', 'status_code'],
  registers: [register]
});

const httpRequestDuration = new promClient.Histogram({
  name: 'http_request_duration_seconds',
  help: 'HTTP request duration',
  labelNames: ['method', 'path'],
  buckets: [0.1, 0.3, 0.5, 0.7, 1, 3, 5, 7, 10],
  registers: [register]
});

// Business Metrics
const pageViews = new promClient.Counter({
  name: 'page_views_total',
  help: 'Total page views',
  labelNames: ['page', 'user_type'],
  registers: [register]
});

const activeUsers = new promClient.Gauge({
  name: 'active_users_count',
  help: 'Number of active users',
  registers: [register]
});

const cartItems = new promClient.Gauge({
  name: 'cart_items_total',
  help: 'Total items in all active carts',
  labelNames: ['user_id'],
  registers: [register]
});

const cartsCreated = new promClient.Counter({
  name: 'carts_created_total',
  help: 'Total shopping carts created',
  registers: [register]
});

const checkoutsCompleted = new promClient.Counter({
  name: 'checkouts_completed_total',
  help: 'Total completed checkouts',
  labelNames: ['payment_method'],
  registers: [register]
});

const sessionDuration = new promClient.Histogram({
  name: 'session_duration_seconds',
  help: 'User session duration',
  buckets: [60, 300, 900, 1800, 3600, 7200],
  registers: [register]
});

// User Journey Metrics
const journeySteps = new promClient.Counter({
  name: 'user_journey_steps_total',
  help: 'User journey step completions',
  labelNames: ['step', 'completed'],
  registers: [register]
});

// Track: browse → add_to_cart → checkout → payment → confirmation
const journeyFunnelGauge = new promClient.Gauge({
  name: 'user_journey_funnel',
  help: 'Current count at each funnel step',
  labelNames: ['step'],
  registers: [register]
});

// Export metrics
module.exports = {
  register,
  httpRequestsTotal,
  httpRequestDuration,
  pageViews,
  activeUsers,
  cartItems,
  cartsCreated,
  checkoutsCompleted,
  sessionDuration,
  journeySteps,
  journeyFunnelGauge
};

// Example usage in Express app
const express = require('express');
const metrics = require('./metrics');

const app = express();

// Middleware to track requests
app.use((req, res, next) => {
  const start = Date.now();
  
  res.on('finish', () => {
    const duration = (Date.now() - start) / 1000;
    metrics.httpRequestsTotal.labels(req.method, req.path, res.statusCode).inc();
    metrics.httpRequestDuration.labels(req.method, req.path).observe(duration);
  });
  
  next();
});

// Track page views
app.get('/', (req, res) => {
  metrics.pageViews.labels('home', req.user ? 'authenticated' : 'anonymous').inc();
  res.send('Home Page');
});

app.get('/product/:id', (req, res) => {
  metrics.pageViews.labels('product', req.user ? 'authenticated' : 'anonymous').inc();
  // ... render product page
});

// Track cart actions
app.post('/cart/add', (req, res) => {
  metrics.cartItems.labels(req.user.id).inc();
  metrics.journeySteps.labels('add_to_cart', 'true').inc();
  metrics.journeyFunnelGauge.labels('cart').inc();
  // ... add to cart logic
});

// Track checkouts
app.post('/checkout', (req, res) => {
  metrics.checkoutsCompleted.labels(req.body.payment_method).inc();
  metrics.journeySteps.labels('checkout', 'true').inc();
  metrics.journeyFunnelGauge.labels('checkout').inc();
  // ... checkout logic
});

// Expose metrics endpoint
app.get('/metrics', async (req, res) => {
  res.set('Content-Type', metrics.register.contentType);
  res.end(await metrics.register.metrics());
});

// Track active sessions
setInterval(() => {
  // Count active sessions from session store
  const activeSessions = sessionStore.length;
  metrics.activeUsers.set(activeSessions);
}, 10000);
```

#### Step 4: Add Metrics to Orders Service (Go)

```go
// instrumentation/orders/metrics.go
package metrics

import (
    "github.com/prometheus/client_golang/prometheus"
    "github.com/prometheus/client_golang/prometheus/promauto"
)

var (
    // RED Metrics
    OrdersTotal = promauto.NewCounterVec(
        prometheus.CounterOpts{
            Name: "orders_total",
            Help: "Total orders created",
        },
        []string{"status"},
    )
    
    OrdersFailedTotal = promauto.NewCounterVec(
        prometheus.CounterOpts{
            Name: "orders_failed_total",
            Help: "Total failed orders",
        },
        []string{"reason"},
    )
    
    OrderProcessingDuration = promauto.NewHistogramVec(
        prometheus.HistogramOpts{
            Name:    "order_processing_duration_seconds",
            Help:    "Order processing duration",
            Buckets: []float64{0.1, 0.5, 1, 2, 5, 10, 30},
        },
        []string{"status"},
    )
    
    // Business Metrics
    OrderValueDollars = promauto.NewHistogramVec(
        prometheus.HistogramOpts{
            Name:    "order_value_dollars",
            Help:    "Order value in dollars",
            Buckets: []float64{10, 25, 50, 100, 250, 500, 1000},
        },
        []string{"currency"},
    )
    
    RevenueTotal = promauto.NewCounterVec(
        prometheus.CounterOpts{
            Name: "revenue_total_dollars",
            Help: "Total revenue in dollars",
        },
        []string{"currency"},
    )
    
    OrderItemsCount = promauto.NewHistogram(
        prometheus.HistogramOpts{
            Name:    "order_items_count",
            Help:    "Number of items per order",
            Buckets: []float64{1, 2, 3, 5, 10, 20, 50},
        },
    )
    
    DiscountsAppliedTotal = promauto.NewCounterVec(
        prometheus.CounterOpts{
            Name: "discounts_applied_total",
            Help: "Total discounts applied",
        },
        []string{"discount_type"},
    )
    
    DiscountAmountDollars = promauto.NewCounter(
        prometheus.CounterOpts{
            Name: "discount_amount_total_dollars",
            Help: "Total discount amount in dollars",
        },
    )
)

// Example usage
func ProcessOrder(order Order) error {
    start := time.Now()
    
    // Process order...
    err := orderService.Create(order)
    
    duration := time.Since(start).Seconds()
    
    if err != nil {
        OrdersFailedTotal.WithLabelValues(err.Error()).Inc()
        OrderProcessingDuration.WithLabelValues("failed").Observe(duration)
        return err
    }
    
    // Record success metrics
    OrdersTotal.WithLabelValues("completed").Inc()
    OrderProcessingDuration.WithLabelValues("completed").Observe(duration)
    OrderValueDollars.WithLabelValues(order.Currency).Observe(order.TotalAmount)
    RevenueTotal.WithLabelValues(order.Currency).Add(order.TotalAmount)
    OrderItemsCount.Observe(float64(len(order.Items)))
    
    // Record discount metrics
    if order.DiscountApplied {
        DiscountsAppliedTotal.WithLabelValues(order.DiscountType).Inc()
        DiscountAmountDollars.Add(order.DiscountAmount)
    }
    
    return nil
}
```

### Phase 3: Build Custom Exporters (90 minutes)

#### Step 5: Create Payment Gateway Exporter (Go)

```go
// exporters/payment-gateway-exporter/main.go
package main

import (
    "encoding/json"
    "log"
    "net/http"
    "time"
    
    "github.com/prometheus/client_golang/prometheus"
    "github.com/prometheus/client_golang/prometheus/promhttp"
)

type PaymentGatewayClient struct {
    baseURL string
    apiKey  string
}

type PaymentStats struct {
    TotalTransactions int     `json:"total_transactions"`
    SuccessfulTxns    int     `json:"successful_transactions"`
    FailedTxns        int     `json:"failed_transactions"`
    TotalAmountUSD    float64 `json:"total_amount_usd"`
    AverageAmountUSD  float64 `json:"average_amount_usd"`
}

var (
    paymentTransactionsTotal = prometheus.NewGaugeVec(
        prometheus.GaugeOpts{
            Name: "payment_transactions_total",
            Help: "Total payment transactions",
        },
        []string{"status"},
    )
    
    paymentAmountTotal = prometheus.NewGauge(
        prometheus.GaugeOpts{
            Name: "payment_amount_total_usd",
            Help: "Total payment amount in USD",
        },
    )
    
    paymentSuccessRate = prometheus.NewGauge(
        prometheus.GaugeOpts{
            Name: "payment_success_rate",
            Help: "Payment success rate (0-1)",
        },
    )
    
    paymentMethodDistribution = prometheus.NewGaugeVec(
        prometheus.GaugeOpts{
            Name: "payment_method_distribution",
            Help: "Distribution of payment methods",
        },
        []string{"method"},
    )
)

func init() {
    prometheus.MustRegister(paymentTransactionsTotal)
    prometheus.MustRegister(paymentAmountTotal)
    prometheus.MustRegister(paymentSuccessRate)
    prometheus.MustRegister(paymentMethodDistribution)
}

func (c *PaymentGatewayClient) GetStats() (*PaymentStats, error) {
    // Call payment gateway API
    req, _ := http.NewRequest("GET", c.baseURL+"/api/v1/stats", nil)
    req.Header.Set("Authorization", "Bearer "+c.apiKey)
    
    client := &http.Client{Timeout: 10 * time.Second}
    resp, err := client.Do(req)
    if err != nil {
        return nil, err
    }
    defer resp.Body.Close()
    
    var stats PaymentStats
    if err := json.NewDecoder(resp.Body).Decode(&stats); err != nil {
        return nil, err
    }
    
    return &stats, nil
}

func updateMetrics(client *PaymentGatewayClient) {
    stats, err := client.GetStats()
    if err != nil {
        log.Printf("Error fetching payment stats: %v", err)
        return
    }
    
    // Update Prometheus metrics
    paymentTransactionsTotal.WithLabelValues("successful").Set(float64(stats.SuccessfulTxns))
    paymentTransactionsTotal.WithLabelValues("failed").Set(float64(stats.FailedTxns))
    paymentAmountTotal.Set(stats.TotalAmountUSD)
    
    if stats.TotalTransactions > 0 {
        successRate := float64(stats.SuccessfulTxns) / float64(stats.TotalTransactions)
        paymentSuccessRate.Set(successRate)
    }
    
    // Fetch payment method distribution
    // (Simplified - actual implementation would call another API endpoint)
    paymentMethodDistribution.WithLabelValues("credit_card").Set(45.0)
    paymentMethodDistribution.WithLabelValues("paypal").Set(30.0)
    paymentMethodDistribution.WithLabelValues("apple_pay").Set(15.0)
    paymentMethodDistribution.WithLabelValues("google_pay").Set(10.0)
}

func main() {
    client := &PaymentGatewayClient{
        baseURL: "https://api.paymentgateway.com",
        apiKey:  "your-api-key",
    }
    
    // Update metrics every 30s
    go func() {
        for {
            updateMetrics(client)
            time.Sleep(30 * time.Second)
        }
    }()
    
    // Expose metrics
    http.Handle("/metrics", promhttp.Handler())
    http.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) {
        w.WriteHeader(http.StatusOK)
        w.Write([]byte("OK"))
    })
    
    log.Println("Payment Gateway Exporter listening on :9101")
    log.Fatal(http.ListenAndServe(":9101", nil))
}
```

```dockerfile
# exporters/payment-gateway-exporter/Dockerfile
FROM golang:1.21-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o exporter .

FROM alpine:latest
WORKDIR /root/
COPY --from=builder /app/exporter .
EXPOSE 9101
CMD ["./exporter"]
```

```yaml
# exporters/payment-gateway-exporter/k8s/deployment.yaml
apiVersion: v1
kind: Secret
metadata:
  name: payment-gateway-credentials
  namespace: monitoring
stringData:
  api-key: "your-payment-gateway-api-key"
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment-gateway-exporter
  namespace: monitoring
spec:
  replicas: 1
  selector:
    matchLabels:
      app: payment-gateway-exporter
  template:
    metadata:
      labels:
        app: payment-gateway-exporter
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "9101"
        prometheus.io/path: "/metrics"
    spec:
      containers:
      - name: exporter
        image: myregistry/payment-gateway-exporter:v1
        ports:
        - containerPort: 9101
        env:
        - name: PAYMENT_GATEWAY_API_KEY
          valueFrom:
            secretKeyRef:
              name: payment-gateway-credentials
              key: api-key
        livenessProbe:
          httpGet:
            path: /health
            port: 9101
        readinessProbe:
          httpGet:
            path: /health
            port: 9101
---
apiVersion: v1
kind: Service
metadata:
  name: payment-gateway-exporter
  namespace: monitoring
spec:
  selector:
    app: payment-gateway-exporter
  ports:
  - port: 9101
    targetPort: 9101
```

#### Step 6: Create Business Metrics Exporter (Python)

```python
# exporters/business-metrics-exporter/exporter.py
import psycopg2
import time
from prometheus_client import start_http_server, Gauge, Counter
import os

# Database connection
DB_HOST = os.getenv('DB_HOST', 'postgres')
DB_NAME = os.getenv('DB_NAME', 'shop')
DB_USER = os.getenv('DB_USER', 'postgres')
DB_PASS = os.getenv('DB_PASS', 'password')

# Prometheus metrics
revenue_per_minute = Gauge('revenue_per_minute_dollars', 'Revenue generated per minute')
average_order_value = Gauge('average_order_value_dollars', 'Average order value')
daily_orders = Gauge('daily_orders_count', 'Number of orders today')
conversion_rate = Gauge('checkout_conversion_rate', 'Cart to checkout conversion rate')
top_products = Gauge('top_products_sold', 'Top selling products', ['product_id', 'product_name'])
customer_lifetime_value = Gauge('customer_lifetime_value_dollars', 'Average customer LTV',  ['segment'])

def get_db_connection():
    return psycopg2.connect(
        host=DB_HOST,
        database=DB_NAME,
        user=DB_USER,
        password=DB_PASS
    )

def calculate_revenue_per_minute():
    """Calculate revenue in last minute"""
    conn = get_db_connection()
    cur = conn.cursor()
    
    query = """
        SELECT COALESCE(SUM(total_amount), 0) as revenue
        FROM orders
        WHERE created_at >= NOW() - INTERVAL '1 minute'
        AND status = 'completed'
    """
    
    cur.execute(query)
    result = cur.fetchone()
    revenue = float(result[0]) if result else 0.0
    
    revenue_per_minute.set(revenue)
    
    cur.close()
    conn.close()

def calculate_average_order_value():
    """Calculate average order value (last 24h)"""
    conn = get_db_connection()
    cur = conn.cursor()
    
    query = """
        SELECT COALESCE(AVG(total_amount), 0) as avg_order
        FROM orders
        WHERE created_at >= NOW() - INTERVAL '24 hours'
        AND status = 'completed'
    """
    
    cur.execute(query)
    result = cur.fetchone()
    avg = float(result[0]) if result else 0.0
    
    average_order_value.set(avg)
    
    cur.close()
    conn.close()

def calculate_conversion_rate():
    """Calculate conversion rate (carts to orders)"""
    conn = get_db_connection()
    cur = conn.cursor()
    
    query = """
        WITH cart_stats AS (
            SELECT 
                (SELECT COUNT(*) FROM carts WHERE created_at >= NOW() - INTERVAL '24 hours') as carts,
                (SELECT COUNT(*) FROM orders WHERE created_at >= NOW() - INTERVAL '24 hours') as orders
        )
        SELECT 
            CASE WHEN carts > 0 
            THEN (orders::float / carts::float) 
            ELSE 0 
            END as conversion
        FROM cart_stats
    """
    
    cur.execute(query)
    result = cur.fetchone()
    rate = float(result[0]) if result else 0.0
    
    conversion_rate.set(rate)
    
    cur.close()
    conn.close()

def update_top_products():
    """Get top 10 selling products"""
    conn = get_db_connection()
    cur = conn.cursor()
    
    query = """
        SELECT 
            p.id,
            p.name,
            COUNT(oi.id) as sold_count
        FROM products p
        JOIN order_items oi ON p.id = oi.product_id
        JOIN orders o ON oi.order_id = o.id
        WHERE o.created_at >= NOW() - INTERVAL '24 hours'
        AND o.status = 'completed'
        GROUP BY p.id, p.name
        ORDER BY sold_count DESC
        LIMIT 10
    """
    
    cur.execute(query)
    results = cur.fetchall()
    
    for product_id, product_name, count in results:
        top_products.labels(product_id=str(product_id), product_name=product_name).set(count)
    
    cur.close()
    conn.close()

def collect_metrics():
    """Main metrics collection loop"""
    while True:
        try:
            calculate_revenue_per_minute()
            calculate_average_order_value()
            calculate_conversion_rate()
            update_top_products()
        except Exception as e:
            print(f"Error collecting metrics: {e}")
        
        time.sleep(60)  # Update every minute

if __name__ == '__main__':
    # Start Prometheus HTTP server
    start_http_server(9102)
    print("Business Metrics Exporter listening on :9102")
    
    # Start metrics collection
    collect_metrics()
```

### Phase 4: Create Business Dashboards (60 minutes)

#### Step 7: Build Business KPI Dashboard

```json
// dashboards/business-kpis.json
{
  "dashboard": {
    "title": "Business KPIs",
    "uid": "business-kpis",
    "panels": [
      {
        "title": "Revenue Per Minute",
        "gridPos": {"h": 6, "w": 8, "x": 0, "y": 0},
        "targets": [{
          "expr": "revenue_per_minute_dollars"
        }],
        "type": "stat",
        "fieldConfig": {
          "defaults": {
            "unit": "currencyUSD",
            "color": {"mode": "thresholds"},
            "thresholds": {
              "steps": [
                {"value": 0, "color": "red"},
                {"value": 50, "color": "yellow"},
                {"value": 100, "color": "green"}
              ]
            }
          }
        }
      },
      {
        "title": "Conversion Rate",
        "gridPos": {"h": 6, "w": 8, "x": 8, "y": 0},
        "targets": [{
          "expr": "checkout_conversion_rate * 100"
        }],
        "type": "stat",
        "fieldConfig": {
          "defaults": {
            "unit": "percent",
            "thresholds": {
              "steps": [
                {"value": 0, "color": "red"},
                {"value": 2, "color": "yellow"},
                {"value": 5, "color": "green"}
              ]
            }
          }
        }
      },
      {
        "title": "Average Order Value",
        "gridPos": {"h": 6, "w": 8, "x": 16, "y": 0},
        "targets": [{
          "expr": "average_order_value_dollars"
        }],
        "type": "stat",
        "fieldConfig": {
          "defaults": {
            "unit": "currencyUSD"
          }
        }
      },
      {
        "title": "Revenue Over Time",
        "gridPos": {"h": 8, "w": 12, "x": 0, "y": 6},
        "targets": [{
          "expr": "sum(rate(revenue_total_dollars[5m])) * 60",
          "legendFormat": "Revenue/min"
        }],
        "type": "graph"
      },
      {
        "title": "Orders by Status",
        "gridPos": {"h": 8, "w": 12, "x": 12, "y": 6},
        "targets": [{
          "expr": "sum(rate(orders_total[5m])) by (status)",
          "legendFormat": "{{ status }}"
        }],
        "type": "graph"
      },
      {
        "title": "Top Products Sold (24h)",
        "gridPos": {"h": 10, "w": 24, "x": 0, "y": 14},
        "targets": [{
          "expr": "topk(10, top_products_sold)",
          "legendFormat": "{{ product_name }}"
        }],
        "type": "bargauge",
        "options": {
          "orientation": "horizontal"
        }
      },
      {
        "title": "User Journey Funnel",
        "gridPos": {"h": 10, "w": 12, "x": 0, "y": 24},
        "targets": [
          {"expr": "user_journey_funnel{step=\"browse\"}", "legendFormat": "Browse"},
          {"expr": "user_journey_funnel{step=\"cart\"}", "legendFormat": "Add to Cart"},
          {"expr": "user_journey_funnel{step=\"checkout\"}", "legendFormat": "Checkout"},
          {"expr": "user_journey_funnel{step=\"payment\"}", "legendFormat": "Payment"},
          {"expr": "user_journey_funnel{step=\"confirmation\"}", "legendFormat": "Confirmation"}
        ],
        "type": "bargauge"
      },
      {
        "title": "Payment Method Distribution",
        "gridPos": {"h": 10, "w": 12, "x": 12, "y": 24},
        "targets": [{
          "expr": "payment_method_distribution",
          "legendFormat": "{{ method }}"
        }],
        "type": "piechart"
      }
    ]
  }
}
```

### Phase 5: Prometheus Configuration and Recording Rules (30 minutes)

#### Step 8: Add Scrape Configs

```yaml
# prometheus/scrape-configs.yaml
scrape_configs:
  # Payment Gateway Exporter
  - job_name: 'payment-gateway-exporter'
    kubernetes_sd_configs:
    - role: pod
      namespaces:
        names:
        - monitoring
    relabel_configs:
    - source_labels: [__meta_kubernetes_pod_label_app]
      action: keep
      regex: payment-gateway-exporter
    - source_labels: [__meta_kubernetes_pod_annotation_prometheus_io_scrape]
      action: keep
      regex: true
    - source_labels: [__meta_kubernetes_pod_annotation_prometheus_io_path]
      action: replace
      target_label: __metrics_path__
      regex: (.+)
    - source_labels: [__address__, __meta_kubernetes_pod_annotation_prometheus_io_port]
      action: replace
      regex: ([^:]+)(?::\d+)?;(\d+)
      replacement: $1:$2
      target_label: __address__
  
  # Business Metrics Exporter
  - job_name: 'business-metrics-exporter'
    static_configs:
    - targets: ['business-metrics-exporter:9102']
```

#### Step 9: Create Recording Rules for Business Metrics

```yaml
# prometheus/recording-rules.yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: business-recording-rules
  namespace: monitoring
spec:
  groups:
  - name: business-metrics
    interval: 30s
    rules:
    # Revenue calculations
    - record: business:revenue:rate5m
      expr: sum(rate(revenue_total_dollars[5m])) * 300
    
    - record: business:revenue:hourly
      expr: sum(increase(revenue_total_dollars[1h]))
    
    - record: business:revenue:daily
      expr: sum(increase(revenue_total_dollars[24h]))
    
    # Order metrics
    - record: business:orders:rate5m
      expr: sum(rate(orders_total{status="completed"}[5m]))
    
    - record: business:orders:success_rate
      expr: |
        sum(rate(orders_total{status="completed"}[5m]))
        /
        sum(rate(orders_total[5m]))
    
    # Conversion funnel
    - record: business:funnel:browse_to_cart
      expr: |
        sum(user_journey_funnel{step="cart"})
        /
        sum(user_journey_funnel{step="browse"})
    
    - record: business:funnel:cart_to_checkout
      expr: |
        sum(user_journey_funnel{step="checkout"})
        /
        sum(user_journey_funnel{step="cart"})
    
    - record: business:funnel:checkout_to_payment
      expr: |
        sum(user_journey_funnel{step="payment"})
        /
        sum(user_journey_funnel{step="checkout"})
    
    - record: business:funnel:overall_conversion
      expr: |
        sum(user_journey_funnel{step="confirmation"})
        /
        sum(user_journey_funnel{step="browse"})
```

## Deliverables

- [ ] Custom metrics instrumented in 3+ services
- [ ] 2+ custom exporters deployed (payment gateway, business metrics)
- [ ] Business KPI dashboard created
- [ ] User journey funnel dashboard
- [ ] RED metrics dashboard for all services
- [ ] Recording rules for business calculations
- [ ] Documentation of all custom metrics
- [ ] KPI playbook for stakeholders

## Validation

```bash
# Verify custom metrics
curl http://frontend:3000/metrics | grep business
curl http://payment-gateway-exporter:9101/metrics | grep payment
curl http://business-metrics-exporter:9102/metrics | grep revenue

# Query business metrics in Prometheus
kubectl port-forward -n monitoring svc/prometheus 9090:9090
# Query: revenue_per_minute_dollars
# Query: checkout_conversion_rate
# Query: business:funnel:overall_conversion
```

## Key Learnings

- Custom metrics connect technical performance to business outcomes
- Exporters bridge third-party systems into Prometheus
- Recording rules improve dashboard query performance
- Business KPIs require domain knowledge and stakeholder input
- Metric naming conventions ensure consistency
- Label cardinality must be managed carefully

## References

- [Prometheus Best Practices](https://prometheus.io/docs/practices/)
- [Prometheus Client Libraries](https://prometheus.io/docs/instrumenting/clientlibs/)
- [RED Method](https://www.weave.works/blog/the-red-method-key-metrics-for-microservices-architecture/)
- [Writing Exporters](https://prometheus.io/docs/instrumenting/writing_exporters/)
