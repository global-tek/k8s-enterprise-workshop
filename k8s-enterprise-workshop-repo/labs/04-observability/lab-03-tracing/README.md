# Lab 03: Distributed Tracing - Jaeger

## Objective
Deploy Jaeger for distributed tracing to track requests across microservices, analyze latency, and identify performance bottlenecks in distributed systems.

## Duration
90 minutes

## Prerequisites
- Kubernetes cluster (1.21+)
- kubectl installed
- Helm installed
- Understanding of microservices architecture
- Basic knowledge of OpenTelemetry/OpenTracing

## Learning Outcomes
- Deploy Jaeger with production configuration
- Instrument applications for tracing
- Understand trace, span, and context propagation
- Analyze request flows across services
- Identify latency bottlenecks
- Configure sampling strategies
- Integrate tracing with metrics and logs

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                  Microservices Application                      │
│                                                                 │
│  ┌─────────────┐      ┌─────────────┐      ┌─────────────┐   │
│  │  Frontend   │─────▶│  Auth Svc   │─────▶│  Database   │   │
│  │  Service    │      │             │      │             │   │
│  └──────┬──────┘      └─────────────┘      └─────────────┘   │
│         │                                                      │
│         │                                                      │
│         ▼                                                      │
│  ┌─────────────┐      ┌─────────────┐                        │
│  │  Backend    │─────▶│  Payment    │                        │
│  │  Service    │      │  Service    │                        │
│  └─────────────┘      └─────────────┘                        │
│                                                                 │
│         │ Each service sends spans with trace context          │
└─────────┼──────────────────────────────────────────────────────┘
          │
          │ OTLP/HTTP or UDP
          │
┌─────────▼──────────────────────────────────────────────────────┐
│              Jaeger Stack                                       │
│                                                                 │
│  ┌─────────────────────────────────────────────────────┐      │
│  │       Jaeger Collector                              │      │
│  │  - Receives spans from applications                 │      │
│  │  - Validates and processes                          │      │
│  │  - Batches for storage                              │      │
│  └────────────────┬────────────────────────────────────┘      │
│                   │                                             │
│                   ▼                                             │
│  ┌─────────────────────────────────────────────────────┐      │
│  │       Storage Backend (Elasticsearch)               │      │
│  │  - Stores traces and spans                          │      │
│  │  - Indexed for fast queries                         │      │
│  └────────────────┬────────────────────────────────────┘      │
│                   │                                             │
│                   ▼                                             │
│  ┌─────────────────────────────────────────────────────┐      │
│  │       Jaeger Query                                  │      │
│  │  - Query API for traces                             │      │
│  │  - Serves UI                                         │      │
│  └─────────────────────────────────────────────────────┘      │
│                   │                                             │
│                   ▼                                             │
│  ┌─────────────────────────────────────────────────────┐      │
│  │       Jaeger UI                                     │      │
│  │  - Search traces                                    │      │
│  │  - View trace timeline                              │      │
│  │  - Service dependency graph                         │      │
│  └─────────────────────────────────────────────────────┘      │
└─────────────────────────────────────────────────────────────────┘
```

## Step-by-Step Instructions

### Step 1: Install Jaeger Operator

> **What:** Install Jaeger Operator.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# Create namespace
kubectl create namespace observability

# Install Jaeger Operator
kubectl create -f https://github.com/jaegertracing/jaeger-operator/releases/download/v1.51.0/jaeger-operator.yaml -n observability

# Wait for operator
kubectl wait --for=condition=ready pod \
  -l name=jaeger-operator \
  -n observability \
  --timeout=180s
```

### Step 2: Deploy Elasticsearch for Storage

> **What:** Deploy Elasticsearch for Storage.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# For production, use Elasticsearch for trace storage
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: elasticsearch
  namespace: observability
spec:
  ports:
  - port: 9200
    name: http
  selector:
    app: elasticsearch
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: elasticsearch
  namespace: observability
spec:
  serviceName: elasticsearch
  replicas: 1
  selector:
    matchLabels:
      app: elasticsearch
  template:
    metadata:
      labels:
        app: elasticsearch
    spec:
      containers:
      - name: elasticsearch
        image: docker.elastic.co/elasticsearch/elasticsearch:7.17.10
        env:
        - name: discovery.type
          value: single-node
        - name: ES_JAVA_OPTS
          value: "-Xms1g -Xmx1g"
        ports:
        - containerPort: 9200
          name: http
        volumeMounts:
        - name: data
          mountPath: /usr/share/elasticsearch/data
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 20Gi
EOF

