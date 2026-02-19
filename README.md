# Cert-Manager Terraform Module

This Terraform module provisions [cert-manager](https://cert-manager.io/) on a Kubernetes cluster using the official Helm chart. It enables automated TLS certificate management with support for multiple ACME challenge solvers including DNS01 and HTTP01, supporting both traditional Ingress and modern Gateway API patterns.

## Features

- **Helm Chart Installation**: Automated deployment of cert-manager via Helm
- **DNS01 Solver**: Support for multiple DNS providers (Route53, Cloudflare)
- **HTTP01 Solver**: Support for both Ingress and Gateway API challenge resolution
- **ClusterIssuers**: Create cluster-wide ACME issuers for certificate provisioning
- **Namespace Issuers**: Optional creation of namespace-scoped issuers
- **CRD Management**: Automatic installation and management of cert-manager CRDs
- **Flexible Configuration**: Highly customizable for different use cases

## Prerequisites

- Kubernetes cluster (v1.19+)
- Helm 3.x
- Terraform 1.6+
- kubectl access to the cluster

## Module Structure

```
.
├── main.tf                   # Main Terraform configuration
├── variables.tf              # Input variables
├── outputs.tf                # Output values
├── versions.tf               # Provider configuration
├── helm-values.yaml          # Helm values template
├── README.md                 # This file
└── examples/
    ├── simple/              # Basic cert-manager setup
    └── complex/             # Advanced multi-issuer setup
```

## Usage

### Basic Usage

```hcl
module "cert_manager" {
  source = "./cert-manager"

  # Required
  acme_email = "admin@example.com"

  # Optional - defaults provided
  namespace = "cert-manager"
  chart_version = "v1.19.3"
}
```

## Input Variables

### Helm Release Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `release_name` | string | `cert-manager` | Helm release name |
| `helm_repository` | string | `https://charts.jetstack.io` | Helm chart repository |
| `helm_chart` | string | `cert-manager` | Helm chart name |
| `chart_version` | string | `v1.19.3` | Helm chart version |
| `namespace` | string | `cert-manager` | Kubernetes namespace |
| `create_namespace` | bool | `true` | Create namespace if missing |
| `replicas` | number | `1` | Number of cert-manager replicas |
| `cert_manager_image_tag` | string | `v1.19.3` | Docker image tag |
| `install_crds` | bool | `true` | Install CRD resources |
| `service_account_name` | string | `cert-manager` | Service account name |

### ACME Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `acme_server` | string | Let's Encrypt Production | ACME server endpoint |
| `acme_email` | string | - | ACME account email (required) |

### DNS01 Solver Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `create_dns01_issuer` | bool | `true` | Create DNS01 ClusterIssuer |
| `dns01_issuer_name` | string | `letsencrypt-dns01` | Issuer name |
| `dns01_provider` | string | `route53` | DNS provider (`route53` or `cloudflare`) |
| `dns01_route53_region` | string | `us-east-1` | AWS region for Route53 |
| `dns01_route53_secret_name` | string | `route53-credentials` | Secret with AWS credentials |
| `dns01_cloudflare_email` | string | - | Cloudflare email |
| `dns01_cloudflare_secret_name` | string | `cloudflare-credentials` | Secret with Cloudflare token |
| `dns01_solver_dns_names` | list(string) | `["*.example.com"]` | DNS names to solve with DNS01 |

### HTTP01 Ingress Solver Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `create_http01_ingress_issuer` | bool | `true` | Create HTTP01 Ingress ClusterIssuer |
| `http01_ingress_issuer_name` | string | `letsencrypt-http01-ingress` | Issuer name |
| `http01_ingress_class` | string | `nginx` | Ingress class for challenge |
| `http01_service_type` | string | `ClusterIP` | Service type for challenges |
| `http01_ingress_selector_labels` | map(string) | - | Labels for ingress selection |

### HTTP01 Gateway API Solver Configuration

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `create_http01_gateway_issuer` | bool | `false` | Create HTTP01 Gateway API ClusterIssuer |
| `http01_gateway_issuer_name` | string | `letsencrypt-http01-gateway` | Issuer name |
| `http01_gateway_labels` | map(string) | - | Labels for HTTPRoute selection |
| `http01_gateway_selector_labels` | map(string) | - | Selector labels for Gateway API |

### Namespace-Scoped Issuers

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `create_namespace_issuers` | bool | `false` | Create namespace-scoped issuers |
| `namespace_dns01_issuers` | list(object) | `[]` | List of namespace DNS01 issuers |
| `namespace_http01_issuers` | list(object) | `[]` | List of namespace HTTP01 issuers |

## Outputs

| Output | Description |
|--------|-------------|
| `helm_release_id` | Release ID of the Helm chart |
| `helm_release_status` | Status of the Helm release |
| `helm_release_version` | Version of installed Helm chart |
| `namespace_name` | Kubernetes namespace name |
| `dns01_cluster_issuer_name` | DNS01 ClusterIssuer name |
| `http01_ingress_cluster_issuer_name` | HTTP01 Ingress ClusterIssuer name |
| `http01_gateway_cluster_issuer_name` | HTTP01 Gateway ClusterIssuer name |
| `namespace_dns01_issuers` | Names of namespace DNS01 issuers |
| `namespace_http01_issuers` | Names of namespace HTTP01 issuers |
| `cert_manager_service_account` | Service account name |
| `acme_server` | ACME server endpoint |

## Provider Requirements

This module requires the following Terraform providers:

- **helm** >= 3.1.1
- **kubernetes** >= 3.0.1

Configure these providers in your root module:

```hcl
provider "helm" {
  kubernetes {
    config_path = "~/.kube/config"
  }
}

provider "kubernetes" {
  config_path = "~/.kube/config"
}
```

## DNS Provider Setup

### AWS Route53

To use Route53 as DNS provider, create a Kubernetes secret with AWS credentials:

```bash
kubectl create secret generic route53-credentials \
  --from-literal=aws-access-key-id=<YOUR_KEY_ID> \
  --from-literal=aws-secret-access-key=<YOUR_SECRET_KEY> \
  -n cert-manager
```

### Cloudflare

To use Cloudflare as DNS provider, create a Kubernetes secret with API token:

```bash
kubectl create secret generic cloudflare-credentials \
  --from-literal=api-token=<YOUR_API_TOKEN> \
  -n cert-manager
```

## Certificate Examples

### Using DNS01 ClusterIssuer

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: example-com-cert
  namespace: default
spec:
  secretName: example-com-tls
  issuerRef:
    name: letsencrypt-dns01
    kind: ClusterIssuer
  dnsNames:
    - example.com
    - www.example.com
```

### Using HTTP01 Ingress ClusterIssuer

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: example-ingress
  namespace: default
  annotations:
    cert-manager.io/cluster-issuer: "letsencrypt-http01-ingress"
spec:
  ingressClassName: nginx
  tls:
    - hosts:
        - example.com
      secretName: example-com-tls
  rules:
    - host: example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: my-service
                port:
                  number: 80
```

### Using HTTP01 Gateway API ClusterIssuer

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: example-httproute
  namespace: default
  labels:
    acme.cert-manager.io/http01: "true"
spec:
  parentRefs:
    - name: example-gateway
  hostnames:
    - example.com
  rules:
    - backendRefs:
        - name: my-service
          port: 80
```

## Staging vs Production

For testing, use Let's Encrypt Staging server:

```hcl
module "cert_manager" {
  source = "./cert-manager"
  
  acme_email = "admin@example.com"
  acme_server = "https://acme-staging-v02.api.letsencrypt.org/directory"
}
```

## Examples

See the `examples/` directory for:

- **simple/**: Basic setup with DNS01 and HTTP01 Ingress issuers
- **complex/**: Advanced configuration with multiple issuers and providers

## Troubleshooting

### Check Installation

```bash
kubectl get pods -n cert-manager
kubectl get clusterissuers
kubectl describe clusterissuer letsencrypt-dns01
```

### View Logs

```bash
kubectl logs -n cert-manager -l app=cert-manager -f
kubectl logs -n cert-manager -l app=cert-manager-webhook -f
```

### Certificate Status

```bash
kubectl describe certificate <name> -n <namespace>
kubectl get secret <secret-name> -n <namespace> -o yaml
```

## Security Considerations

1. **Sensitive Data**: Ensure AWS and Cloudflare credentials are stored securely in Kubernetes secrets
2. **RBAC**: Cert-manager service account has cluster-wide permissions; ensure proper RBAC policies
3. **Network**: Cert-manager needs outbound HTTPS access to ACME servers
4. **Email**: Use a valid email for ACME account recovery
5. **Staging**: Always test with Let's Encrypt Staging before moving to Production

## Best Practices

1. **Start with Staging**: Test with `acme_server` pointing to staging environment
2. **Separate Issuers**: Create different issuers for different domains if needed
3. **Monitoring**: Set up alerts for certificate expiration
4. **Rate Limits**: Be aware of Let's Encrypt rate limits
5. **DNS Propagation**: Ensure DNS propagation time for DNS01 challenges
6. **Certificate Duration**: Default is 90 days; configure renewal properly

## License

This Terraform module is provided as-is for use with cert-manager on Kubernetes.

## Support

For issues related to:
- **cert-manager**: [cert-manager documentation](https://cert-manager.io/)
- **Terraform**: [Terraform documentation](https://www.terraform.io/)
- **Kubernetes**: [Kubernetes documentation](https://kubernetes.io/)

## Version History

- **v1.0.0**: Initial release with DNS01, HTTP01 (Ingress & Gateway API) support
