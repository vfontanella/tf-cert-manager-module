# Module Architecture Overview

This document provides an overview of the cert-manager Terraform module structure, components, and capabilities.

## Directory Structure

```
cert-manager/
├── main.tf                          # Core module implementation
├── variables.tf                     # Input variables
├── outputs.tf                       # Output values
├── versions.tf                      # Provider requirements (Helm, Kubernetes)
├── helm-values.yaml                 # Helm chart values template
├── .gitignore                       # Git ignore rules
├── README.md                        # Main documentation
├── QUICKSTART.md                    # Quick start guide
├── TROUBLESHOOTING.md               # Troubleshooting guide
├── MULTI_ENVIRONMENT.md             # Multi-environment setup guide
├── examples/
│   ├── simple/                      # Basic cert-manager setup
│   │   ├── main.tf                  # Simple example main config
│   │   ├── variables.tf             # Simple example variables
│   │   ├── outputs.tf               # Simple example outputs
│   │   ├── terraform.tfvars         # Simple example values (template)
│   │   ├── README.md                # Simple example documentation
│   │   └── certificate-example.yaml # Certificate examples
│   └── complex/                     # Advanced multi-issuer setup
│       ├── main.tf                  # Complex example main config
│       ├── variables.tf             # Complex example variables
│       ├── outputs.tf               # Complex example outputs
│       ├── terraform.tfvars         # Complex example values (template)
│       ├── README.md                # Complex example documentation
│       └── certificate-examples.yaml# Advanced certificate examples
```

## Module Features

### 1. Helm Chart Installation
- Installs cert-manager via official Jetstack Helm chart
- Configurable replicas, image tag, and namespace
- Automatic CRD installation and management
- Configurable resource requests/limits

### 2. ACME Integration (Let's Encrypt)
- Support for Let's Encrypt Production and Staging endpoints
- Configurable ACME email for account registration
- Automatic certificate renewal (default: 90 days)
- Rate-limit aware configuration

### 3. DNS01 Challenge Solver
- **AWS Route53**: For internal and public domains
  - IAM credential-based authentication
  - Region-specific configuration
  - Wildcard and CNAME support
  
- **Cloudflare**: Alternative DNS provider
  - API token authentication
  - Global DNS management
  - Zone-specific or wildcard support

### 4. HTTP01 Challenge Solver
- **Ingress-based**: Traditional HTTP01 validation
  - Compatible with any Ingress controller
  - Service type configuration (ClusterIP, NodePort, LoadBalancer)
  - Label-based ingress selection
  
- **Gateway API-based**: Modern Gateway API integration
  - HTTPRoute-based challenge validation
  - Gateway-specific label selection
  - Future-proof implementation

### 5. Issuer Types

#### ClusterIssuers (Cluster-wide)
- Global certificate issuance
- Shared across all namespaces
- Three pre-configured variants:
  - `letsencrypt-dns01-route53`: DNS01 with Route53
  - `letsencrypt-http01-ingress`: HTTP01 with Ingress
  - `letsencrypt-http01-gateway`: HTTP01 with Gateway API

#### Namespace Issuers (Namespace-scoped)
- Application-specific certificate management
- Isolated per namespace
- Support for both DNS01 and HTTP01
- Configurable via variables

### 6. Security Features
- ClusterRole and ClusterRoleBinding for least privilege
- Service account isolation
- Webhook certificate management via ca-injector
- Secret encryption in etcd
- RBAC-enforced access control

## Component Architecture

