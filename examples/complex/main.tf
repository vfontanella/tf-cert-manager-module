terraform {
  required_version = ">= 1.6"

  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = ">= 3.1.1"
    }

    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 3.0.1"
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

# Call the cert-manager module with advanced configuration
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

  # Primary DNS01 issuer with Route53 (for internal domains)
  create_dns01_issuer       = true
  dns01_issuer_name         = var.dns01_issuer_name_route53
  dns01_provider            = "route53"
  dns01_route53_region      = var.dns01_route53_region
  dns01_route53_secret_name = var.dns01_route53_secret_name
  dns01_solver_dns_names    = var.dns01_route53_dns_names

  # HTTP01 Ingress issuer configuration
  create_http01_ingress_issuer      = true
  http01_ingress_issuer_name        = var.http01_ingress_issuer_name
  http01_ingress_class              = var.http01_ingress_class
  http01_service_type               = var.http01_service_type
  http01_ingress_selector_labels    = var.http01_ingress_selector_labels

  # HTTP01 Gateway API issuer configuration (enabled for complex example)
  create_http01_gateway_issuer       = true
  http01_gateway_issuer_name         = var.http01_gateway_issuer_name
  http01_gateway_labels              = var.http01_gateway_labels
  http01_gateway_selector_labels     = var.http01_gateway_selector_labels

  # Namespace-scoped issuers
  create_namespace_issuers = true
  namespace_dns01_issuers  = var.namespace_dns01_issuers
  namespace_http01_issuers = var.namespace_http01_issuers
}

# Create required namespaces for application examples
resource "kubernetes_namespace" "app_namespaces" {
  for_each = toset(var.application_namespaces)

  metadata {
    name = each.value
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      "cert-manager.io/issuer"       = "enabled"
    }
  }
}

# Output useful information
output "cert_manager_namespace" {
  value       = module.cert_manager.namespace_name
  description = "Namespace where cert-manager is installed"
}

output "cluster_issuers" {
  value = {
    dns01_route53  = module.cert_manager.dns01_cluster_issuer_name
    http01_ingress = module.cert_manager.http01_ingress_cluster_issuer_name
    http01_gateway = module.cert_manager.http01_gateway_cluster_issuer_name
  }
  description = "Created ClusterIssuers"
}

output "namespace_issuers" {
  value = {
    dns01_issuers  = module.cert_manager.namespace_dns01_issuers
    http01_issuers = module.cert_manager.namespace_http01_issuers
  }
  description = "Created namespace-scoped Issuers"
}

output "application_namespaces" {
  value       = kubernetes_namespace.app_namespaces[*].metadata[0].name
  description = "Created application namespaces"
}

output "cluster_issuers_ready" {
  value       = "Check with: kubectl get clusterissuers"
  description = "Command to verify ClusterIssuers are ready"
}
