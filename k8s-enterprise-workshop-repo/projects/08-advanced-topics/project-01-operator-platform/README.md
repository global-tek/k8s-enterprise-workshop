# Project 01: Enterprise Operator Platform

## Project Overview

Build a comprehensive operator platform with multiple custom controllers, advanced webhook infrastructure, operator lifecycle management, and automated CRD governance. This project demonstrates production-grade operator patterns for managing complex distributed systems.

## Project Objectives

- Create an operator framework with shared libraries
- Build multiple domain-specific operators
- Implement advanced webhook patterns
- Create operator observability and testing frameworks
- Build CRD governance and migration tools
- Implement multi-tenancy for operators
- Create operator marketplace and catalog

## Technologies Used

- **Kubebuilder**: Operator scaffolding
- **Operator SDK**: Advanced operator patterns
- **controller-runtime**: Reconciliation framework
- **Kustomize**: Configuration management
- **OLM (Operator Lifecycle Manager)**: Operator packaging
- **cert-manager**: Webhook certificates
- **Prometheus**: Operator metrics

## Architecture

```
┌──────────────────────────────────────────────────────────────────────┐
│              Enterprise Operator Platform                             │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Operator Lifecycle Management Layer                            │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ OLM (Operator Lifecycle Manager)                          │  │  │
│  │  │  - Operator catalog                                       │  │  │
│  │  │  - Dependency resolution                                  │  │  │
│  │  │  - Upgrade management                                     │  │  │
│  │  │  - Multi-version support                                  │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────┘  │
│                             ▲                                         │
│                             │                                         │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Operator Framework      │                                       │ │
│  │  ┌───────────────────────┴──────────────────────────────────┐  │ │
│  │  │ Shared Libraries & Components                             │  │ │
│  │  │  - Common reconciler                                      │  │ │
│  │  │  - Status management                                      │  │ │
│  │  │  - Event handling                                         │  │ │
│  │  │  - Metrics instrumentation                                │  │ │
│  │  │  - Testing utilities                                      │  │ │
│  │  └───────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                             ▲                                         │
│                             │                                         │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Domain Operators        │                                       │ │
│  │  ┌───────────┬───────────┴───────┬───────────┬─────────────────┐│ │
│  │  │ Database  │ Application       │ Network   │ Security        ││ │
│  │  │ Operator  │ Operator          │ Operator  │ Operator        ││ │
│  │  │           │                   │           │                 ││ │
│  │  │ - PostgreSQL│ - WebApp        │ - LoadBalancer│ - TLS       ││ │
│  │  │ - MySQL   │ - Microservice    │ - Ingress │ - Secret Rotation││ │
│  │  │ - MongoDB │ - CronJob         │ - Gateway │ - Policy        ││ │
│  │  │ - Redis   │ - Worker          │           │                 ││ │
│  │  └───────────┴───────────────────┴───────────┴─────────────────┘│ │
│  └────────────────────────────────────────────────────────────────┘ │
│                             ▲                                         │
│                             │ Watch & Reconcile                       │
│  ┌──────────────────────────┼──────────────────────────────────────┐ │
│  │  Webhook Infrastructure  │                                       │ │
│  │  ┌───────────────────────┴──────────────────────────────────┐  │ │
│  │  │ Admission Webhooks (cert-manager managed)                 │  │ │
│  │  │  - Validation webhooks                                    │  │ │
│  │  │  - Mutation webhooks                                      │  │ │
│  │  │  - Conversion webhooks (CRD versioning)                   │  │ │
│  │  │  - Defaulting logic                                       │  │ │
│  │  └───────────────────────────────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────┘ │
│                                                                       │
│  ┌────────────────────────────────────────────────────────────────┐  │
│  │  Observability & Governance                                     │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ Metrics (Prometheus)                                      │  │  │
│  │  │  - Reconciliation duration                                │  │  │
│  │  │  - Error rates                                            │  │  │
│  │  │  - Resource counts                                        │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  │  ┌──────────────────────────────────────────────────────────┐  │  │
│  │  │ CRD Governance                                            │  │  │
│  │  │  - Schema validation                                      │  │  │
│  │  │  - Version compatibility                                  │  │  │
│  │  │  - Migration tools                                        │  │  │
│  │  └──────────────────────────────────────────────────────────┘  │  │
│  └────────────────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────────────────┘

Operator Pattern:
1. User creates Custom Resource (CR)
2. Webhook validates/mutates CR
3. Controller watches for changes
4. Reconciler ensures desired state
5. Status updated on CR
6. Metrics exported
```

