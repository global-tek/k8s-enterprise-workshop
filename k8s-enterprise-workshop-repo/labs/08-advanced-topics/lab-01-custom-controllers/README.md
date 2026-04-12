# Lab 01: Building Custom Controllers and Operators

## Lab Overview

Learn to build Kubernetes controllers and operators using Kubebuilder and the Operator SDK. Create custom resources, implement reconciliation logic, and build production-grade operators with proper error handling and observability.

## Lab Objectives

- Understand the controller pattern
- Build a custom controller with Kubebuilder
- Implement reconciliation logic
- Create Custom Resource Definitions (CRDs)
- Add webhooks for validation and mutation
- Implement proper error handling and retry logic
- Add observability and metrics

## Prerequisites

- Kubernetes cluster (v1.27+)
- kubectl configured
- Go 1.21+ installed
- Docker for building images
- Basic understanding of Kubernetes API

## Duration

90-120 minutes

## Lab Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│                  Kubernetes Cluster                                   │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  API Server                                                     │  │
│  │  ┌──────────────┐     ┌──────────────┐     ┌──────────────┐   │  │
│  │  │  WebApp CRD  │     │  Database    │     │  Ingress     │   │  │
│  │  │              │     │  CRD         │     │  CRD         │   │  │
│  │  └──────────────┘     └──────────────┘     └──────────────┘   │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                             ▲                                         │
│                             │ Watch & Reconcile                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Custom Controller                                              │  │
│  │  ┌────────────────────────────────────────────────────────────┐│  │
│  │  │ Reconciler                                                   │  │
│  │  │  - Watch CRs                                                 │  │
│  │  │  - Reconciliation loop                                       │  │
│  │  │  - Create/Update/Delete resources                            │  │
│  │  │  - Status updates                                            │  │
│  │  └────────────────────────────────────────────────────────────┘│  │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────────┐│  │
│  │  │ Webhooks    │  │ Metrics     │  │ Leader Election         ││  │
│  │  │ - Validation│  │ - Prometheus│  │ - HA deployment         ││  │
│  │  │ - Mutation  │  │ - Health    │  │ - Active/Standby        ││  │
│  │  └─────────────┘  └─────────────┘  └─────────────────────────┘│  │
│  └────────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────┘

Flow:
1. User creates WebApp CR
2. Controller watches for changes
3. Reconciler creates Deployment, Service, Ingress
4. Webhooks validate configuration
5. Status updated on CR
6. Metrics exposed to Prometheus
```

## Setup

### Step 1: Install Kubebuilder

> **What:** Install Kubebuilder.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Install Kubebuilder
curl -L -o kubebuilder https://go.kubebuilder.io/dl/latest/$(go env GOOS)/$(go env GOARCH)
chmod +x kubebuilder && sudo mv kubebuilder /usr/local/bin/

# Verify installation
kubebuilder version
# Version: main.version{KubeBuilderVersion:"3.13.0", ...}
```

### Step 2: Initialize Project

> **What:** Initialize Project.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Create project directory
mkdir webapp-operator
cd webapp-operator

# Initialize operator project
kubebuilder init \
  --domain example.com \
  --repo github.com/example/webapp-operator \
  --owner "Your Name" \
  --project-version=3

# Create API
kubebuilder create api \
  --group apps \
  --version v1alpha1 \
  --kind WebApp \
  --resource \
  --controller
