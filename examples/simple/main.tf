terraform {
  required_version = ">= 1.0"

  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = ">= 2.6.0"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.16.0"
    }
  }
}

provider "helm" {
  kubernetes {
    config_path = var.kubeconfig_path
  }
}

provider "kubernetes" {
  config_path = var.kubeconfig_path
}

# Call the cert-manager module
module "cert_manager" {
  source = "../../"

  # Helm configuration
  release_name      = var.release_name
  helm_repository   = var.helm_repository
  helm_chart        = var.helm_chart
  chart_version     = var.chart_version
  namespace         = var.namespace
  create_namespace  = var.create_namespace
  replicas          = var.replicas
  install_crds      = var.install_crds

  # ACME configuration
  acme_server = var.acme_server
  acme_email  = var.acme_email

  # DNS01 issuer configuration
  create_dns01_issuer       = var.create_dns01_issuer
  dns01_issuer_name         = var.dns01_issuer_name
  dns01_provider            = var.dns01_provider
  dns01_route53_region      = var.dns01_route53_region
  dns01_route53_secret_name = var.dns01_route53_secret_name
  dns01_solver_dns_names    = var.dns01_solver_dns_names

  # HTTP01 Ingress issuer configuration
  create_http01_ingress_issuer      = var.create_http01_ingress_issuer
  http01_ingress_issuer_name        = var.http01_ingress_issuer_name
  http01_ingress_class              = var.http01_ingress_class
  http01_service_type               = var.http01_service_type
  http01_ingress_selector_labels    = var.http01_ingress_selector_labels

  # HTTP01 Gateway disabled for simple example
  create_http01_gateway_issuer = false
}