## Duration

20-24 hours

## Project Structure

```
projects/08-advanced-topics/project-01-operator-platform/
├── README.md
├── framework/
│   ├── pkg/
│   │   ├── reconciler/
│   │   │   ├── base.go
│   │   │   └── common.go
│   │   ├── status/
│   │   │   └── conditions.go
│   │   ├── metrics/
│   │   │   └── instrumentation.go
│   │   └── testing/
│   │       └── envtest.go
│   └── go.mod
├── operators/
│   ├── database-operator/
│   │   ├── api/v1alpha1/
│   │   │   ├── database_types.go
│   │   │   └── postgresql_types.go
│   │   ├── controllers/
│   │   │   ├── database_controller.go
│   │   │   └── postgresql_controller.go
│   │   ├── webhooks/
│   │   │   └── database_webhook.go
│   │   └── config/
│   │       ├── crd/
│   │       ├── rbac/
│   │       └── manager/
│   ├── application-operator/
│   │   ├── api/v1alpha1/
│   │   ├── controllers/
│   │   └── webhooks/
│   └── network-operator/
│       ├── api/v1alpha1/
│       ├── controllers/
│       └── webhooks/
├── olm/
│   ├── catalog/
│   │   └── operators.yaml
│   ├── bundles/
│   │   ├── database-operator/
│   │   ├── application-operator/
│   │   └── network-operator/
│   └── subscriptions/
├── webhooks/
│   ├── cert-manager-issuer.yaml
│   └── webhook-config.yaml
├── governance/
│   ├── crd-validator/
│   └── migration-tools/
└── monitoring/
    ├── servicemonitors.yaml
    ├── dashboards/
    └── alerts/
```

## Implementation Steps

### Phase 1: Framework Foundation (6 hours)

#### Step 1: Create Shared Framework Library