# Wait for Elasticsearch
kubectl wait --for=condition=ready pod \
  -l app=elasticsearch \
  -n observability \
  --timeout=300s
```

### Step 3: Deploy Jaeger with Production Strategy

> **What:** Deploy Jaeger with Production Strategy.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: jaegertracing.io/v1
kind: Jaeger
metadata:
  name: jaeger-prod
  namespace: observability
spec:
  strategy: production  # Separate collector, query, agent
  storage:
    type: elasticsearch
    options:
      es:
        server-urls: http://elasticsearch:9200
        index-prefix: jaeger
    esIndexCleaner:
      enabled: true
      numberOfDays: 7  # Retention period
      schedule: "55 23 * * *"
  collector:
    replicas: 2
    resources:
      limits:
        memory: 1Gi
      requests:
        memory: 512Mi
        cpu: 500m
  query:
    replicas: 2
    resources:
      limits:
        memory: 512Mi
      requests:
        memory: 256Mi
        cpu: 200m
  agent:
    strategy: DaemonSet  # Runs on every node
EOF

# Wait for all components
kubectl wait --for=condition=ready pod \
  -l app.kubernetes.io/instance=jaeger-prod \
  -n observability \
  --timeout=300s
```

### Step 4: Verify Jaeger Installation

> **What:** Verify Jaeger Installation.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# Check all Jaeger components
kubectl get pods -n observability

# Expected components:
# - jaeger-prod-agent-* (DaemonSet)
# - jaeger-prod-collector-* (2 replicas)
# - jaeger-prod-query-* (2 replicas)

# Check services
kubectl get svc -n observability | grep jaeger
```

### Step 5: Access Jaeger UI

> **What:** Access Jaeger UI.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# Port-forward to Jaeger Query (UI)
kubectl port-forward -n observability svc/jaeger-prod-query 16686:16686 &

echo "Jaeger UI: http://localhost:16686"
```

Open browser to http://localhost:16686

### Step 6: Deploy HotROD Demo Application

> **What:** Deploy HotROD Demo Application.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


HotROD is Jaeger's demo app showcasing distributed tracing:

```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: hotrod
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: hotrod
  namespace: hotrod
  labels:
    app: hotrod
spec:
  replicas: 1
  selector:
    matchLabels:
      app: hotrod
  template:
    metadata:
      labels:
        app: hotrod
      annotations:
        sidecar.jaegertracing.io/inject: "true"  # Auto-inject Jaeger agent
    spec:
      containers:
      - name: hotrod
        image: jaegertracing/example-hotrod:latest
        ports:
        - containerPort: 8080
        env:
        - name: JAEGER_AGENT_HOST
          value: jaeger-prod-agent.observability
        - name: JAEGER_AGENT_PORT
          value: "6831"
        command:
        - "/go/bin/hotrod-linux"
        - "all"
---
apiVersion: v1
kind: Service
metadata:
  name: hotrod
  namespace: hotrod
spec:
  selector:
    app: hotrod
  ports:
  - port: 8080
    targetPort: 8080
  type: ClusterIP
EOF

kubectl wait --for=condition=ready pod -l app=hotrod -n hotrod --timeout=120s
```

### Step 7: Generate Traces

> **What:** Generate Traces.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# Port-forward to HotROD
kubectl port-forward -n hotrod svc/hotrod 8080:8080 &

# Open HotROD in browser
echo "HotROD Demo: http://localhost:8080"

# Or generate traffic programmatically
for i in {1..100}; do
  curl -s "http://localhost:8080/dispatch?customer=$(( RANDOM % 100 ))" > /dev/null
  sleep 0.5
