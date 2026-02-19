output "helm_release_status" {
  description = "Helm release status"
  value       = module.cert_manager.helm_release_status
}

output "namespace_name" {
  description = "Cert-manager namespace"
  value       = module.cert_manager.namespace_name
}

output "dns01_issuer" {
  description = "DNS01 ClusterIssuer name"
  value       = module.cert_manager.dns01_cluster_issuer_name
}

output "http01_ingress_issuer" {
  description = "HTTP01 Ingress ClusterIssuer name"
  value       = module.cert_manager.http01_ingress_cluster_issuer_name
}

output "acme_server" {
  description = "ACME server endpoint"
  value       = module.cert_manager.acme_server
}