```bash
# Initialize framework module
mkdir -p framework/pkg/{reconciler,status,metrics,testing}
cd framework

cat <<'EOF' > go.mod
module github.com/example/operator-framework

go 1.21

require (
	k8s.io/apimachinery v0.28.0
	k8s.io/client-go v0.28.0
	sigs.k8s.io/controller-runtime v0.16.0
	github.com/prometheus/client_golang v1.17.0
)
EOF

# Base reconciler
cat <<'EOF' > pkg/reconciler/base.go
package reconciler

import (
	"context"
	"time"

	"k8s.io/apimachinery/pkg/api/meta"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/runtime"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/client"
	"sigs.k8s.io/controller-runtime/pkg/log"
)

// BaseReconciler provides common reconciliation patterns
type BaseReconciler struct {
	client.Client
	Scheme *runtime.Scheme
}

// Result constants
var (
	ResultSuccess      = ctrl.Result{}
	ResultRequeue      = ctrl.Result{Requeue: true}
	ResultRequeueAfter = func(d time.Duration) ctrl.Result {
		return ctrl.Result{RequeueAfter: d}
	}
)

// ReconcileFunc is a function that performs reconciliation
type ReconcileFunc func(ctx context.Context, obj client.Object) error

// ReconcileWithStatus orchestrates reconciliation with status updates
func (r *BaseReconciler) ReconcileWithStatus(
	ctx context.Context,
	obj client.Object,
	reconcileFn ReconcileFunc,
) (ctrl.Result, error) {
	log := log.FromContext(ctx)

	// Store original object for comparison
	original := obj.DeepCopyObject()

	// Run reconciliation
	if err := reconcileFn(ctx, obj); err != nil {
		r.setCondition(obj, metav1.Condition{
			Type:               "Ready",
			Status:             metav1.ConditionFalse,
			Reason:             "ReconciliationFailed",
			Message:            err.Error(),
			LastTransitionTime: metav1.Now(),
		})
		
		// Update status
		if statusErr := r.Status().Update(ctx, obj); statusErr != nil {
			log.Error(statusErr, "Failed to update status")
		}
		
		return ResultRequeueAfter(30 * time.Second), err
	}

	// Set success condition
	r.setCondition(obj, metav1.Condition{
		Type:               "Ready",
		Status:             metav1.ConditionTrue,
		Reason:             "ReconciliationSucceeded",
		Message:            "All resources reconciled successfully",
		LastTransitionTime: metav1.Now(),
	})

	// Update status if changed
	if !equality.Semantic.DeepEqual(original, obj) {
		if err := r.Status().Update(ctx, obj); err != nil {
			return ResultRequeue, err
		}
	}

	return ResultSuccess, nil
}

// setCondition sets a condition on an object with status
func (r *BaseReconciler) setCondition(obj client.Object, condition metav1.Condition) {
	// Use reflection to find and update conditions
	type statusWithConditions interface {
		GetConditions() []metav1.Condition
		SetConditions([]metav1.Condition)
	}

	if statusObj, ok := obj.(statusWithConditions); ok {
		meta.SetStatusCondition(&statusObj.GetConditions(), condition)
	}
}

// HandleDeletion manages finalizer-based cleanup
func (r *BaseReconciler) HandleDeletion(
	ctx context.Context,
	obj client.Object,
	finalizerName string,
	cleanupFn func(ctx context.Context) error,
) (bool, error) {
	if obj.GetDeletionTimestamp().IsZero() {
		return false, nil
	}

	if !controllerutil.ContainsFinalizer(obj, finalizerName) {
		return true, nil
	}

	// Run cleanup
	if err := cleanupFn(ctx); err != nil {
		return true, err
	}

	// Remove finalizer
	controllerutil.RemoveFinalizer(obj, finalizerName)
	if err := r.Update(ctx, obj); err != nil {
		return true, err
	}

	return true, nil
}

// AddFinalizerIfNeeded adds a finalizer if not present
func (r *BaseReconciler) AddFinalizerIfNeeded(
	ctx context.Context,
	obj client.Object,
	finalizerName string,
) error {
	if !controllerutil.ContainsFinalizer(obj, finalizerName) {
		controllerutil.AddFinalizer(obj, finalizerName)
		return r.Update(ctx, obj)
	}
	return nil
}
EOF

# Status management
cat <<'EOF' > pkg/status/conditions.go
package status

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// Standard condition types
const (
	ConditionTypeReady      = "Ready"
	ConditionTypeProgressing = "Progressing"
	ConditionTypeDegraded   = "Degraded"
)

// Standard condition reasons
const (
	ReasonReconciling        = "Reconciling"
	ReasonReconciled         = "Reconciled"
	ReasonFailed             = "Failed"
	ReasonDependencyNotReady = "DependencyNotReady"
)

// NewCondition creates a new condition
func NewCondition(condType string, status metav1.ConditionStatus, reason, message string) metav1.Condition {
	return metav1.Condition{
		Type:               condType,
		Status:             status,
		LastTransitionTime: metav1.Now(),
		Reason:             reason,
		Message:            message,
	}
}

// ReadyCondition creates a Ready condition
func ReadyCondition(ready bool, reason, message string) metav1.Condition {
	status := metav1.ConditionTrue
	if !ready {
		status = metav1.ConditionFalse
	}
	return NewCondition(ConditionTypeReady, status, reason, message)
}

// ProgressingCondition creates a Progressing condition
func ProgressingCondition(reason, message string) metav1.Condition {
	return NewCondition(ConditionTypeProgressing, metav1.ConditionTrue, reason, message)
}

// DegradedCondition creates a Degraded condition
func DegradedCondition(degraded bool, reason, message string) metav1.Condition {
	status := metav1.ConditionFalse
	if degraded {
		status = metav1.ConditionTrue
	}
	return NewCondition(ConditionTypeDegraded, status, reason, message)
}
EOF

# Metrics instrumentation
cat <<'EOF' > pkg/metrics/instrumentation.go
package metrics

import (
	"github.com/prometheus/client_golang/prometheus"
	"sigs.k8s.io/controller-runtime/pkg/metrics"
)

var (
	// ReconciliationDuration tracks reconciliation duration
	ReconciliationDuration = prometheus.NewHistogramVec(
		prometheus.HistogramOpts{
			Name:    "operator_reconciliation_duration_seconds",
			Help:    "Duration of reconciliation in seconds",
			Buckets: prometheus.DefBuckets,
		},
		[]string{"controller", "result"},
	)

	// ReconciliationErrors tracks reconciliation errors
	ReconciliationErrors = prometheus.NewCounterVec(
		prometheus.CounterOpts{
			Name: "operator_reconciliation_errors_total",
			Help: "Total number of reconciliation errors",
		},
		[]string{"controller", "error_type"},
	)

	// ManagedResources tracks number of managed resources
	ManagedResources = prometheus.NewGaugeVec(
		prometheus.GaugeOpts{
			Name: "operator_managed_resources",
			Help: "Number of resources managed by operator",
		},
		[]string{"controller", "namespace"},
	)

	// WebhookDuration tracks webhook processing duration
	WebhookDuration = prometheus.NewHistogramVec(
		prometheus.HistogramOpts{
			Name:    "operator_webhook_duration_seconds",
			Help:    "Duration of webhook processing in seconds",
			Buckets: prometheus.DefBuckets,
		},
		[]string{"webhook", "operation"},
	)
)

func init() {
	metrics.Registry.MustRegister(
		ReconciliationDuration,
		ReconciliationErrors,
		ManagedResources,
		WebhookDuration,
	)
}
EOF
```