done
```

### Step 8: Analyze Traces in Jaeger UI

> **What:** Analyze Traces in Jaeger UI.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


Go to http://localhost:16686:

1. **Service dropdown**: Select `frontend`
2. **Operation**: Select `HTTP GET /dispatch`
3. **Click "Find Traces"**

Observe:
- **Trace timeline**: Shows all spans in the request flow
- **Service calls**: frontend → route → driver → redis/mysql
- **Latency**: Duration of each span
- **Tags and logs**: Metadata attached to spans

### Step 9: Deploy Custom Microservices Application

> **What:** Deploy Custom Microservices Application.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Namespace
metadata:
  name: microservices-demo
---
# Frontend service
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  namespace: microservices-demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
    spec:
      containers:
      - name: frontend
        image: nicolaka/netshoot
        command: ["/bin/sh"]
        args:
        - -c
        - |
          apk add --no-cache python3 py3-pip
          pip3 install opentelemetry-api opentelemetry-sdk opentelemetry-exporter-jaeger opentelemetry-instrumentation-flask flask requests
          cat > /app.py <<'PYTHON'
          from flask import Flask, request
          import requests
          from opentelemetry import trace
          from opentelemetry.sdk.trace import TracerProvider
          from opentelemetry.sdk.trace.export import BatchSpanProcessor
          from opentelemetry.exporter.jaeger.thrift import JaegerExporter
          from opentelemetry.instrumentation.flask import FlaskInstrumentor
          from opentelemetry.instrumentation.requests import RequestsInstrumentor

          trace.set_tracer_provider(TracerProvider())
          jaeger_exporter = JaegerExporter(
              agent_host_name="jaeger-prod-agent.observability",
              agent_port=6831,
          )
          trace.get_tracer_provider().add_span_processor(
              BatchSpanProcessor(jaeger_exporter)
          )

          app = Flask(__name__)
          FlaskInstrumentor().instrument_app(app)
          RequestsInstrumentor().instrument()
          tracer = trace.get_tracer(__name__)

          @app.route('/')
          def index():
              with tracer.start_as_current_span("frontend-index"):
                  # Call backend
                  resp = requests.get('http://backend.microservices-demo:5000/api/data')
                  return f"Frontend received: {resp.text}"

          if __name__ == '__main__':
              app.run(host='0.0.0.0', port=5000)
          PYTHON
          python3 /app.py
        env:
        - name: OTEL_SERVICE_NAME
          value: frontend
---
apiVersion: v1
kind: Service
metadata:
  name: frontend
  namespace: microservices-demo
spec:
  selector:
    app: frontend
  ports:
  - port: 5000
---
# Backend service
apiVersion: apps/v1
kind: Deployment
metadata:
  name: backend
  namespace: microservices-demo
spec:
  replicas: 2
  selector:
    matchLabels:
      app: backend
  template:
    metadata:
      labels:
        app: backend
    spec:
      containers:
      - name: backend
        image: nicolaka/netshoot
        command: ["/bin/sh"]
        args:
        - -c
        - |
          apk add --no-cache python3 py3-pip
          pip3 install opentelemetry-api opentelemetry-sdk opentelemetry-exporter-jaeger opentelemetry-instrumentation-flask flask requests
          cat > /app.py <<'PYTHON'
          from flask import Flask
          import requests
          import time
          import random
          from opentelemetry import trace
          from opentelemetry.sdk.trace import TracerProvider
          from opentelemetry.sdk.trace.export import BatchSpanProcessor
          from opentelemetry.exporter.jaeger.thrift import JaegerExporter
          from opentelemetry.instrumentation.flask import FlaskInstrumentor
          from opentelemetry.instrumentation.requests import RequestsInstrumentor

          trace.set_tracer_provider(TracerProvider())
          jaeger_exporter = JaegerExporter(
              agent_host_name="jaeger-prod-agent.observability",
              agent_port=6831,
          )
          trace.get_tracer_provider().add_span_processor(
              BatchSpanProcessor(jaeger_exporter)
          )

          app = Flask(__name__)
          FlaskInstrumentor().instrument_app(app)
          RequestsInstrumentor().instrument()
          tracer = trace.get_tracer(__name__)

          @app.route('/api/data')
          def get_data():
              with tracer.start_as_current_span("backend-get-data"):
                  # Simulate database call
                  time.sleep(random.uniform(0.1, 0.5))
                  
                  # Call payment service occasionally
                  if random.random() > 0.7:
                      with tracer.start_as_current_span("call-payment-service"):
                          try:
                              resp = requests.get('http://payment.microservices-demo:5000/process', timeout=2)
                          except:
                              pass
                  
                  return "Backend data response"

          if __name__ == '__main__':
              app.run(host='0.0.0.0', port=5000)
          PYTHON
          python3 /app.py
        env:
        - name: OTEL_SERVICE_NAME
          value: backend
---
apiVersion: v1
kind: Service
metadata:
  name: backend
  namespace: microservices-demo
spec:
  selector:
    app: backend
  ports:
  - port: 5000
---
# Payment service
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment
  namespace: microservices-demo
spec:
  replicas: 1
  selector:
    matchLabels:
      app: payment
  template:
    metadata:
      labels:
        app: payment
    spec:
      containers:
      - name: payment
        image: nicolaka/netshoot
        command: ["/bin/sh"]
        args:
        - -c
        - |
          apk add --no-cache python3 py3-pip
          pip3 install opentelemetry-api opentelemetry-sdk opentelemetry-exporter-jaeger opentelemetry-instrumentation-flask flask
          cat > /app.py <<'PYTHON'
          from flask import Flask
          import time
          import random
          from opentelemetry import trace
          from opentelemetry.sdk.trace import TracerProvider
          from opentelemetry.sdk.trace.export import BatchSpanProcessor
          from opentelemetry.exporter.jaeger.thrift import JaegerExporter
          from opentelemetry.instrumentation.flask import FlaskInstrumentor

          trace.set_tracer_provider(TracerProvider())
          jaeger_exporter = JaegerExporter(
              agent_host_name="jaeger-prod-agent.observability",
              agent_port=6831,
          )
          trace.get_tracer_provider().add_span_processor(
              BatchSpanProcessor(jaeger_exporter)
          )

          app = Flask(__name__)
          FlaskInstrumentor().instrument_app(app)
          tracer = trace.get_tracer(__name__)

          @app.route('/process')
          def process_payment():
              with tracer.start_as_current_span("payment-processing"):
                  # Simulate external API call
                  time.sleep(random.uniform(0.2, 1.0))
                  
                  # Occasionally simulate errors
                  if random.random() < 0.1:
                      span = trace.get_current_span()
                      span.set_attribute("error", True)
                      span.add_event("Payment gateway timeout")
                      return "Error", 500
                  
                  return "Payment processed"

          if __name__ == '__main__':
              app.run(host='0.0.0.0', port=5000)
          PYTHON
          python3 /app.py
        env:
        - name: OTEL_SERVICE_NAME
          value: payment
---
apiVersion: v1
kind: Service
metadata:
  name: payment
  namespace: microservices-demo
spec:
  selector:
    app: payment
  ports:
  - port: 5000
EOF

# Wait for deployments
kubectl wait --for=condition=ready pod -l app=frontend -n microservices-demo --timeout=300s
```