```

## Implementation

### Step 3: Define Custom Resource

> **What:** Define Custom Resource.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Edit api/v1alpha1/webapp_types.go
cat <<'EOF' > api/v1alpha1/webapp_types.go
package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// WebAppSpec defines the desired state of WebApp
type WebAppSpec struct {
	// Image is the container image to deploy
	// +kubebuilder:validation:Required
	// +kubebuilder:validation:Pattern=`^[a-z0-9]+([._-][a-z0-9]+)*(/[a-z0-9]+([._-][a-z0-9]+)*)*:[a-z0-9]+([._-][a-z0-9]+)*$`
	Image string `json:"image"`

	// Replicas is the number of pod replicas
	// +kubebuilder:validation:Minimum=1
	// +kubebuilder:validation:Maximum=100
	// +kubebuilder:default=1
	Replicas *int32 `json:"replicas,omitempty"`

	// Port is the application port
	// +kubebuilder:validation:Minimum=1
	// +kubebuilder:validation:Maximum=65535
	// +kubebuilder:default=8080
	Port int32 `json:"port,omitempty"`

	// Host for ingress configuration
	// +kubebuilder:validation:Pattern=`^[a-z0-9]([-a-z0-9]*[a-z0-9])?(\.[a-z0-9]([-a-z0-9]*[a-z0-9])?)*$`
	Host string `json:"host,omitempty"`

	// Environment variables for the application
	Env []EnvVar `json:"env,omitempty"`

	// Resources for the pods
	Resources ResourceRequirements `json:"resources,omitempty"`

	// Database configuration
	Database *DatabaseConfig `json:"database,omitempty"`
}

// EnvVar represents an environment variable
type EnvVar struct {
	Name  string `json:"name"`
	Value string `json:"value"`
}

// ResourceRequirements defines compute resources
type ResourceRequirements struct {
	// +kubebuilder:default="100m"
	CPU string `json:"cpu,omitempty"`
	// +kubebuilder:default="128Mi"
	Memory string `json:"memory,omitempty"`
}

// DatabaseConfig defines database settings
type DatabaseConfig struct {
	// Type of database (postgres, mysql, mongodb)
	// +kubebuilder:validation:Enum=postgres;mysql;mongodb
	Type string `json:"type"`
	
	// Storage size for database PVC
	// +kubebuilder:default="10Gi"
	Storage string `json:"storage,omitempty"`
}

// WebAppStatus defines the observed state of WebApp
type WebAppStatus struct {
	// Conditions represent the latest available observations
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// AvailableReplicas is the number of ready replicas
	AvailableReplicas int32 `json:"availableReplicas,omitempty"`

	// URL is the application URL
	URL string `json:"url,omitempty"`

	// Phase represents the current phase
	// +kubebuilder:validation:Enum=Pending;Running;Failed
	Phase string `json:"phase,omitempty"`
}

//+kubebuilder:object:root=true
//+kubebuilder:subresource:status
//+kubebuilder:printcolumn:name="Image",type=string,JSONPath=`.spec.image`
//+kubebuilder:printcolumn:name="Replicas",type=integer,JSONPath=`.spec.replicas`
//+kubebuilder:printcolumn:name="Available",type=integer,JSONPath=`.status.availableReplicas`
//+kubebuilder:printcolumn:name="Phase",type=string,JSONPath=`.status.phase`
//+kubebuilder:printcolumn:name="Age",type=date,JSONPath=`.metadata.creationTimestamp`

// WebApp is the Schema for the webapps API
type WebApp struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   WebAppSpec   `json:"spec,omitempty"`
	Status WebAppStatus `json:"status,omitempty"`
}

//+kubebuilder:object:root=true

// WebAppList contains a list of WebApp
type WebAppList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []WebApp `json:"items"`
}

func init() {
	SchemeBuilder.Register(&WebApp{}, &WebAppList{})
}
EOF

# Generate CRD manifests
make manifests
```

### Step 4: Implement Controller

> **What:** Implement Controller.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Edit internal/controller/webapp_controller.go
cat <<'EOF' > internal/controller/webapp_controller.go
package controller

import (
	"context"
	"fmt"
	"time"

	appsv1 "k8s.io/api/apps/v1"
	corev1 "k8s.io/api/core/v1"
	networkingv1 "k8s.io/api/networking/v1"
	"k8s.io/apimachinery/pkg/api/errors"
	"k8s.io/apimachinery/pkg/api/meta"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/runtime"
	"k8s.io/apimachinery/pkg/types"
	"k8s.io/apimachinery/pkg/util/intstr"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/client"
	"sigs.k8s.io/controller-runtime/pkg/controller/controllerutil"
	"sigs.k8s.io/controller-runtime/pkg/log"

	appsv1alpha1 "github.com/example/webapp-operator/api/v1alpha1"
)

const (
	ConditionTypeAvailable = "Available"
	ConditionReasonSuccess = "Success"
	ConditionReasonFailed  = "Failed"
	FinalizerName          = "apps.example.com/finalizer"
)

// WebAppReconciler reconciles a WebApp object
type WebAppReconciler struct {
	client.Client
	Scheme *runtime.Scheme
}