### Phase 2: Database Operator (5 hours)

#### Step 2: Build Database Operator with PostgreSQL Support

```bash
# Initialize database operator
mkdir -p operators/database-operator
cd operators/database-operator

kubebuilder init \
  --domain example.com \
  --repo github.com/example/database-operator

# Create PostgreSQL API
kubebuilder create api \
  --group database \
  --version v1alpha1 \
  --kind PostgreSQL \
  --resource \
  --controller

# Define PostgreSQL CRD
cat <<'EOF' > api/v1alpha1/postgresql_types.go
package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// PostgreSQLSpec defines the desired state of PostgreSQL
type PostgreSQLSpec struct {
	// Version of PostgreSQL
	// +kubebuilder:validation:Enum=12;13;14;15;16
	// +kubebuilder:default=15
	Version string `json:"version,omitempty"`

	// Replicas for high availability
	// +kubebuilder:validation:Minimum=1
	// +kubebuilder:validation:Maximum=5
	// +kubebuilder:default=1
	Replicas int32 `json:"replicas,omitempty"`

	// Storage size
	// +kubebuilder:validation:Pattern=`^[0-9]+Gi$`
	// +kubebuilder:default="10Gi"
	Storage string `json:"storage,omitempty"`

	// Databases to create
	Databases []DatabaseConfig `json:"databases,omitempty"`

	// Users to create
	Users []UserConfig `json:"users,omitempty"`

	// Backup configuration
	Backup *BackupConfig `json:"backup,omitempty"`

	// Monitoring configuration
	Monitoring *MonitoringConfig `json:"monitoring,omitempty"`
}

type DatabaseConfig struct {
	Name  string `json:"name"`
	Owner string `json:"owner,omitempty"`
}

type UserConfig struct {
	Name     string   `json:"name"`
	Password string   `json:"password,omitempty"`
	Grants   []string `json:"grants,omitempty"`
}

type BackupConfig struct {
	Enabled  bool   `json:"enabled"`
	Schedule string `json:"schedule,omitempty"`
	Retention int   `json:"retention,omitempty"`
}

type MonitoringConfig struct {
	Enabled bool `json:"enabled"`
}

// PostgreSQLStatus defines the observed state
type PostgreSQLStatus struct {
	// Conditions represent the latest observations
	Conditions []metav1.Condition `json:"conditions,omitempty"`

	// Phase represents current phase
	// +kubebuilder:validation:Enum=Pending;Creating;Running;Failed
	Phase string `json:"phase,omitempty"`

	// ReadyReplicas is the number of ready replicas
	ReadyReplicas int32 `json:"readyReplicas,omitempty"`

	// Connection information
	ConnectionSecret string `json:"connectionSecret,omitempty"`

	// Primary pod name
	Primary string `json:"primary,omitempty"`
}

//+kubebuilder:object:root=true
//+kubebuilder:subresource:status
//+kubebuilder:printcolumn:name="Version",type=string,JSONPath=`.spec.version`
//+kubebuilder:printcolumn:name="Replicas",type=integer,JSONPath=`.spec.replicas`
//+kubebuilder:printcolumn:name="Ready",type=integer,JSONPath=`.status.readyReplicas`
//+kubebuilder:printcolumn:name="Phase",type=string,JSONPath=`.status.phase`
//+kubebuilder:printcolumn:name="Age",type=date,JSONPath=`.metadata.creationTimestamp`

type PostgreSQL struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   PostgreSQLSpec   `json:"spec,omitempty"`
	Status PostgreSQLStatus `json:"status,omitempty"`
}

//+kubebuilder:object:root=true

type PostgreSQLList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []PostgreSQL `json:"items"`
}

func init() {
	SchemeBuilder.Register(&PostgreSQL{}, &PostgreSQLList{})
}
EOF

# Implement controller
cat <<'EOF' > controllers/postgresql_controller.go
package controllers

import (
	"context"
	"fmt"

	appsv1 "k8s.io/api/apps/v1"
	corev1 "k8s.io/api/core/v1"
	"k8s.io/apimachinery/pkg/api/errors"
	"k8s.io/apimachinery/pkg/api/resource"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/client"
	"sigs.k8s.io/controller-runtime/pkg/controller/controllerutil"

	databasev1alpha1 "github.com/example/database-operator/api/v1alpha1"
	"github.com/example/operator-framework/pkg/reconciler"
	"github.com/example/operator-framework/pkg/status"
)

type PostgreSQLReconciler struct {
	reconciler.BaseReconciler
}

const postgresqlFinalizerName = "database.example.com/finalizer"

func (r *PostgreSQLReconciler) Reconcile(ctx context.Context, req ctrl.Request) (ctrl.Result, error) {
	log := ctrl.LoggerFrom(ctx)

	// Fetch PostgreSQL instance
	pg := &databasev1alpha1.PostgreSQL{}
	if err := r.Get(ctx, req.NamespacedName, pg); err != nil {
		if errors.IsNotFound(err) {
			return ctrl.Result{}, nil
		}
		return ctrl.Result{}, err
	}

	// Handle deletion
	if deleted, err := r.HandleDeletion(ctx, pg, postgresqlFinalizerName, func(ctx context.Context) error {
		return r.cleanup(ctx, pg)
	}); deleted {
		return ctrl.Result{}, err
	}

	// Add finalizer
	if err := r.AddFinalizerIfNeeded(ctx, pg, postgresqlFinalizerName); err != nil {
		return ctrl.Result{}, err
	}

	// Reconcile with status updates
	return r.ReconcileWithStatus(ctx, pg, func(ctx context.Context, obj client.Object) error {
		pg := obj.(*databasev1alpha1.PostgreSQL)
		
		// Update phase
		pg.Status.Phase = "Creating"
		
		// Reconcile StatefulSet
		if err := r.reconcileStatefulSet(ctx, pg); err != nil {
			return err
		}

		// Reconcile Service
		if err := r.reconcileService(ctx, pg); err != nil {
			return err
		}

		// Reconcile connection secret
		if err := r.reconcileSecret(ctx, pg); err != nil {
			return err
		}

		// Update status
		pg.Status.Phase = "Running"
		
		return nil
	})
}

func (r *PostgreSQLReconciler) reconcileStatefulSet(ctx context.Context, pg *databasev1alpha1.PostgreSQL) error {
	sts := &appsv1.StatefulSet{
		ObjectMeta: metav1.ObjectMeta{
			Name:      pg.Name,
			Namespace: pg.Namespace,
		},
	}

	_, err := controllerutil.CreateOrUpdate(ctx, r.Client, sts, func() error {
		// Set labels
		labels := map[string]string{
			"app":        "postgresql",
			"instance":   pg.Name,
			"managed-by": "database-operator",
		}

		sts.Spec.Replicas = &pg.Spec.Replicas
		sts.Spec.ServiceName = pg.Name
		sts.Spec.Selector = &metav1.LabelSelector{
			MatchLabels: labels,
		}

		sts.Spec.Template = corev1.PodTemplateSpec{
			ObjectMeta: metav1.ObjectMeta{
				Labels: labels,
			},
			Spec: corev1.PodSpec{
				Containers: []corev1.Container{
					{
						Name:  "postgresql",
						Image: fmt.Sprintf("postgres:%s", pg.Spec.Version),
						Ports: []corev1.ContainerPort{
							{
								ContainerPort: 5432,
								Name:          "postgresql",
							},
						},
						Env: []corev1.EnvVar{
							{
								Name: "POSTGRES_PASSWORD",
								ValueFrom: &corev1.EnvVarSource{
									SecretKeyRef: &corev1.SecretKeySelector{
										LocalObjectReference: corev1.LocalObjectReference{
											Name: pg.Name + "-secret",
										},
										Key: "password",
									},
								},
							},
						},
						VolumeMounts: []corev1.VolumeMount{
							{
								Name:      "data",
								MountPath: "/var/lib/postgresql/data",
							},
						},
						Resources: corev1.ResourceRequirements{
							Requests: corev1.ResourceList{
								corev1.ResourceCPU:    resource.MustParse("500m"),
								corev1.ResourceMemory: resource.MustParse("1Gi"),
							},
						},
					},
				},
			},
		}

		// Volume claim template
		storageQuantity := resource.MustParse(pg.Spec.Storage)
		sts.Spec.VolumeClaimTemplates = []corev1.PersistentVolumeClaim{
			{
				ObjectMeta: metav1.ObjectMeta{
					Name: "data",
				},
				Spec: corev1.PersistentVolumeClaimSpec{
					AccessModes: []corev1.PersistentVolumeAccessMode{
						corev1.ReadWriteOnce,
					},
					Resources: corev1.ResourceRequirements{
						Requests: corev1.ResourceList{
							corev1.ResourceStorage: storageQuantity,
						},
					},
				},
			},
		}

		return controllerutil.SetControllerReference(pg, sts, r.Scheme)
	})

	return err
}

func (r *PostgreSQLReconciler) reconcileService(ctx context.Context, pg *databasev1alpha1.PostgreSQL) error {
	svc := &corev1.Service{
		ObjectMeta: metav1.ObjectMeta{
			Name:      pg.Name,
			Namespace: pg.Namespace,
		},
	}

	_, err := controllerutil.CreateOrUpdate(ctx, r.Client, svc, func() error {
		svc.Spec = corev1.ServiceSpec{
			Selector: map[string]string{
				"app":      "postgresql",
				"instance": pg.Name,
			},
			Ports: []corev1.ServicePort{
				{
					Port:     5432,
					Name:     "postgresql",
					Protocol: corev1.ProtocolTCP,
				},
			},
			ClusterIP: "None", // Headless service
		}
		return controllerutil.SetControllerReference(pg, svc, r.Scheme)
	})

	return err
}

func (r *PostgreSQLReconciler) reconcileSecret(ctx context.Context, pg *databasev1alpha1.PostgreSQL) error {
	secret := &corev1.Secret{
		ObjectMeta: metav1.ObjectMeta{
			Name:      pg.Name + "-secret",
			Namespace: pg.Namespace,
		},
	}

	_, err := controllerutil.CreateOrUpdate(ctx, r.Client, secret, func() error {
		if secret.Data == nil {
			secret.Data = make(map[string][]byte)
		}
		
		// Generate password if not exists
		if _, ok := secret.Data["password"]; !ok {
			secret.Data["password"] = []byte(generatePassword(16))
		}

		return controllerutil.SetControllerReference(pg, secret, r.Scheme)
	})

	return err
}

func (r *PostgreSQLReconciler) cleanup(ctx context.Context, pg *databasev1alpha1.PostgreSQL) error {
	// Perform cleanup tasks
	// e.g., backup final state, remove external resources
	return nil
}

func generatePassword(length int) string {
	// Implement secure password generation
	return "changeme123"
}

func (r *PostgreSQLReconciler) SetupWithManager(mgr ctrl.Manager) error {
	return ctrl.NewControllerManagedBy(mgr).
		For(&databasev1alpha1.PostgreSQL{}).
		Owns(&appsv1.StatefulSet{}).
		Owns(&corev1.Service{}).
		Owns(&corev1.Secret{}).
		Complete(r)
}
EOF
```

