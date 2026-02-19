# Multi-Environment Setup Guide

This guide demonstrates how to use this cert-manager Terraform module across multiple environments (dev, staging, production) with different configurations for each.

## Directory Structure

```
my-infrastructure/
├── cert-manager/
│   ├── base/                    # Shared module
│   │   └── terraform.tf
│   ├── dev/
│   │   ├── main.tf
│   │   ├── terraform.tfvars
│   │   └── outputs.tf
│   ├── staging/
│   │   ├── main.tf
│   │   ├── terraform.tfvars
│   │   └── outputs.tf
│   └── prod/
│       ├── main.tf
│       ├── terraform.tfvars
│       └── outputs.tf
```

## Environment Configurations

### Development Environment

**dev/terraform.tfvars**:
```hcl
# Development: Single replica, staging ACME
replicas    = 1
acme_server = "https://acme-staging-v02.api.letsencrypt.org/directory"
acme_email  = "dev-team@example.com"
namespace   = "cert-manager"

# Development uses HTTP01 only (no Route53)
create_dns01_issuer = false
create_http01_ingress_issuer = true
create_http01_gateway_issuer = false

dns01_solver_dns_names = []
http01_ingress_class = "nginx"

# Test with staging certificates
chart_version = "v1.14.0"
```

**dev/main.tf**:
```hcl
# Use local module path or remote source
module "cert_manager" {
  source = "../"

  # Reference all variables from terraform.tfvars
  replicas    = var.replicas
  acme_server = var.acme_server
  acme_email  = var.acme_email
  # ... other variables
}
```

### Staging Environment

**staging/terraform.tfvars**:
```hcl
# Staging: High availability prep, production ACME (production domain)
replicas    = 2
acme_server = "https://acme-v02.api.letsencrypt.org/directory"
acme_email  = "devops-team@example.com"
namespace   = "cert-manager"

# Staging has both DNS01 and HTTP01
create_dns01_issuer = true
create_http01_ingress_issuer = true
create_http01_gateway_issuer = true

dns01_provider = "route53"
dns01_route53_region = "us-east-1"
dns01_route53_secret_name = "route53-credentials"
dns01_solver_dns_names = ["*.staging.example.com"]

http01_ingress_class = "nginx"
http01_service_type = "LoadBalancer"

# Enable namespace issuers for testing
create_namespace_issuers = true
namespace_dns01_issuers = [
  {
    name           = "staging-issuer"
    namespace      = "staging-apps"
    provider       = "route53"
    route53_region = "us-east-1"
    secret_name    = "route53-credentials"
    dns_names      = ["*.staging.example.com"]
  }
]
```

### Production Environment

**prod/terraform.tfvars**:
```hcl
# Production: High availability, all resolvers, multiple providers
replicas    = 3
acme_server = "https://acme-v02.api.letsencrypt.org/directory"
acme_email  = "ops@example.com"
namespace   = "cert-manager"

# Production uses all available solvers
create_dns01_issuer = true
create_http01_ingress_issuer = true
create_http01_gateway_issuer = true

# Multiple DNS providers
dns01_provider = "route53"
dns01_route53_region = "us-east-1"
dns01_route53_secret_name = "route53-credentials-prod"
dns01_solver_dns_names = ["*.example.com", "*.api.example.com"]

http01_ingress_class = "nginx"
http01_service_type = "LoadBalancer"
http01_ingress_selector_labels = {
  "cert-manager.io/acme-http01" = "true"
  "environment" = "prod"
}

# Multiple namespace issuers for different teams
create_namespace_issuers = true
namespace_dns01_issuers = [
  {
    name           = "api-issuer"
    namespace      = "api-team"
    provider       = "route53"
    route53_region = "us-east-1"
    secret_name    = "route53-credentials-prod"
    dns_names      = ["*.api.example.com"]
  },
  {
    name           = "web-issuer"
    namespace      = "web-team"
    provider       = "route53"
    route53_region = "us-east-1"
    secret_name    = "route53-credentials-prod"
    dns_names      = ["*.web.example.com"]
  }
]

namespace_http01_issuers = [
  {
    name          = "api-http01-issuer"
    namespace     = "api-team"
    ingress_class = "nginx"
    selector_labels = {
      "team" = "api"
    }
  }
]
```

## Deployment Workflow

### Initial Setup

1. **Create Route53 Credentials Secret (One-time)**:

```bash
# Create for each environment
for ENV in dev staging prod; do
  kubectl create secret generic route53-credentials \
    --from-literal=aws-access-key-id=$AWS_ACCESS_KEY_ID_$ENV \
    --from-literal=aws-secret-access-key=$AWS_SECRET_ACCESS_KEY_$ENV \
    -n cert-manager \
    --dry-run=client -o yaml | \
    kubectl apply -f - -c $ENV
done
```

2. **Initialize Terraform**:

```bash
for ENV in dev staging prod; do
  cd $ENV
  terraform init
  cd ..
done
```