```
┌─────────────────────────────────────────────────────┐
│              Kubernetes Cluster                     │
├─────────────────────────────────────────────────────┤
│                                                     │
│  ┌──────────────────────────────────────────────┐   │
│  │         cert-manager Namespace               │   │
│  │  ┌────────────────────────────────────────┐  │   │
│  │  │  Cert-Manager Controller Pod(s)        │  │   │
│  │  │  - Manages certificate lifecycle       │  │   │
│  │  │  - Handles ACME challenges             │  │   │
│  │  │  - Updates TLS secrets                 │  │   │
│  │  └────────────────────────────────────────┘  │   │
│  │                                              │   │
│  │  ┌────────────────────────────────────────┐  │   │
│  │  │  Webhook Pod(s)                        │  │   │
│  │  │  - Validates Certificate resources     │  │   │
│  │  │  - Certificate injection               │  │   │
│  │  └────────────────────────────────────────┘  │   │
│  │                                              │   │
│  │  ┌────────────────────────────────────────┐  │   │
│  │  │  CA Injector Pod(s)                    │  │   │
│  │  │  - Injects webhook CA certificates     │  │   │
│  │  │  - Maintains webhook trust             │  │   │
│  │  └────────────────────────────────────────┘  │   │
│  │                                              │   │
│  │  ┌────────────────────────────────────────┐  │   │
│  │  │  ClusterIssuers                        │  │   │
│  │  │  - DNS01 (Route53, Cloudflare)         │  │   │
│  │  │  - HTTP01 (Ingress, Gateway API)       │  │   │
│  │  │  - ACME account management             │  │   │
│  │  └────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────┘   │
│                                                     │
│  ┌──────────────────────────────────────────────┐   │
│  │      Application Namespaces                  │   │
│  │  ┌────────────────────────────────────────┐  │   │
│  │  │  Application Pod(s)                    │  │   │
│  │  │  - Uses TLS secrets for HTTPS          │  │   │
│  │  │  - Certificate auto-renewal            │  │   │
│  │  └────────────────────────────────────────┘  │   │
│  │                                              │   │
│  │  ┌────────────────────────────────────────┐  │   │
│  │  │  Certificate Resources                 │  │   │
│  │  │  - Reference Issuers                   │  │   │
│  │  │  - Specify domains (SAN)               │  │   │
│  │  │  - Define renewal windows              │  │   │
│  │  └────────────────────────────────────────┘  │   │
│  │                                              │   │
│  │  ┌────────────────────────────────────────┐  │   │
│  │  │  TLS Secrets                           │  │   │
│  │  │  - certificate (tls.crt)               │  │   │
│  │  │  - private key (tls.key)               │  │   │
│  │  │  - CA chain (ca.crt)                   │  │   │
│  │  └────────────────────────────────────────┘  │   │
│  └──────────────────────────────────────────────┘   │
│                                                     │
└─────────────────────────────────────────────────────┘
         │                              │
         │ACME Challenges               │Secret Updates
         │(DNS/HTTP)                    │
         ▼                              ▼
    ┌─────────────────┐          ┌─────────────────┐
    │  Let's Encrypt  │          │    Ingress      │
    │  (ACME Server)  │          │  Controller     │
    └─────────────────┘          └─────────────────┘
         │                              │
         │DNS Updates                   │
         │(Route53/Cloudflare)          │
         ▼                              ▼
    ┌─────────────────┐          ┌─────────────────┐
    │  Route53 / CF   │          │  Load Balancer  │
    │  DNS Provider   │          │  (Ingress)      │
    └─────────────────┘          └─────────────────┘
```

## Variable Organization

### Tier 1: Helm Configuration
- `release_name`: Helm release identifier
- `helm_repository`, `helm_chart`: Chart location
- `chart_version`: Specific version
- `namespace`: Kubernetes namespace
- `create_namespace`: Namespace creation
- `replicas`: Pod replicas
- `install_crds`: CRD installation

### Tier 2: ACME Configuration
- `acme_server`: Let's Encrypt endpoint
- `acme_email`: ACME account email

### Tier 3: Solver Configuration
- DNS01: Provider, credentials, domain selection
- HTTP01 Ingress: Class, service type, label selection
- HTTP01 Gateway: Label selection, route matching

### Tier 4: Issuer Configuration
- ClusterIssuer creation flags
- Namespace issuer definitions
- Provider-specific credentials

## Output Structure

```hcl
# Helm Release Info
helm_release_id       # Release identifier
helm_release_status   # Current status
helm_release_version  # Installed version

# Issuer Info
dns01_cluster_issuer_name              # ClusterIssuer name
http01_ingress_cluster_issuer_name     # ClusterIssuer name
http01_gateway_cluster_issuer_name     # ClusterIssuer name
namespace_dns01_issuers                # Map of namespace issuers
namespace_http01_issuers               # Map of namespace issuers

# Configuration Info
namespace_name                 # Cert-manager namespace
cert_manager_service_account   # Service account name
acme_server                    # ACME endpoint
module_version                 # Module version tag
```

## Typical Workflow

1. **Initialization Phase**
   - Apply module with DNS/HTTP solver configuration
   - Helm chart installs cert-manager
   - ClusterIssuers are created
   - Webhooks and CA injector initialize