### Phase 3: Webhook Infrastructure (4 hours)

#### Step 3: Implement Advanced Webhooks

```bash
# Create webhook for PostgreSQL
kubebuilder create webhook \
  --group database \
  --version v1alpha1 \
  --kind PostgreSQL \
  --defaulting \
  --programmatic-validation \
  --conversion

cat <<'EOF' > api/v1alpha1/postgresql_webhook.go
package v1alpha1

import (
	"fmt"
	
	"k8s.io/apimachinery/pkg/runtime"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/webhook"
	"sigs.k8s.io/controller-runtime/pkg/webhook/admission"
)

func (r *PostgreSQL) SetupWebhookWithManager(mgr ctrl.Manager) error {
	return ctrl.NewWebhookManagedBy(mgr).
		For(r).
		Complete()
}

//+kubebuilder:webhook:path=/mutate-database-example-com-v1alpha1-postgresql,mutating=true,failurePolicy=fail,sideEffects=None,groups=database.example.com,resources=postgresqls,verbs=create;update,versions=v1alpha1,name=mpostgresql.kb.io,admissionReviewVersions=v1

var _ webhook.Defaulter = &PostgreSQL{}

func (r *PostgreSQL) Default() {
	// Set defaults
	if r.Spec.Version == "" {
		r.Spec.Version = "15"
	}
	
	if r.Spec.Replicas == 0 {
		r.Spec.Replicas = 1
	}
	
	if r.Spec.Storage == "" {
		r.Spec.Storage = "10Gi"
	}
}

//+kubebuilder:webhook:path=/validate-database-example-com-v1alpha1-postgresql,mutating=false,failurePolicy=fail,sideEffects=None,groups=database.example.com,resources=postgresqls,verbs=create;update,versions=v1alpha1,name=vpostgresql.kb.io,admissionReviewVersions=v1

var _ webhook.Validator = &PostgreSQL{}

func (r *PostgreSQL) ValidateCreate() (admission.Warnings, error) {
	// Validate version
	validVersions := map[string]bool{
		"12": true, "13": true, "14": true, "15": true, "16": true,
	}
	if !validVersions[r.Spec.Version] {
		return nil, fmt.Errorf("invalid PostgreSQL version: %s", r.Spec.Version)
	}
	
	// Validate replicas for HA
	if r.Spec.Replicas > 1 && r.Spec.Replicas%2 == 0 {
		return []string{"Even number of replicas may cause split-brain"}, nil
	}
	
	return nil, nil
}

func (r *PostgreSQL) ValidateUpdate(old runtime.Object) (admission.Warnings, error) {
	oldPG := old.(*PostgreSQL)
	
	// Prevent downgrading version
	if r.Spec.Version < oldPG.Spec.Version {
		return nil, fmt.Errorf("downgrading PostgreSQL version is not allowed")
	}
	
	// Prevent reducing storage
	if r.Spec.Storage < oldPG.Spec.Storage {
		return nil, fmt.Errorf("reducing storage size is not allowed")
	}
	
	return r.ValidateCreate()
}

func (r *PostgreSQL) ValidateDelete() (admission.Warnings, error) {
	return nil, nil
}
EOF

# Install cert-manager for webhook certificates
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Create certificate issuer
cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: Issuer
metadata:
  name: selfsigned-issuer
  namespace: database-operator-system
spec:
  selfSigned: {}
---
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: serving-cert
  namespace: database-operator-system
spec:
  dnsNames:
  - database-operator-webhook-service.database-operator-system.svc
  - database-operator-webhook-service.database-operator-system.svc.cluster.local
  issuerRef:
    kind: Issuer
    name: selfsigned-issuer
  secretName: webhook-server-cert
EOF
```