//+kubebuilder:rbac:groups=apps.example.com,resources=webapps,verbs=get;list;watch;create;update;patch;delete
//+kubebuilder:rbac:groups=apps.example.com,resources=webapps/status,verbs=get;update;patch
//+kubebuilder:rbac:groups=apps.example.com,resources=webapps/finalizers,verbs=update
//+kubebuilder:rbac:groups=apps,resources=deployments,verbs=get;list;watch;create;update;patch;delete
//+kubebuilder:rbac:groups=core,resources=services,verbs=get;list;watch;create;update;patch;delete
//+kubebuilder:rbac:groups=networking.k8s.io,resources=ingresses,verbs=get;list;watch;create;update;patch;delete

// Reconcile is the main reconciliation loop
func (r *WebAppReconciler) Reconcile(ctx context.Context, req ctrl.Request) (ctrl.Result, error) {
	log := log.FromContext(ctx)

	// Fetch the WebApp instance
	webapp := &appsv1alpha1.WebApp{}
	if err := r.Get(ctx, req.NamespacedName, webapp); err != nil {
	if errors.IsNotFound(err) {
			return ctrl.Result{}, nil
		}
		log.Error(err, "Failed to get WebApp")
		return ctrl.Result{}, err
	}

	// Handle deletion
	if !webapp.ObjectMeta.DeletionTimestamp.IsZero() {
		return r.handleDeletion(ctx, webapp)
	}

	// Add finalizer
	if !controllerutil.ContainsFinalizer(webapp, FinalizerName) {
		controllerutil.AddFinalizer(webapp, FinalizerName)
		if err := r.Update(ctx, webapp); err != nil {
			return ctrl.Result{}, err
		}
	}

	// Reconcile resources
	if err := r.reconcileDeployment(ctx, webapp); err != nil {
		r.updateStatus(ctx, webapp, "Failed", err.Error())
		return ctrl.Result{RequeueAfter: 30 * time.Second}, err
	}

	if err := r.reconcileService(ctx, webapp); err != nil {
		r.updateStatus(ctx, webapp, "Failed", err.Error())
		return ctrl.Result{RequeueAfter: 30 * time.Second}, err
	}

	if webapp.Spec.Host != "" {
		if err := r.reconcileIngress(ctx, webapp); err != nil {
			r.updateStatus(ctx, webapp, "Failed", err.Error())
			return ctrl.Result{RequeueAfter: 30 * time.Second}, err
		}
	}

	if webapp.Spec.Database != nil {
		if err := r.reconcileDatabase(ctx, webapp); err != nil {
			r.updateStatus(ctx, webapp, "Failed", err.Error())
			return ctrl.Result{RequeueAfter: 30 * time.Second}, err
		}
	}

	// Update status
	r.updateStatus(ctx, webapp, "Running", "All resources reconciled")
	
	return ctrl.Result{RequeueAfter: 5 * time.Minute}, nil
}

func (r *WebAppReconciler) reconcileDeployment(ctx context.Context, webapp *appsv1alpha1.WebApp) error {
	log := log.FromContext(ctx)

	deployment := &appsv1.Deployment{
		ObjectMeta: metav1.ObjectMeta{
			Name:      webapp.Name,
			Namespace: webapp.Namespace,
		},
	}

	op, err := controllerutil.CreateOrUpdate(ctx, r.Client, deployment, func() error {
		// Set replicas
		replicas := int32(1)
		if webapp.Spec.Replicas != nil {
			replicas = *webapp.Spec.Replicas
		}
		deployment.Spec.Replicas = &replicas

		// Set selector
		labels := map[string]string{
			"app":        webapp.Name,
			"managed-by": "webapp-operator",
		}
		deployment.Spec.Selector = &metav1.LabelSelector{
			MatchLabels: labels,
		}

		// Set template
		deployment.Spec.Template = corev1.PodTemplateSpec{
			ObjectMeta: metav1.ObjectMeta{
				Labels: labels,
			},
			Spec: corev1.PodSpec{
				Containers: []corev1.Container{
					{
						Name:  "app",
						Image: webapp.Spec.Image,
						Ports: []corev1.ContainerPort{
							{
								ContainerPort: webapp.Spec.Port,
								Name:          "http",
							},
						},
						Env: r.buildEnvVars(webapp),
						Resources: corev1.ResourceRequirements{
							Requests: corev1.ResourceList{
								corev1.ResourceCPU:    parseQuantity(webapp.Spec.Resources.CPU, "100m"),
								corev1.ResourceMemory: parseQuantity(webapp.Spec.Resources.Memory, "128Mi"),
							},
						},
					},
				},
			},
		}

		// Set owner reference
		return controllerutil.SetControllerReference(webapp, deployment, r.Scheme)
	})

	if err != nil {
		return err
	}

	log.Info("Deployment reconciled", "operation", op)
	return nil
}