2. **Certificate Request Phase**
   - Create Certificate resource in application namespace
   - Reference appropriate Issuer/ClusterIssuer
   - Specify domains via `dnsNames` field
   - Configure renewal window

3. **Challenge Phase**
   - Cert-manager detects new Certificate resource
   - Creates Challenge resource
   - Initiates ACME challenge (DNS01 or HTTP01)
   - Let's Encrypt validates domain ownership

4. **Fulfillment Phase**
   - Challenge succeeds
   - Certificate is issued
   - TLS secret created in namespace
   - Application pod mounts secret

5. **Renewal Phase**
   - Cert-manager monitors expiration
   - Initiates renewal before expiration (default: 30 days)
   - Repeats challenge/fulfillment process
   - Updates secret in-place

## Extensibility Points

### Custom Issuers
Create additional namespace-scoped issuers:
```hcl
variable "custom_issuers" {
  type = list(object({ ... }))
  # Define custom issuer configurations
}
```

### Multiple DNS Providers
Use `for_each` to create issuers per provider:
```hcl
for_each = var.dns_providers
# Create issuer for each provider
```

### Provider Integration
Extend to support:
- Private CAs (Vault, AWS ACM PCA)
- Corporate CAs (Sectigo, GlobalSign)
- Alternative ACME servers

## Monitoring and Observability

### Key Metrics to Monitor
- Certificate readiness status
- Certificate expiration dates
- ACME challenge success/failure rates
- Certificate issuance latency
- Cert-manager pod health

### Logs and Events
- Cert-manager controller logs
- Webhook logs
- CA injector logs
- Certificate events and conditions

## Performance Characteristics

### Typical Latency
- Certificate issuance: 30-60 seconds (HTTP01)
- Certificate issuance: 2-10 minutes (DNS01, DNS propagation dependent)
- Secret update propagation: <5 seconds

### Resource Usage
- Controller: 50-200m CPU, 64-256Mi Memory
- Webhook: 10-100m CPU, 32-128Mi Memory
- CA Injector: 10-100m CPU, 32-128Mi Memory

### Scalability
- Single cert-manager installation can handle 1000s of certificates
- Horizontal scaling via replicas for HA
- Webhook scaling with pod replicas

## Disaster Recovery

### Backup Strategy
```yaml
# Resources to backup
- Secrets in cert-manager namespace
- Certificate resources
- ClusterIssuer/Issuer resources
- ACME account private keys
```

### Recovery Process
```bash
1. Restore cert-manager namespace
2. Reapply Helm release
3. Restore Certificate resources
4. Verify issuer readiness
5. Monitor certificate renewal
```

## Upgrade Strategy

### Version Compatibility
- Backward compatible with Kubernetes 1.19+
- Provider version constraints in versions.tf

### Safe Upgrade Path
```
Current Version
    ↓
Terraform Plan Review
    ↓
Apply to Dev Environment
    ↓
Monitor 24-48 hours
    ↓
Apply to Staging Environment
    ↓
Monitor 24-48 hours
    ↓
Apply to Production Environment
    ↓
Validate all ClusterIssuers Ready
```

## Cost Analysis

### AWS Route53
- Hosted zone: $0.50/month per zone
- Query: $0.40 per 1 million queries
- Typical cost: $2-10/month per environment

### Let's Encrypt (Free)
- No direct cost
- Rate limits: 50 certificates per domain per week

### Infrastructure
- Pod resource costs: Depends on cluster management
- Storage: Minimal (K8s secret only)

## Best Practices Summary

1. **Always use Staging ACME first** for testing
2. **Store secrets securely** (not in git)
3. **Monitor certificate expiration** with alerts
4. **Use namespace-scoped issuers** for app isolation
5. **Implement RBAC policies** for issuer access
6. **Maintain separate credentials** per environment
7. **Document custom configurations** in team wiki
8. **Test disaster recovery** at least quarterly
9. **Keep cert-manager updated** with latest patches
10. **Use multiple replicas** in production

## References

- [Cert-Manager Official Documentation](https://cert-manager.io/)
- [Let's Encrypt Documentation](https://letsencrypt.org/docs/)
- [AWS Route53 Documentation](https://docs.aws.amazon.com/route53/)
- [Cloudflare API Documentation](https://api.cloudflare.com/)
- [Kubernetes Gateway API](https://gateway-api.sigs.k8s.io/)
