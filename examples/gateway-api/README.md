# Gateway API Example - Application Namespace Certificates

This example demonstrates the recommended pattern for managing certificates in application namespaces with Kubernetes Gateway API.

## Architecture

```
Cert-Manager Namespace
└── ClusterIssuers (optional, for cross-namespace)

Gateway System Namespace (e.g., envoy-gateway-system, istio-ingress)
└── Gateway (references TLS secrets from application namespaces)

Application Namespaces (e.g., web-apps, api-services)
├── Issuer (Namespace-scoped HTTP01 or DNS01)
├── Certificate (triggered by HTTPRoute labels)
├── Secret (tls.crt, tls.key, ca.crt)
├── HTTPRoute (with acme.cert-manager.io/http01=true label, references Gateway in system ns)
└── ReferenceGrant (allows Gateway system namespace to reference HTTPRoute and Secret)
```

## Files in This Example

- `gateway-namespace-issuer.yaml` - Namespace-scoped HTTP01 issuer
- `gateway-certificate.yaml` - Certificate resource
- `gateway-resource.yaml` - Gateway + HTTPRoute resources
- `gateway-reference-implementation.tf` - Complete Terraform implementation (optional)

## Prerequisites

1. Gateway API CRDs installed
2. Gateway controller running (Istio, Envoy, or other)
3. Cert-manager installed via parent module
4. HTTP port 80 accessible from ACME servers

## Deployment Steps

### 1. Basic Setup (Manual)

Create the namespace:
```bash
kubectl create namespace web-apps
```

### 2. Create Issuer (via Terraform or directly)

Apply the issuer YAML:
```bash
kubectl apply -f gateway-namespace-issuer.yaml
```

Or via Terraform (see outputs).

### 3. Create Certificate

Apply the certificate YAML:
```bash
kubectl apply -f gateway-certificate.yaml
```

Watch certificate issuance:
```bash
kubectl get certificate -n web-apps -w
```

### 4. Create Gateway & HTTPRoute

Apply the Gateway and HTTPRoute:
```bash
kubectl apply -f gateway-resource.yaml
```

Verify resources:
```bash
kubectl get gateway,httproute -n web-apps
```

### 5. Verify Certificate

```bash
# Wait for certificate to be ready
kubectl get certificate web-app-cert -n web-apps

# Check generated secret
kubectl get secret web-app-tls -n web-apps

# View cert details
kubectl get secret web-app-tls -n web-apps -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -text -noout
```

## Using Terraform

To manage certificates via Terraform, use the configuration in this directory:

```bash
# Plan
terraform plan

# Apply
terraform apply
```

This creates:
- Application namespaces
- Namespace-scoped HTTP01 issuers
- Certificate resources
- Example Gateway and HTTPRoute manifests

## How HTTP01 Validation Works

1. **Certificate Creation**
   ```bash
   kubectl apply -f gateway-certificate.yaml
   ```

2. **Cert-Manager Detects Challenge**
   - Finds Certificate resource
   - Initiates ACME HTTP01 challenge
   - Looks for HTTPRoute with label `acme.cert-manager.io/http01=true`

3. **HTTPRoute Validation**
   - HTTPRoute in same namespace matches label
   - Cert-manager creates temporary response handler
   - ACME server validates: `GET http://example.com/.well-known/acme-challenge/TOKEN`
   - Gateway forwards request → HTTPRoute → challenge responder

4. **Certificate Issued**
   - ACME server validates domain ownership
   - Certificate issued by Let's Encrypt
   - Cert-manager creates/updates TLS Secret
   - Gateway immediately uses new certificate

## Key Labels and Annotations

### HTTPRoute Labels (Required for HTTP01)

```yaml
metadata:
  labels:
    acme.cert-manager.io/http01: "true"  # Enables HTTP01 validation
    gateway.networking.k8s.io/gateway-name: web-gateway  # Links to gateway
```

### Certificate Labels (Best Practice)

```yaml
metadata:
  labels:
    app.kubernetes.io/managed-by: terraform
    gateway.networking.k8s.io/certificate: "true"
```

### Issuer Labels

```yaml
metadata:
  labels:
    app.kubernetes.io/managed-by: terraform
```

## Monitoring

### Check Certificate Status