func (r *WebAppReconciler) reconcileService(ctx context.Context, webapp *appsv1alpha1.WebApp) error {
	service := &corev1.Service{
		ObjectMeta: metav1.ObjectMeta{
			Name:      webapp.Name,
			Namespace: webapp.Namespace,
		},
	}

	_, err := controllerutil.CreateOrUpdate(ctx, r.Client, service, func() error {
		service.Spec = corev1.ServiceSpec{
			Selector: map[string]string{
				"app": webapp.Name,
			},
			Ports: []corev1.ServicePort{
				{
					Port:       80,
					TargetPort: intstr.FromInt(int(webapp.Spec.Port)),
					Protocol:   corev1.ProtocolTCP,
				},
			},
			Type: corev1.ServiceTypeClusterIP,
		}
		return controllerutil.SetControllerReference(webapp, service, r.Scheme)
	})

	return err
}

func (r *WebAppReconciler) reconcileIngress(ctx context.Context, webapp *appsv1alpha1.WebApp) error {
	ingress := &networkingv1.Ingress{
		ObjectMeta: metav1.ObjectMeta{
			Name:      webapp.Name,
			Namespace: webapp.Namespace,
		},
	}

	pathType := networkingv1.PathTypePrefix
	_, err := controllerutil.CreateOrUpdate(ctx, r.Client, ingress, func() error {
		ingress.Spec = networkingv1.IngressSpec{
			Rules: []networkingv1.IngressRule{
				{
					Host: webapp.Spec.Host,
					IngressRuleValue: networkingv1.IngressRuleValue{
						HTTP: &networkingv1.HTTPIngressRuleValue{
							Paths: []networkingv1.HTTPIngressPath{
								{
									Path:     "/",
									PathType: &pathType,
									Backend: networkingv1.IngressBackend{
										Service: &networkingv1.IngressServiceBackend{
											Name: webapp.Name,
											Port: networkingv1.ServiceBackendPort{
												Number: 80,
											},
										},
									},
								},
							},
						},
					},
				},
			},
		}
		return controllerutil.SetControllerReference(webapp, ingress, r.Scheme)
	})

	return err
}

func (r *WebAppReconciler) reconcileDatabase(ctx context.Context, webapp *appsv1alpha1.WebApp) error {
	// Create StatefulSet for database
	// Implementation depends on database type
	// This is a simplified example
	return nil
}

func (r *WebAppReconciler) updateStatus(ctx context.Context, webapp *appsv1alpha1.WebApp, phase, message string) {
	webapp.Status.Phase = phase

	condition := metav1.Condition{
		Type:               ConditionTypeAvailable,
		Status:             metav1.ConditionTrue,
		Reason:             ConditionReasonSuccess,
		Message:            message,
		LastTransitionTime: metav1.Now(),
	}

	if phase == "Failed" {
		condition.Status = metav1.ConditionFalse
		condition.Reason = ConditionReasonFailed
	}

	meta.SetStatusCondition(&webapp.Status.Conditions, condition)

	// Get deployment to update available replicas
	deployment := &appsv1.Deployment{}
	if err := r.Get(ctx, types.NamespacedName{
		Name:      webapp.Name,
		Namespace: webapp.Namespace,
	}, deployment); err == nil {
		webapp.Status.AvailableReplicas = deployment.Status.AvailableReplicas
	}

	// Set URL if host is configured
	if webapp.Spec.Host != "" {
		webapp.Status.URL = fmt.Sprintf("http://%s", webapp.Spec.Host)
	}

	r.Status().Update(ctx, webapp)
}

func (r *WebAppReconciler) handleDeletion(ctx context.Context, webapp *appsv1alpha1.WebApp) (ctrl.Result, error) {
	if controllerutil.ContainsFinalizer(webapp, FinalizerName) {
		// Perform cleanup
		// e.g., delete external resources

		controllerutil.RemoveFinalizer(webapp, FinalizerName)
		if err := r.Update(ctx, webapp); err != nil {
			return ctrl.Result{}, err
		}
	}
	return ctrl.Result{}, nil
}