### Deploy to Dev

```bash
cd dev

# Plan changes
terraform plan

# Apply
terraform apply

# Verify
terraform output

cd ..
```

### Deploy to Staging

```bash
cd staging

# Plan changes
terraform plan

# Apply with approval
terraform apply

# Verify with detailed outputs
terraform output

# Health check
kubectl get clusterissuers
kubectl get issuers -n staging-apps

cd ..
```

### Deploy to Production

```bash
cd prod

# Create a plan file for review
terraform plan -out=plan.out

# Display plan for review
terraform show plan.out

# Apply after approval (may require multiple approvals)
terraform apply plan.out

# Verify critical resources
kubectl get clusterissuers -o wide
kubectl get pods -n cert-manager -o wide
kubectl get certificates --all-namespaces

cd ..
```

## Managing Secrets Across Environments

### Using Separate AWS IAM Users

```bash
# Dev: Limited permissions
aws iam create-user --user-name cert-manager-dev
aws iam attach-user-policy --user-name cert-manager-dev \
  --policy-arn arn:aws:iam::aws:policy/AmazonRoute53ReadOnlyAccess

# Staging: Route53 access to staging zone
aws iam create-user --user-name cert-manager-staging
aws iam put-user-policy --user-name cert-manager-staging \
  --policy-name route53-staging-only --policy-document '{...}'

# Prod: Full Route53 access to production zones
aws iam create-user --user-name cert-manager-prod
aws iam put-user-policy --user-name cert-manager-prod \
  --policy-name route53-prod-access --policy-document '{...}'
```

### Secret Rotation

```bash
# Rotate dev secrets
for ENV in dev staging prod; do
  kubectl delete secret route53-credentials -n cert-manager --context=$ENV-cluster || true
  kubectl create secret generic route53-credentials \
    --from-literal=aws-access-key-id=$NEW_KEY_ID \
    --from-literal=aws-secret-access-key=$NEW_SECRET_KEY \
    -n cert-manager --context=$ENV-cluster
done
```

## Monitoring and Alerts

### Check Issuer Status Across Environments

```bash
#!/bin/bash
for ENV in dev staging prod; do
  echo "=== $ENV Environment ==="
  kubectl get clusterissuers --context=$ENV-cluster
  kubectl get issuers --all-namespaces --context=$ENV-cluster
  echo ""
done
```

### Certificate Status Matrix

```bash
#!/bin/bash
for ENV in dev staging prod; do
  echo "=== $ENV Environment - Certificates ==="
  kubectl get certificates --all-namespaces --context=$ENV-cluster \
    -o custom-columns=NAMESPACE:.metadata.namespace,NAME:.metadata.name,READY:.status.conditions[?(@.type==\"Ready\")].status,EXPIRATION:.metadata.annotations[\"cert-manager\.io/certificate-expiration\"]
  echo ""
done
```

## Upgrading Across Environments

### Staged Upgrade Plan

1. **Upgrade cert-manager version in dev** first
2. **Test with staging** ACME issuance
3. **Deploy to production** with approval gates

```bash
# Update in dev/terraform.tfvars
chart_version = "v1.15.0"

# Test in dev
cd dev && terraform apply && cd ..

# Monitor dev for 24 hours
# Then update staging/terraform.tfvars and repeat
```

## Cost Optimization

### Development
- Single replica
- Staging ACME (free)
- Minimal resource requests

### Staging  
- 2 replicas (cost: ~$50-100/month on cloud)
- Production ACME but for staging domains
- Monitor resource usage

### Production
- 3 replicas (HA)
- Production ACME
- Cost: ~$150-250/month + Route53 costs

## Rollback Procedure

```bash
# If something fails in production:
cd prod

# Revert to previous version in state
terraform plan -destroy
# OR
git revert <commit-hash>
terraform apply

# Verify rollback
kubectl get clusterissuers
kubectl describe clusterissuer <name>
```

## Best Practices Summary

1. **Always test in dev first** before staging/production
2. **Use separate AWS credentials** for each environment
3. **Keep terraform.tfvars in version control** (no secrets)
4. **Use terraform.tfvars.example** for secret placeholders
5. **Document environment-specific decisions** in comments
6. **Use GitOps** for production deployments (ArgoCD, Flux)
7. **Implement approval gates** for production changes
8. **Maintain runbooks** for common operations
9. **Monitor certificate expiration** and set alerts
10. **Test disaster recovery** practices regularly

## Useful Commands

```bash
# Validate all environments
for ENV in dev staging prod; do
  cd $ENV
  terraform fmt -check
  terraform validate
  cd ..
done

# Create terraform plan for all
for ENV in dev staging prod; do
  terraform -chdir=$ENV plan -out=$ENV.plan
done

# Show differences across environments
terraform -chdir=dev output > dev.json
terraform -chdir=staging output > staging.json
terraform -chdir=prod output > prod.json
diff dev.json staging.json
```
