# Quick Start Guide

## Prerequisites

Before getting started, ensure you have:

- Terraform >= 1.0 installed
- kubectl >= 1.19 configured with cluster access
- Helm 3.x CLI (optional, Terraform handles Helm)
- An email address for ACME certificate registration

## 30-Second Setup

### 1. Simple Example (DNS01 + HTTP01 Ingress)

```bash
cd examples/simple
cat terraform.tfvars
# Edit terraform.tfvars and set acme_email

terraform init
terraform apply
```

### 2. Complex Example (Multi-issuer, Multi-provider)

```bash
cd examples/complex
cat terraform.tfvars
# Edit terraform.tfvars and set acme_email and other vars

# Create required secrets
kubectl create secret generic route53-credentials \
  --from-literal=aws-access-key-id=YOUR_KEY_ID \
  --from-literal=aws-secret-access-key=YOUR_SECRET_KEY \
  -n cert-manager

terraform init
terraform apply
```

## Verification

```bash
# Check cert-manager is running
kubectl get pods -n cert-manager

# Check ClusterIssuers are ready
kubectl get clusterissuers

# Watch certificate issuance
kubectl describe certificate <certificate-name> -n <namespace>
```

## Using Certificates

### DNS01 Challenge (Any Domain)

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: mycert
  namespace: default
spec:
  secretName: mycert-tls
  issuerRef:
    name: letsencrypt-dns01
    kind: ClusterIssuer
  dnsNames:
    - example.com
    - "*.example.com"
```

### HTTP01 Challenge (Ingress)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: myapp
  annotations:
    cert-manager.io/cluster-issuer: "letsencrypt-http01-ingress"
spec:
  ingressClassName: nginx
  tls:
    - hosts:
        - example.com
      secretName: example-tls
  rules:
    - host: example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: myapp
                port:
                  number: 80
```

### HTTP01 Challenge (Gateway API)

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: myapp
  labels:
    acme.cert-manager.io/http01: "true"
spec:
  parentRefs:
    - name: my-gateway
  hostnames:
    - example.com
  rules:
    - backendRefs:
        - name: myapp
          port: 8080
```

## Common Tasks

### Create Cert-Manager Issuer in New Namespace

```bash
# Add to terraform.tfvars namespace_dns01_issuers
namespace_dns01_issuers = [
  {
    name           = "my-app-issuer"
    namespace      = "my-app"
    provider       = "route53"
    route53_region = "us-east-1"
    secret_name    = "route53-credentials"
    dns_names      = ["*.myapp.example.com"]
  }
]

terraform apply
```

### Switch from Staging to Production

```bash
# In terraform.tfvars, change:
# FROM
acme_server = "https://acme-staging-v02.api.letsencrypt.org/directory"

# TO
acme_server = "https://acme-v02.api.letsencrypt.org/directory"

terraform apply
```

### Add Gateway API Support

```bash
# In terraform.tfvars or variables, ensure:
create_http01_gateway_issuer = true

# Install Gateway API CRDs if not present
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.0.0/experimental-install.yaml

terraform apply
```

### Check Certificate Secret

```bash
# After certificate is issued
kubectl get secret <secret-name> -n <namespace> -o yaml

# View certificate details
kubectl get secret <secret-name> -n <namespace> \
  -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -text -noout
```

## Environment-Specific Configs

### Development (Using Staging)

```hcl
# terraform.dev.tfvars
acme_email  = "dev@example.com"
acme_server = "https://acme-staging-v02.api.letsencrypt.org/directory"
replicas    = 1
```

Apply with:
```bash
terraform apply -var-file="terraform.dev.tfvars"
```

### Production (High Availability)

```hcl
# terraform.prod.tfvars
acme_email  = "ops@example.com"
acme_server = "https://acme-v02.api.letsencrypt.org/directory"
replicas    = 2
http01_service_type = "LoadBalancer"
```

## Next Steps

1. **Read the main README.md** for complete documentation
2. **Review examples/** for more advanced configurations
3. **Check TROUBLESHOOTING.md** if you encounter issues
4. **Explore cert-manager official docs**: https://cert-manager.io/

## Cleanup

To remove all cert-manager resources:

```bash
cd examples/simple  # or complex

terraform destroy

# Remove secrets if created manually
kubectl delete secrets route53-credentials -n cert-manager
kubectl delete secrets cloudflare-credentials -n cert-manager
```

## Support

For issues or questions:
- Check TROUBLESHOOTING.md in this repository
- Visit [cert-manager documentation](https://cert-manager.io/)
- Open an issue in the module repository

---

**Happy certificate managing! 🎉**