func (r *WebAppReconciler) buildEnvVars(webapp *appsv1alpha1.WebApp) []corev1.EnvVar {
	envVars := []corev1.EnvVar{}
	for _, env := range webapp.Spec.Env {
		envVars = append(envVars, corev1.EnvVar{
			Name:  env.Name,
			Value: env.Value,
		})
	}
	return envVars
}

func parseQuantity(value, defaultValue string) resource.Quantity {
	if value == "" {
		value = defaultValue
	}
	q, _ := resource.ParseQuantity(value)
	return q
}

// SetupWithManager sets up the controller with the Manager.
func (r *WebAppReconciler) SetupWithManager(mgr ctrl.Manager) error {
	return ctrl.NewControllerManagedBy(mgr).
		For(&appsv1alpha1.WebApp{}).
		Owns(&appsv1.Deployment{}).
		Owns(&corev1.Service{}).
		Owns(&networkingv1.Ingress{}).
		Complete(r)
}
EOF
```

### Step 5: Add Validation Webhook

> **What:** Add Validation Webhook.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Create webhook
kubebuilder create webhook \
  --group apps \
  --version v1alpha1 \
  --kind WebApp \
  --defaulting \
  --programmatic-validation

# Edit api/v1alpha1/webapp_webhook.go
cat <<'EOF' >> api/v1alpha1/webapp_webhook.go
package v1alpha1

import (
	"fmt"
	"k8s.io/apimachinery/pkg/runtime"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/webhook"
	"sigs.k8s.io/controller-runtime/pkg/webhook/admission"
)

func (r *WebApp) SetupWebhookWithManager(mgr ctrl.Manager) error {
	return ctrl.NewWebhookManagedBy(mgr).
		For(r).
		Complete()
}

//+kubebuilder:webhook:path=/mutate-apps-example-com-v1alpha1-webapp,mutating=true,failurePolicy=fail,sideEffects=None,groups=apps.example.com,resources=webapps,verbs=create;update,versions=v1alpha1,name=mwebapp.kb.io,admissionReviewVersions=v1

var _ webhook.Defaulter = &WebApp{}

// Default implements webhook.Defaulter
func (r *WebApp) Default() {
	if r.Spec.Replicas == nil {
		replicas := int32(1)
		r.Spec.Replicas = &replicas
	}
	
	if r.Spec.Port == 0 {
		r.Spec.Port = 8080
	}
}

//+kubebuilder:webhook:path=/validate-apps-example-com-v1alpha1-webapp,mutating=false,failurePolicy=fail,sideEffects=None,groups=apps.example.com,resources=webapps,verbs=create;update,versions=v1alpha1,name=vwebapp.kb.io,admissionReviewVersions=v1

var _ webhook.Validator = &WebApp{}

// ValidateCreate implements webhook.Validator
func (r *WebApp) ValidateCreate() (admission.Warnings, error) {
	if r.Spec.Image == "" {
		return nil, fmt.Errorf("image is required")
	}
	
	if r.Spec.Replicas != nil && *r.Spec.Replicas < 1 {
		return nil, fmt.Errorf("replicas must be at least 1")
	}
	
	return nil, nil
}

// ValidateUpdate implements webhook.Validator
func (r *WebApp) ValidateUpdate(old runtime.Object) (admission.Warnings, error) {
	oldWebApp := old.(*WebApp)
	
	// Prevent changing database type
	if r.Spec.Database != nil && oldWebApp.Spec.Database != nil {
		if r.Spec.Database.Type != oldWebApp.Spec.Database.Type {
			return []string{"Changing database type requires manual migration"}, 
				fmt.Errorf("database type cannot be changed")
		}
	}
	
	return r.ValidateCreate()
}

// ValidateDelete implements webhook.Validator
func (r *WebApp) ValidateDelete() (admission.Warnings, error) {
	return nil, nil
}
EOF
```

## Testing

### Step 6: Build and Deploy

> **What:** Build and Deploy.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Generate manifests
make manifests generate

# Install CRDs
make install

# Build and load image (for local testing)
make docker-build docker-push IMG=webapp-operator:latest