### Phase 4: OLM Integration (3 hours)

#### Step 4: Create Operator Bundles for OLM

```bash
# Install OLM
curl -sL https://github.com/operator-framework/operator-lifecycle-manager/releases/download/v0.26.0/install.sh | bash -s v0.26.0

# Create bundle
cd operators/database-operator
operator-sdk generate kustomize manifests
make bundle IMG=gcr.io/my-project/database-operator:v0.1.0

# Bundle metadata
cat <<EOF > bundle/metadata/annotations.yaml
annotations:
  operators.operatorframework.io.bundle.channel.default.v1: stable
  operators.operatorframework.io.bundle.channels.v1: stable
  operators.operatorframework.io.bundle.manifests.v1: manifests/
  operators.operatorframework.io.bundle.mediatype.v1: registry+v1
  operators.operatorframework.io.bundle.metadata.v1: metadata/
  operators.operatorframework.io.bundle.package.v1: database-operator
  operators.operatorframework.io.metrics.builder: operator-sdk-v1.32.0
  operators.operatorframework.io.metrics.mediatype.v1: metrics+v1
  operators.operatorframework.io.metrics.project_layout: go.kubebuilder.io/v3
EOF

# Build and push bundle
make bundle-build bundle-push BUNDLE_IMG=gcr.io/my-project/database-operator-bundle:v0.1.0

# Create catalog
cat <<EOF > catalog.yaml
apiVersion: operators.coreos.com/v1alpha1
kind: CatalogSource
metadata:
  name: operator-platform-catalog
  namespace: olm
spec:
  sourceType: grpc
  image: gcr.io/my-project/operator-catalog:latest
  displayName: Operator Platform Catalog
  publisher: Platform Team
  updateStrategy:
    registryPoll:
      interval: 10m
EOF

kubectl apply -f catalog.yaml
```