### Step 10: Generate Custom Application Traces

> **What:** Generate Custom Application Traces.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# Port-forward to frontend
kubectl port-forward -n microservices-demo svc/frontend 8081:5000 &

# Generate traffic
for i in {1..50}; do
  curl -s http://localhost:8081/
  sleep 1
done
```

View traces in Jaeger UI:
- Service: `frontend`, `backend`, `payment`
- See full request flow across all services
- Notice latency from payment service
- Observe error spans with tags

### Step 11: Configure Sampling Strategies

> **What:** Configure Sampling Strategies.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# Create sampling configuration
cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: jaeger-sampling
  namespace: observability
data:
  sampling.json: |
    {
      "default_strategy": {
        "type": "probabilistic",
        "param": 0.1
      },
      "service_strategies": [
        {
          "service": "frontend",
          "type": "probabilistic",
          "param": 1.0
        },
        {
          "service": "payment",
          "type": "ratelimiting",
          "param": 10
        }
      ]
    }
EOF

# Update Jaeger collector to use sampling config
kubectl patch jaeger jaeger-prod -n observability --type=merge -p '
{
  "spec": {
    "collector": {
      "config": {
        "sampling": {
          "strategies-file": "/etc/jaeger/sampling.json"
        }
      }
    }
  }
}'
```

Sampling strategies:
- **Probabilistic**: Sample X% of traces (e.g., 0.1 = 10%)
- **Rate limiting**: Sample up to N traces per second
- **Const**: Always sample (1) or never (0)

### Step 12: Service Dependency Graph

> **What:** Service Dependency Graph.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


In Jaeger UI:

1. Click **Dependencies** (System Architecture tab)
2. View service graph showing:
   - All services and dependencies
   - Request counts between services
   - Error rates

### Step 13: Query Traces by Tags

> **What:** Query Traces by Tags.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


In Jaeger UI **Search** page:

```
Service: backend
Tags: http.status_code=500
Min Duration: 500ms
Max Duration: 2s
```

This finds slow or failing requests.

### Step 14: Trace Comparison

> **What:** Trace Comparison.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


1. Find a slow trace
2. Click "Compare" button
3. Select a faster trace
4. View side-by-side comparison highlighting differences