# Deploy controller
make deploy IMG=webapp-operator:latest

# Verify deployment
kubectl get pods -n webapp-operator-system
```

### Step 7: Test Custom Resource

> **What:** Test Custom Resource.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Create a WebApp instance
cat <<EOF | kubectl apply -f -
apiVersion: apps.example.com/v1alpha1
kind: WebApp
metadata:
  name: my-app
  namespace: default
spec:
  image: nginx:latest
  replicas: 3
  port: 80
  host: my-app.example.com
  env:
  - name: ENVIRONMENT
    value: production
  resources:
    cpu: "200m"
    memory: "256Mi"
EOF

# Check status
kubectl get webapp my-app

# Describe webapp
kubectl describe webapp my-app

# Check created resources
kubectl get deployment my-app
kubectl get service my-app
kubectl get ingress my-app

# Check logs
kubectl logs -n webapp-operator-system deployment/webapp-operator-controller-manager
```

### Step 8: Test Webhooks

> **What:** Test Webhooks.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Test validation (should fail)
cat <<EOF | kubectl apply -f -
apiVersion: apps.example.com/v1alpha1
kind: WebApp
metadata:
  name: invalid-app
spec:
  image: ""  # Invalid: empty image
  replicas: 3
EOF

# Expected error: "image is required"

# Test mutation (defaults should be applied)
cat <<EOF | kubectl apply -f -
apiVersion: apps.example.com/v1alpha1
kind: WebApp
metadata:
  name: default-app
spec:
  image: nginx:latest
  # replicas and port will be defaulted
EOF

kubectl get webapp default-app -o yaml
# Should show replicas: 1 and port: 8080
```

## Observability

### Step 9: Add Custom Metrics

> **What:** Add Custom Metrics.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# The controller-runtime already exposes metrics
# Access metrics endpoint
kubectl port-forward -n webapp-operator-system \
  deployment/webapp-operator-controller-manager 8080:8080

curl http://localhost:8080/metrics | grep webapp

# Add custom metrics in controller
cat <<'EOF' >> internal/controller/metrics.go
package controller

import (
	"github.com/prometheus/client_golang/prometheus"
	"sigs.k8s.io/controller-runtime/pkg/metrics"
)

var (
	webappTotal = prometheus.NewGaugeVec(
		prometheus.GaugeOpts{
			Name: "webapp_operator_webapps_total",
			Help: "Total number of WebApp resources",
		},
		[]string{"namespace", "phase"},
	)
	
	reconcileErrors = prometheus.NewCounterVec(
		prometheus.CounterOpts{
			Name: "webapp_operator_reconcile_errors_total",
			Help: "Total number of reconciliation errors",
		},
		[]string{"namespace", "webapp"},
	)
)

func init() {
	metrics.Registry.MustRegister(webappTotal, reconcileErrors)
}
EOF
```

## Advanced Features

### Step 10: Add Leader Election

> **What:** Add Leader Election.
> **Why:** This creates the operator scaffold before you implement reconciliation loops and webhooks.


```bash
# Leader election is enabled by default in main.go
# Verify by scaling controller
kubectl scale deployment webapp-operator-controller-manager \
  --replicas=3 \
  -n webapp-operator-system

# Check leader
kubectl get lease -n webapp-operator-system
kubectl logs -n webapp-operator-system \
  deployment/webapp-operator-controller-manager | grep "leader"
```

## Cleanup

```bash
# Delete WebApp instances
kubectl delete webapp --all

# Uninstall controller
make undeploy

# Uninstall CRDs
make uninstall
```

## Key Learnings

1. **Controller pattern** - Watch, reconcile, update status
2. **Kubebuilder** - Scaffolding and code generation
3. **CRD design** - Proper validation and defaults
4. **Webhooks** - Validation and mutation
5. **Error handling** - Retries and backoff
6. **Status subresource** - Proper status updates
7. **Owner references** - Cascading deletion
8. **Leader election** - HA controller deployment
9. **Metrics** - Observability and monitoring

## References

- [Kubebuilder Book](https://book.kubebuilder.io)
- [Operator SDK](https://sdk.operatorframework.io)
- [Controller Runtime](https://github.com/kubernetes-sigs/controller-runtime)
- [API Conventions](https://github.com/kubernetes/community/blob/master/contributors/devel/sig-architecture/api-conventions.md)