### Phase 5: Observability (2 hours)

#### Step 5: Comprehensive Monitoring

```bash
# ServiceMonitor for operator metrics
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: database-operator-metrics
  namespace: database-operator-system
spec:
  selector:
    matchLabels:
      control-plane: controller-manager
  endpoints:
  - port: https
    scheme: https
    tlsConfig:
      insecureSkipVerify: true
---
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: database-operator-alerts
  namespace: database-operator-system
spec:
  groups:
  - name: database-operator
    interval: 30s
    rules:
    - alert: HighReconciliationErrors
      expr: rate(operator_reconciliation_errors_total[5m]) > 0.1
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High reconciliation error rate"
        description: "Controller {{ \$labels.controller }} has high error rate"
    
    - alert: ReconciliationDurationHigh
      expr: histogram_quantile(0.99, rate(operator_reconciliation_duration_seconds_bucket[5m])) > 30
      for: 10m
      labels:
        severity: warning
      annotations:
        summary: "Reconciliation taking too long"
        description: "99th percentile reconciliation duration is {{ \$value }}s"
EOF

# Grafana dashboard
cat <<'EOF' > monitoring/dashboard.json
{
  "title": "Operator Platform Dashboard",
  "panels": [
    {
      "id": 1,
      "title": "Reconciliation Rate",
      "targets": [{
        "expr": "sum(rate(operator_reconciliation_duration_seconds_count[5m])) by (controller)"
      }],
      "type": "graph"
    },
    {
      "id": 2,
      "title": "Managed Resources",
      "targets": [{
        "expr": "sum(operator_managed_resources) by (controller)"
      }],
      "type": "stat"
    },
    {
      "id": 3,
      "title": "Error Rate",
      "targets": [{
        "expr": "sum(rate(operator_reconciliation_errors_total[5m])) by (controller, error_type)"
      }],
      "type": "graph"
    }
  ]
}
EOF
```

