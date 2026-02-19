# Helm Release Configuration
variable "release_name" {
  description = "Helm release name for cert-manager"
  type        = string
  default     = "cert-manager"
}

variable "helm_repository" {
  description = "Helm repository URL for cert-manager"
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
  description = "Kubernetes namespace for cert-manager"
  type        = string
  default     = "cert-manager"
}

variable "create_namespace" {
  description = "Create the Kubernetes namespace if it doesn't exist"
  type        = bool
  default     = true
}

variable "replicas" {
  description = "Number of cert-manager replicas"
  type        = number
  default     = 1
}

variable "cert_manager_image_tag" {
  description = "Docker image tag for cert-manager"
  type        = string
  default     = "v1.19.3"
}

variable "install_crds" {
  description = "Install cert-manager CRDs"
  type        = bool
  default     = true
}

variable "service_account_name" {
  description = "Service account name for cert-manager"
  type        = string
  default     = "cert-manager"
}

# ACME Configuration
variable "acme_server" {
  description = "ACME server endpoint (Let's Encrypt Production or Staging)"
  type        = string
  default     = "https://acme-v02.api.letsencrypt.org/directory"

  validation {
    condition     = can(regex("^https://", var.acme_server))
    error_message = "ACME server must be a valid HTTPS URL."
  }
}

variable "acme_email" {
  description = "Email address for ACME account registration"
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", var.acme_email))
    error_message = "ACME email must be a valid email address."
  }
}

# DNS01 Issuer Configuration
variable "create_dns01_issuer" {
  description = "Create a ClusterIssuer with DNS01 solver"
  type        = bool
  default     = true
}

variable "dns01_issuer_name" {
  description = "Name of the DNS01 ClusterIssuer"
  type        = string
  default     = "letsencrypt-dns01"
}

variable "dns01_provider" {
  description = "DNS provider for DNS01 solver (route53 or cloudflare)"
  type        = string
  default     = "route53"

  validation {
    condition     = contains(["route53", "cloudflare"], var.dns01_provider)
    error_message = "DNS01 provider must be 'route53' or 'cloudflare'."
  }
}

variable "dns01_route53_region" {
  description = "AWS region for Route53 DNS solver"
  type        = string
  default     = "us-east-1"
}

variable "dns01_route53_secret_name" {
  description = "Kubernetes secret name containing AWS credentials for Route53"
  type        = string
  default     = "route53-credentials"
}

variable "dns01_cloudflare_email" {
  description = "Cloudflare email for DNS solver"
  type        = string
  default     = ""
}

variable "dns01_cloudflare_secret_name" {
  description = "Kubernetes secret name containing Cloudflare API token"
  type        = string
  default     = "cloudflare-credentials"
}

variable "dns01_solver_dns_names" {
  description = "DNS names for which to use DNS01 solver"
  type        = list(string)
  default     = ["*.example.com"]
}

# HTTP01 Ingress Issuer Configuration
variable "create_http01_ingress_issuer" {
  description = "Create a ClusterIssuer with HTTP01 solver for Ingress"
  type        = bool
  default     = true
}

variable "http01_ingress_issuer_name" {
  description = "Name of the HTTP01 Ingress ClusterIssuer"
  type        = string
  default     = "letsencrypt-http01-ingress"
}

variable "http01_ingress_class" {
  description = "Ingress class for HTTP01 solver"
  type        = string
  default     = "nginx"
}

variable "http01_service_type" {
  description = "Service type for HTTP01 ingress (ClusterIP, NodePort, LoadBalancer)"
  type        = string
  default     = "ClusterIP"

  validation {
    condition     = contains(["ClusterIP", "NodePort", "LoadBalancer"], var.http01_service_type)
    error_message = "Service type must be 'ClusterIP', 'NodePort', or 'LoadBalancer'."
  }
}

variable "http01_ingress_selector_labels" {
  description = "Labels to select ingresses for HTTP01 solver"
  type        = map(string)
  default = {
    "cert-manager.io/acme-http01-ingress-class" = "nginx"
  }
}

# HTTP01 Gateway API Issuer Configuration
variable "create_http01_gateway_issuer" {
  description = "Create a ClusterIssuer with HTTP01 solver for Gateway API"
  type        = bool
  default     = false
}

variable "http01_gateway_issuer_name" {
  description = "Name of the HTTP01 Gateway API ClusterIssuer"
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
  default     = {}
}

# Namespace-scoped Issuers Configuration
variable "create_namespace_issuers" {
  description = "Create namespace-scoped Issuers in addition to ClusterIssuers"
  type        = bool
  default     = false
}

variable "namespace_dns01_issuers" {
  description = "List of namespace-scoped DNS01 Issuers to create"
  type = list(object({
    name           = string
    namespace      = string
    provider       = string
    route53_region = optional(string, "us-east-1")
    secret_name    = string
    dns_names      = list(string)
  }))
  default = []
}

variable "namespace_http01_issuers" {
  description = "List of namespace-scoped HTTP01 Issuers to create"
  type = list(object({
    name         = string
    namespace    = string
    ingress_class = string
    selector_labels = map(string)
  }))
  default = []
}

# Kubernetes Provider Configuration
variable "kubernetes_namespace" {
  description = "Kubernetes namespace provider configuration"
  type        = string
  default     = "cert-manager"
}
