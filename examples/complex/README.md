# Complex Cert-Manager Example

This example demonstrates an advanced cert-manager setup with multiple issuers, DNS providers, and resolver types.

## Architecture

This example creates:

1. **DNS01 Issuers**:
   - Primary issuer using AWS Route53 for *.internal and private domains
   - Secondary issuer using Cloudflare for public domains

2. **HTTP01 Issuers**:
   - Ingress-based issuer for traditional Kubernetes Ingress resources
   - Gateway API-based issuer for modern Kubernetes Gateway resources

3. **Namespace-Scoped Issuers**:
   - Dedicated issuers for specific applications in their namespaces
   - Allows fine-grained control over certificate issuance

4. **Multi-Provider DNS01**:
   - Route53 for internal/private domains
   - Cloudflare for public domains
   - Different secret credentials for each provider

## Prerequisites

Before running this example, prepare the required secrets:

### Route53 Credentials

```bash
kubectl create secret generic route53-credentials \
  --from-literal=aws-access-key-id=<YOUR_AWS_KEY_ID> \
  --from-literal=aws-secret-access-key=<YOUR_AWS_SECRET_KEY> \
  -n cert-manager
```

### Cloudflare API Token

```bash
kubectl create secret generic cloudflare-credentials \
  --from-literal=api-token=<YOUR_CLOUDFLARE_API_TOKEN> \
  -n cert-manager
```

### Application Namespace Secrets

```bash
# For application 1 namespace
kubectl create secret generic route53-credentials \
  --from-literal=aws-access-key-id=<KEY> \
  --from-literal=aws-secret-access-key=<SECRET> \
  -n app-namespace-1

# For application 2 namespace
kubectl create secret generic route53-credentials \
  --from-literal=aws-access-key-id=<KEY> \
  --from-literal=aws-secret-access-key=<SECRET> \
  -n app-namespace-2
```

## Deployment Steps

1. **Update Configuration**:
   ```bash
   # Edit terraform.tfvars with your domain names and email
   nano terraform.tfvars
   ```

2. **Plan Deployment**:
   ```bash
   terraform init
   terraform plan
   ```

3. **Apply Configuration**:
   ```bash
   terraform apply
   ```

4. **Verify Installation**:
   ```bash
   # Check cert-manager pods
   kubectl get pods -n cert-manager

   # List all issuers
   kubectl get clusterissuers
   kubectl get issuers --all-namespaces

   # Check issuer status
   kubectl describe clusterissuer letsencrypt-dns01-route53
   kubectl describe clusterissuer letsencrypt-http01-ingress
   kubectl describe clusterissuer letsencrypt-http01-gateway
   ```

## Usage Examples

### Certificate with Route53 DNS01

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: internal-db-cert
  namespace: database
spec:
  secretName: internal-db-tls
  issuerRef:
    name: internal-db-issuer
    kind: Issuer
  dnsNames:
    - db.internal
    - db-replica.internal
```

### Certificate with Cloudflare DNS01

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: api-cert
  namespace: api
spec:
  secretName: api-tls
  issuerRef:
    name: api-cloudflare-issuer
    kind: Issuer
  dnsNames:
    - api.example.com
    - api-backup.example.com
```

### Ingress with HTTP01

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web-app-ingress
  namespace: web-apps
  annotations:
    cert-manager.io/cluster-issuer: "letsencrypt-http01-ingress"
spec:
  ingressClassName: nginx
  tls:
    - hosts:
        - app.example.com
      secretName: app-tls
  rules:
    - host: app.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: web-app
                port:
                  number: 3000
```

### Gateway API HTTPRoute with HTTP01

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: api-gateway-route
  namespace: api-gateway
  labels:
    acme.cert-manager.io/http01: "true"
spec:
  parentRefs:
    - name: api-gateway
      kind: Gateway
  hostnames:
    - api-new.example.com
  rules:
    - backendRefs:
        - name: api-service
          port: 8080
```

## Monitoring and Troubleshooting

### Check Certificate Status

```bash
# List certificates
kubectl get certificates --all-namespaces

# Describe certificate for details
kubectl describe certificate <name> -n <namespace>

# View certificate secret
kubectl get secret <secret-name> -n <namespace> -o yaml

# Extract and view certificate
kubectl get secret <secret-name> -n <namespace> \
  -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -text -noout
```

### Check Issuer Status

```bash
# View issuer status
kubectl get clusterissuer -o wide
kubectl get issuer -n <namespace> -o wide

# Describe issuer
kubectl describe clusterissuer <issuer-name>
kubectl describe issuer <issuer-name> -n <namespace>

# Check ACME account
kubectl get secret <issuer-name>-private-key -n cert-manager -o yaml
```

### View Cert-Manager Logs

```bash
# Controller logs
kubectl logs -n cert-manager -l app=cert-manager -f

# Webhook logs
kubectl logs -n cert-manager -l app=webhook -f

# CA Injector logs
kubectl logs -n cert-manager -l app=cainjector -f
```

## Configuration Details

### Multi-Namespace Issuers

This example creates namespace-scoped issuers for different applications:

1. **Internal Database Namespace**:
   - Issuer: `internal-db-issuer`
   - Type: DNS01 with Route53
   - Domains: *.internal

2. **API Namespace**:
   - Issuer: `api-cloudflare-issuer`
   - Type: DNS01 with Cloudflare
   - Domains: *.example.com (API subdomains)

3. **Web Apps Namespace**:
   - Has access to both cluster issuers
   - Can use either Route53 or Cloudflare

## Cost Considerations

- **Let's Encrypt**: Free, rate limits apply (50 certificates per domain per week)
- **Route53**: Charges apply for hosted zones and queries
- **Cloudflare**: Free tier available, check API limits
- **Gateway API**: Varies by provider (some charge for load balancers)

## Security Best Practices

1. **Least Privilege**: Use IAM policies limiting Route53 access to specific zones
2. **Secret Management**: 
   - Use encrypted secrets in etcd
   - Consider external secrets operator for production
   - Rotate credentials periodically
3. **RBAC**: Limit cert-manager service account permissions
4. **Network Policies**: Restrict egress to ACME servers (acme-v02.api.letsencrypt.org)
5. **Monitoring**: Alert on certificate expiration and issuance failures

## Cleanup

```bash
terraform destroy

# Remove secrets if needed
kubectl delete secret route53-credentials -n cert-manager
kubectl delete secret cloudflare-credentials -n cert-manager
```

## Advanced Patterns

See the `advanced-patterns/` directory for additional examples:
- External Secrets Operator integration
- Cert-manager with Vault
- Private CA integration
- Automated certificate rotation policies
