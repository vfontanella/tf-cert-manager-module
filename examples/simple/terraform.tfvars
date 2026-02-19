# Simple example terraform.tfvars
# Update these values before running terraform apply

# REQUIRED: Your email for ACME account
acme_email = "admin@example.com"

# Optional: Adjust these as needed
chart_version = "v1.14.0"
namespace     = "cert-manager"
replicas      = 1

# DNS01 Solver Configuration
# Update DNS names to match your domains
dns01_solver_dns_names = ["*.example.com", "example.com"]
dns01_provider         = "route53"
dns01_route53_region   = "us-east-1"

# HTTP01 Ingress Solver Configuration
http01_ingress_class = "nginx"

# ACME Server
# Use staging for testing: https://acme-staging-v02.api.letsencrypt.org/directory
# Use production: https://acme-v02.api.letsencrypt.org/directory
acme_server = "https://acme-v02.api.letsencrypt.org/directory"
