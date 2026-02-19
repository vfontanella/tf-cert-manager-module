output "helm_release_id" {
  description = "The release ID of the Helm chart"
  value       = helm_release.cert_manager.id
}

output "helm_release_status" {
  description = "The status of the Helm release"
  value       = helm_release.cert_manager.status
}

output "helm_release_version" {
  description = "The version of the installed Helm chart"
  value       = helm_release.cert_manager.version
}

output "namespace_name" {
  description = "The Kubernetes namespace where cert-manager is installed"
  value       = var.namespace
}

output "dns01_cluster_issuer_name" {
  description = "The name of the DNS01 ClusterIssuer"
  value       = var.create_dns01_issuer ? kubernetes_manifest.cluster_issuer_dns01[0].manifest.metadata.name : null
}

output "http01_ingress_cluster_issuer_name" {
  description = "The name of the HTTP01 Ingress ClusterIssuer"
  value       = var.create_http01_ingress_issuer ? kubernetes_manifest.cluster_issuer_http01_ingress[0].manifest.metadata.name : null
}

output "http01_gateway_cluster_issuer_name" {
  description = "The name of the HTTP01 Gateway API ClusterIssuer"
  value       = var.create_http01_gateway_issuer ? kubernetes_manifest.cluster_issuer_http01_gateway[0].manifest.metadata.name : null
}

output "namespace_dns01_issuers" {
  description = "Names of created namespace-scoped DNS01 Issuers"
  value = {
    for name, issuer in kubernetes_manifest.issuer_dns01 :
    name => issuer.manifest.metadata.name
  }
}

output "namespace_http01_issuers" {
  description = "Names of created namespace-scoped HTTP01 Issuers"
  value = {
    for name, issuer in kubernetes_manifest.issuer_http01 :
    name => issuer.manifest.metadata.name
  }
}

output "cert_manager_service_account" {
  description = "Service account name used by cert-manager"
  value       = var.service_account_name
}

output "acme_server" {
  description = "ACME server endpoint being used"
  value       = var.acme_server
}

output "module_version" {
  description = "Version of the cert-manager Terraform module"
  value       = "1.0.0"
}