```bash
# List all certificates
kubectl get certificates -n web-apps

# Detailed status
kubectl describe certificate web-app-cert -n web-apps

# Watch issuance
kubectl get certificate -n web-apps -w
```

### Monitor ACME Challenges

```bash
# List active challenges
kubectl get challenges -n web-apps

# Check challenge status
kubectl describe challenge <challenge-name> -n web-apps

# View challenge details
kubectl get challenge <challenge-name> -n web-apps -o yaml
```

### Verify Gateway Certificate

```bash
# Check Gateway configuration
kubectl get gateway web-gateway -n web-apps -o yaml | grep -A5 certificateRef

# Verify secret exists and is valid
kubectl get secret web-app-tls -n web-apps -o yaml

# Extract and view certificate
kubectl get secret web-app-tls -n web-apps \
  -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -text -noout
```

### View Cert-Manager Logs

```bash
# Controller logs
kubectl logs -n cert-manager -l app=cert-manager -f | grep -i "web-apps\|challenge\|http01"

# Webhook logs
kubectl logs -n cert-manager -l app=webhook -f
```

## Common Issues

### Certificate Stuck in Pending

**Issue**: Certificate not issuing

**Solution**:
```bash
# 1. Verify Issuer is ready
kubectl describe issuer web-app-http01-issuer -n web-apps

# 2. Check Certificate for errors
kubectl describe certificate web-app-cert -n web-apps

# 3. Check cert-manager logs
kubectl logs -n cert-manager -l app=cert-manager | grep -i error | tail -20
```

### Challenge Fails

**Issue**: HTTP01 challenge not validating

**Solution**:
```bash
# 1. Verify HTTPRoute is in correct namespace
kubectl get httproute web-app-route -n web-apps

# 2. Check HTTPRoute has correct labels
kubectl get httproute -n web-apps --show-labels

# 3. Check Gateway is accessible
kubectl exec -it <pod-in-gateway-namespace> -- \
  curl http://example.com/.well-known/acme-challenge/test

# 4. Check cert-manager challenge solver
kubectl get challenges -n web-apps
kubectl describe challenge <challenge-name> -n web-apps
```

### Gateway Not Using Certificate

**Issue**: Gateway shows old certificate or cert error

**Solution**:
```bash
# 1. Verify secret in correct namespace
kubectl get secret web-app-tls -n web-apps

# 2. Verify secret has all required fields
kubectl get secret web-app-tls -n web-apps -o yaml

# 3. Check Gateway listener configuration
kubectl get gateway web-gateway -n web-apps -o yaml

# 4. Restart Gateway pods to force certificate reload
kubectl rollout restart deployment/<gateway-controller> -n <gateway-namespace>
```

## Advanced Topics

### Multi-Domain Certificates

```yaml
# In gateway-certificate.yaml
spec:
  dnsNames:
    - example.com
    - www.example.com
    - api.example.com
    - api.v2.example.com
```

### Wildcard Certificates

```yaml
spec:
  commonName: "*.example.com"
  dnsNames:
    - "*.example.com"
    - "example.com"
```

### Custom Renewal Windows

```yaml
spec:
  duration: 2160h    # 90 days
  renewBefore: 360h  # Renew 15 days before expiry
```

### DNS01 Instead of HTTP01

Use namespace-scoped DNS01 issuer:

```yaml
# issuerRef points to DNS01 issuer
issuerRef:
  name: internal-dns01-issuer
  kind: Issuer
```

## Clean Up

```bash
# Delete all resources
kubectl delete -f gateway-namespace-issuer.yaml
kubectl delete -f gateway-certificate.yaml
kubectl delete -f gateway-resource.yaml

# Or delete entire namespace
kubectl delete namespace web-apps
```

## Integration with Terraform

To fully manage this pattern via Terraform, see the main example configuration in `main.tf`. It demonstrates:

1. Creating application namespaces
2. Creating namespace-scoped issuers
3. Creating certificate resources
4. Generating secrets in application namespaces

## References

- [Kubernetes Gateway API](https://gateway-api.sigs.k8s.io/)
- [Cert-Manager Gateway Integration](https://cert-manager.io/)
- [HTTP01 Challenge](https://cert-manager.io/docs/challenges/http01/)
