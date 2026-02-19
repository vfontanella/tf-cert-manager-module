variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/config"
}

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
  default     = 1
}

variable "install_crds" {
  description = "Install CRDs"
  type        = bool
  default     = true
}

variable "acme_server" {
  description = "ACME server endpoint"
  type        = string
  default     = "https://acme-v02.api.letsencrypt.org/directory"
}

variable "acme_email" {
  description = "ACME email address (REQUIRED)"
  type        = string
}

variable "create_dns01_issuer" {
  description = "Create DNS01 issuer"
  type        = bool
  default     = true
}

variable "dns01_issuer_name" {
  description = "DNS01 issuer name"
  type        = string
  default     = "letsencrypt-dns01"
}

variable "dns01_provider" {
  description = "DNS provider (route53 or cloudflare)"
  type        = string
  default     = "route53"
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

variable "dns01_solver_dns_names" {
  description = "DNS names for DNS01 solver"
  type        = list(string)
  default     = ["*.example.com"]
}

variable "create_http01_ingress_issuer" {
  description = "Create HTTP01 Ingress issuer"
  type        = bool
  default     = true
}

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