## Testing

### Example: Deploy PostgreSQL Instance

```bash
cat <<EOF | kubectl apply -f -
apiVersion: database.example.com/v1alpha1
kind: PostgreSQL
metadata:
  name: app-database
  namespace: default
spec:
  version: "15"
  replicas: 3
  storage: "20Gi"
  databases:
  - name: appdb
    owner: appuser
  users:
  - name: appuser
    grants:
    - ALL
  backup:
    enabled: true
    schedule: "0 2 * * *"
    retention: 7
  monitoring:
    enabled: true
EOF

# Verify
kubectl get postgresql app-database
kubectl get statefulset app-database
kubectl get service app-database
kubectl describe postgresql app-database
```

## Cleanup

```bash
# Delete PostgreSQL instances
kubectl delete postgresql --all

# Uninstall operators
kubectl delete -f operators/database-operator/config/default

# Remove OLM
kubectl delete catalogsource operator-platform-catalog -n olm
```

## Key Learnings

1. **Framework design** - Reusable operator components
2. **Advanced CRDs** - Validation, defaulting, conversion
3. **Webhook patterns** - Admission control for operators
4. **OLM integration** - Operator lifecycle management
5. **Status management** - Conditions and phases
6. **Metrics** - Comprehensive observability
7. **Testing** - envtest for controller testing
8. **Multi-tenancy** - Namespace isolation

## References

- [Kubebuilder Book](https://book.kubebuilder.io)
- [Operator SDK](https://sdk.operatorframework.io)
- [OLM Documentation](https://olm.operatorframework.io)
- [controller-runtime](https://github.com/kubernetes-sigs/controller-runtime)
