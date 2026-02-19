# Complex example terraform.tfvars
# Update these values before running terraform apply

# REQUIRED: Your email for ACME account
acme_email = "admin@example.com"

# Optional: Adjust these as needed
chart_version = "v1.19.3"
namespace     = "cert-manager"
replicas      = 2

# DNS01 Route53 Configuration
# Update for your internal domains
dns01_route53_dns_names = ["*.internal", "*.db.internal"]
dns01_route53_region    = "us-east-1"

# HTTP01 Ingress Configuration
http01_ingress_class = "nginx"

# HTTP01 Gateway API Configuration
# Update based on your gateway name
http01_gateway_labels = {
  "acme.cert-manager.io/http01" = "true"
}

http01_gateway_selector_labels = {
  "gateway.networking.k8s.io/gateway-name" = "primary-gateway"
}

# Application Namespaces
application_namespaces = [
  "database",
  "api-services",
  "web-apps"
]

# Namespace-scoped DNS01 Issuers
namespace_dns01_issuers = [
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

# Namespace-scoped HTTP01 Issuers
namespace_http01_issuers = [
  {
    name          = "web-app-issuer"
    namespace     = "web-apps"
    ingress_class = "nginx"
    selector_labels = {
      "app.kubernetes.io/component" = "web"
    }
  }
]

# ACME Server
# Use staging for testing: https://acme-staging-v02.api.letsencrypt.org/directory
# Use production: https://acme-v02.api.letsencrypt.org/directory
acme_server = "https://acme-v02.api.letsencrypt.org/directory"
