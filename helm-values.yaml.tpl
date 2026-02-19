# Helm values for cert-manager - Terraform template
# This file is used by Terraform templatefile() function
# Variables are interpolated using ${variable_name} syntax

global:
  leaderElection:
    namespace: cert-manager
  rbac:
    create: true

replicaCount: ${replicas}

strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 1
    maxUnavailable: 0

image:
  repository: quay.io/jetstack/cert-manager-controller
  tag: ${image_tag}
  pullPolicy: IfNotPresent

podAnnotations:
  prometheus.io/scrape: "true"
  prometheus.io/port: "9402"
  prometheus.io/path: "/metrics"

resources:
  requests:
    cpu: 50m
    memory: 64Mi
  limits:
    cpu: 200m
    memory: 256Mi

serviceAccount:
  create: true
  name: ${service_account_name}
  annotations: {}

securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  fsGroup: 1000

podSecurityContext:
  runAsNonRoot: true
  runAsUser: 1000
  fsGroup: 1000

containerSecurityContext:
  allowPrivilegeEscalation: false
  capabilities:
    drop:
      - ALL
  readOnlyRootFilesystem: true
  runAsNonRoot: true
  runAsUser: 1000

installCRDs: ${install_crds}

# Feature gates
featureGates: ""

# Webhook configuration
webhook:
  enabled: true
  replicaCount: 1
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  
  image:
    repository: quay.io/jetstack/cert-manager-webhook
    tag: ${image_tag}
    pullPolicy: IfNotPresent
  
  resources:
    requests:
      cpu: 10m
      memory: 32Mi
    limits:
      cpu: 100m
      memory: 128Mi
  
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
  
  containerSecurityContext:
    allowPrivilegeEscalation: false
    capabilities:
      drop:
        - ALL
    readOnlyRootFilesystem: true
    runAsNonRoot: true
    runAsUser: 1000
  
  serviceType: ClusterIP
  port: 443
  hostNetwork: false
  timeoutSeconds: 10

# CA injector configuration
cainjector:
  enabled: true
  replicaCount: 1
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
  
  image:
    repository: quay.io/jetstack/cert-manager-cainjector
    tag: ${image_tag}
    pullPolicy: IfNotPresent
  
  resources:
    requests:
      cpu: 10m
      memory: 32Mi
    limits:
      cpu: 100m
      memory: 128Mi
  
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
  
  containerSecurityContext:
    allowPrivilegeEscalation: false
    capabilities:
      drop:
        - ALL
    readOnlyRootFilesystem: true
    runAsNonRoot: true
    runAsUser: 1000

# Tolerations for pod scheduling
tolerations: []

# Node affinity for pod scheduling
affinity: {}

# Pod disruption budget
podDisruptionBudget:
  enabled: false
  minAvailable: 1

# Helm hooks (optional)
preInstall: []
postInstall: []
preUpgrade: []
postUpgrade: []

# Prometheus monitoring
prometheus:
  enabled: false
  servicemonitor:
    enabled: false
    interval: 60s
    scrapeTimeout: 30s

# Priority class name (optional)
priorityClassName: ""

# DNS configuration for pods
dnsPolicy: ""
dnsConfig: {}