### Step 15: Export Traces via API

> **What:** Export Traces via API.
> **Why:** This brings up trace storage and query paths before you analyze request flow across services.


```bash
# Get trace by ID
TRACE_ID=$(kubectl exec -n observability jaeger-prod-query-0 -- \
  curl -s 'http://localhost:16686/api/traces?service=frontend&limit=1' | \
  jq -r '.data[0].traceID')

# Fetch full trace
kubectl exec -n observability jaeger-prod-query-0 -- \
  curl -s "http://localhost:16686/api/traces/$TRACE_ID" | jq '.'

# Search traces programmatically
kubectl exec -n observability jaeger-prod-query-0 -- \
  curl -s 'http://localhost:16686/api/traces?service=backend&limit=10&lookback=1h' | \
  jq '.data[] | {traceID, spans: .spans | length, duration: .spans[0].duration}'
```

## Verification Checklist

- [ ] Jaeger Operator running
- [ ] Elasticsearch storing traces
- [ ] Jaeger collector receiving spans
- [ ] Jaeger query serving UI
- [ ] Jaeger agent on all nodes
- [ ] HotROD demo sending traces
- [ ] Custom application instrumented
- [ ] Traces visible in UI with full service graph
- [ ] Sampling strategies configured
- [ ] Service dependency graph showing all services

## Troubleshooting

**No traces appearing:**
- Check agent connectivity: `kubectl logs -n observability -l app.kubernetes.io/component=agent`
- Verify collector: `kubectl logs -n observability -l app.kubernetes.io/component=collector`
- Ensure applications sending to correct host/port
- Check sampling rate (might be too low)

**Elasticsearch errors:**
- Increase memory: `ES_JAVA_OPTS="-Xms2g -Xmx2g"`
- Check vm.max_map_count: Must be >= 262144
- View ES logs: `kubectl logs -n observability elasticsearch-0`

**Missing spans in trace:**
- Verify context propagation (trace ID not passed)
- Check for dropped spans due to buffering
- Review application instrumentation

**High storage usage:**
- Reduce retention period (esIndexCleaner.numberOfDays)
- Lower sampling rate
- Enable adaptive sampling

## Cleanup

```bash
# Stop port-forwards
pkill -f "kubectl port-forward"

# Delete demo applications
kubectl delete namespace hotrod microservices-demo

# Uninstall Jaeger (optional)
kubectl delete jaeger jaeger-prod -n observability
kubectl delete -f https://github.com/jaegertracing/jaeger-operator/releases/download/v1.51.0/jaeger-operator.yaml -n observability

# Delete Elasticsearch
kubectl delete statefulset elasticsearch -n observability
kubectl delete svc elasticsearch -n observability

# Delete namespace
kubectl delete namespace observability
```

## Key Takeaways

1. **Distributed tracing** visualizes request flow across microservices
2. **Spans** represent individual operations, **traces** are collections of spans
3. **Context propagation** critical for connecting spans
4. **Jaeger** provides production-ready tracing infrastructure
5. **OpenTelemetry** emerging standard for instrumentation
6. **Sampling** reduces overhead and storage
7. **Service graphs** reveal dependencies
8. **Tags and logs** enrich spans with metadata
9. **Latency analysis** identifies performance bottlenecks
10. **Correlation with logs/metrics** provides full observability

## Trace Concepts

- **Trace**: End-to-end journey of a request
- **Span**: Single operation (database query, HTTP call)
- **Parent/Child spans**: Nested operations
- **Tags**: Key-value metadata (http.status_code, db.statement)
- **Logs**: Timestamped events within a span
- **Baggage**: Context passed between services

## Next Steps

- **[Lab 04: AlertManager](../lab-04-alertmanager/)** - Configure alerting
- Correlate traces with logs (trace ID in logs)
- Set up trace-based SLO monitoring
- Implement exemplars (traces in metrics)
- Deploy OpenTelemetry Collector

## Additional Resources

- [Jaeger Documentation](https://www.jaegertracing.io/docs/)
- [OpenTelemetry](https://opentelemetry.io/)
- [Distributed Tracing Patterns](https://microservices.io/patterns/observability/distributed-tracing.html)
- [Jaeger on Kubernetes](https://github.com/jaegertracing/jaeger-kubernetes)
- [HotROD Demo](https://github.com/jaegertracing/jaeger/tree/main/examples/hotrod)
