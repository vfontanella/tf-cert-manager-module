# Outputs are already defined in main.tf
# This file is for reference
# Uncomment the outputs below if you want additional detailed outputs

# output "detailed_cluster_issuers" {
#   value = {
#     "Route53 DNS01" = {
#       name      = module.cert_manager.dns01_cluster_issuer_name
#       provider  = "route53"
#       domains   = "*.internal, *.db.internal"
#     }
#     "HTTP01 Ingress" = {
#       name         = module.cert_manager.http01_ingress_cluster_issuer_name
#       ingress_class = "nginx"
#     }
#     "HTTP01 Gateway API" = {
#       name   = module.cert_manager.http01_gateway_cluster_issuer_name
#       labels = "acme.cert-manager.io/http01: true"
#     }
#   }
# }

# output "namespace_issuers_by_namespace" {
#   value = {
#     database = {
#       dns01   = "internal-db-issuer"
#       domains = "*.internal, *.db.internal"
#     }
#     api-services = {
#       dns01   = "api-cloudflare-issuer"
#       domains = "*.api.example.com"
#       http01  = "web-app-issuer"
#     }
#     web-apps = {
#       http01  = "web-app-issuer"
#     }
#   }
# }

# output "certificate_usage_commands" {
#   value = {
#     "Check ClusterIssuers" = "kubectl get clusterissuers"
#     "Check Issuers" = "kubectl get issuers --all-namespaces"
#     "Check Certificates" = "kubectl get certificates --all-namespaces"
#     "Check for Issues" = "kubectl describe certificate <name> -n <namespace>"
#     "View Cert-Manager Logs" = "kubectl logs -n cert-manager -l app=cert-manager -f"
#   }
# }
