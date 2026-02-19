variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/config"
}

# Helm configuration
variable "release_name" {
  description = "Helm release name"
  type        = string
  default     = "cert-manager"
}

variable "helm_repository" {
  description = "Helm repository URL"
  type        = string
  default     = "https://charts.jetstack.io"
}

variable "helm_chart" {
  description = "Helm chart name"
  type        = string
  default     = "cert-manager"
}

variable "chart_version" {
  description = "Helm chart version"
  type        = string
  default     = "v1.14.0"
}

variable "namespace" {
  description = "Kubernetes namespace"
  type        = string
  default     = "cert-manager"
}

variable "create_namespace" {
  description = "Create namespace if missing"
  type        = bool
  default     = true
}

variable "replicas" {
  description = "Number of replicas"
  type        = number
  default     = 2
}

variable "install_crds" {
  description = "Install CRDs"
  type        = bool
  default     = true
}

# ACME configuration
variable "acme_server" {
  description = "ACME server endpoint"
  type        = string
  default     = "https://acme-v02.api.letsencrypt.org/directory"
}

variable "acme_email" {
  description = "ACME email address (REQUIRED)"
  type        = string
}

# DNS01 - Route53 Issuer (for internal domains)
variable "dns01_issuer_name_route53" {
  description = "Route53 DNS01 issuer name"
  type        = string
  default     = "letsencrypt-dns01-route53"
}

variable "dns01_route53_region" {
  description = "Route53 region"
  type        = string
  default     = "us-east-1"
}

variable "dns01_route53_secret_name" {
  description = "Route53 secret name"
  type        = string
  default     = "route53-credentials"
}

variable "dns01_route53_dns_names" {
  description = "DNS names for Route53 DNS01 solver"
  type        = list(string)
  default     = ["*.internal", "*.db.internal"]
}

# DNS01 - Cloudflare Issuer (for public domains) - via namespace issuers
variable "dns01_cloudflare_email" {
  description = "Cloudflare email"
  type        = string
  default     = ""
}

# HTTP01 Ingress Issuer Configuration
variable "http01_ingress_issuer_name" {
  description = "HTTP01 Ingress issuer name"
  type        = string
  default     = "letsencrypt-http01-ingress"
}

variable "http01_ingress_class" {
  description = "Ingress class"
  type        = string
  default     = "nginx"
}

variable "http01_service_type" {
  description = "Service type"
  type        = string
  default     = "ClusterIP"
}

variable "http01_ingress_selector_labels" {
  description = "HTTP01 ingress selector labels"
  type        = map(string)
  default = {
    "cert-manager.io/acme-http01-ingress-class" = "nginx"
  }
}

# HTTP01 Gateway API Issuer Configuration
variable "http01_gateway_issuer_name" {
  description = "HTTP01 Gateway issuer name"
  type        = string
  default     = "letsencrypt-http01-gateway"
}

variable "http01_gateway_labels" {
  description = "Labels for Gateway API HTTPRoute selection"
  type        = map(string)
  default = {
    "acme.cert-manager.io/http01" = "true"
  }
}

variable "http01_gateway_selector_labels" {
  description = "Labels to select for Gateway API HTTP01 solver"
  type        = map(string)
  default = {
    "gateway.networking.k8s.io/gateway-name" = "primary-gateway"
  }
}

# Application namespaces to create
variable "application_namespaces" {
  description = "Application namespaces to create"
  type        = list(string)
  default = [
    "database",
    "api-services",
    "web-apps"
  ]
}

# Namespace-scoped DNS01 Issuers
variable "namespace_dns01_issuers" {
  description = "Namespace-scoped DNS01 Issuers"
  type = list(object({
    name           = string
    namespace      = string
    provider       = string
    route53_region = optional(string, "us-east-1")
    secret_name    = string
    dns_names      = list(string)
  }))
  default = [
    {
      name           = "internal-db-issuer"
      namespace      = "database"
      provider       = "route53"
      route53_region = "us-east-1"
      secret_name    = "route53-credentials"
      dns_names      = ["*.internal", "*.db.internal"]
    },
    {
      name           = "api-cloudflare-issuer"
      namespace      = "api-services"
      provider       = "route53"
      route53_region = "us-east-1"
      secret_name    = "route53-credentials"
      dns_names      = ["*.api.example.com"]
    }
  ]
}

# Namespace-scoped HTTP01 Issuers
variable "namespace_http01_issuers" {
  description = "Namespace-scoped HTTP01 Issuers"
  type = list(object({
    name            = string
    namespace       = string
    ingress_class   = string
    selector_labels = map(string)
  }))
  default = [
    {
      name          = "web-app-issuer"
      namespace     = "web-apps"
      ingress_class = "nginx"
      selector_labels = {
        "app.kubernetes.io/component" = "web"
      }
    }
  ]
}
