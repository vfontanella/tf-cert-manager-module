# Gateway API Certificate Management Pattern

This document describes the recommended architecture for managing certificates with Kubernetes Gateway API using cert-manager in application namespaces.

## The Challenge

1. **Certificate generation**: Cert-manager needs to issue certificates for domain validation
2. **Secret location**: TLS secrets must be available to Gateway resources
3. **Cross-namespace references**: Gateway in system namespace needs to reference Secrets and HTTPRoutes in app namespaces
4. **HTTP01 validation**: Cert-manager's HTTP01 solver validates via HTTPRoute labels, not direct Gateway interaction

## Recommended Solution: Namespace-Scoped Certificates with System Gateway

### Architecture

```
Envoy-Gateway-System Namespace (System/Shared)
└── Gateway
    ├── certificateRef: example-tls (with namespace: web-apps)
    └── listeners: [https, http]

Application Namespace (web-apps)
├── Issuer
│   └── solvers: [http01.gatewayHTTPRoute]
├── Certificate
│   ├── issuerRef: web-app-issuer (Namesp Issuer)
│   ├── dnsNames: [example.com]
│   └── secretName: example-tls
├── HTTPRoute
│   ├── Labels: acme.cert-manager.io/http01=true
│   ├── parentRefs: 
│   │   ├── name: Gateway
│   │   └── namespace: envoy-gateway-system
│   └── backend: web-app-service
├── TLS Secret (example-tls)
│   ├── tls.crt
│   ├── tls.key
│   └── ca.crt
└── ReferenceGrant
    ├── allows: Gateway from envoy-gateway-system
    └── to reference: HTTPRoute, Secret
```

### How It Works

1. **Certificate Resource**: Created in application namespace
   ```yaml
   kind: Certificate
   metadata:
     namespace: web-apps
   spec:
     issuerRef:
       kind: Issuer
       name: web-app-http01-issuer  # Namespace-scoped
   ```

2. **HTTP01 Challenge**: Cert-manager detects HTTPRoute with matching labels in same namespace
   ```yaml
   kind: HTTPRoute
   metadata:
     namespace: web-apps
     labels:
       acme.cert-manager.io/http01: "true"
   spec:
     parentRefs:
       - name: web-gateway
         namespace: envoy-gateway-system  # Gateway is in system namespace
   ```

3. **Secret Generation**: Certificate creates TLS secret in same namespace
   ```yaml
   kind: Secret
   metadata:
     namespace: web-apps
   type: kubernetes.io/tls
   ```

4. **ReferenceGrant**: Allows Gateway in system namespace to reference Secret and HTTPRoute
   ```yaml
   kind: ReferenceGrant
   metadata:
     namespace: web-apps
   spec:
     from:
       - group: gateway.networking.k8s.io
         kind: Gateway
         namespace: envoy-gateway-system
     to:
       - group: ""
         kind: Secret
       - group: gateway.networking.k8s.io
         kind: HTTPRoute
   ```

5. **Gateway Reference**: Gateway in system namespace references secret in app namespace
   ```yaml
   kind: Gateway
   metadata:
     namespace: envoy-gateway-system
   spec:
     listeners:
     - name: https
       port: 443
       protocol: HTTPS
       tls:
         certificateRef:
           group: core
           kind: Secret
           name: example-tls
           namespace: web-apps  # Explicit namespace reference
   ```
         certificateRef:
           group: core
           kind: Secret
           name: example-tls
   ```

## Implementation: Terraform Configuration

### 1. Update Module to Support Namespace-Scoped Certificates

Add to your Terraform root module:

```hcl
variable "namespace_certificates" {
  description = "Certificates to create in application namespaces"
  type = list(object({
    name        = string
    namespace   = string
    issuerRef   = string
    issuerKind  = optional(string, "Issuer")
    secretName  = string
    domain      = string
    dnsNames    = list(string)
    duration    = optional(string, "2160h")    # 90 days
    renewBefore = optional(string, "720h")     # 30 days
  }))
  default = []
}

resource "kubernetes_manifest" "namespace_certificate" {
  for_each = { for cert in var.namespace_certificates : cert.name => cert }

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Certificate"
    metadata = {
      name      = each.value.name
      namespace = each.value.namespace
      labels = {
        "app.kubernetes.io/managed-by" = "terraform"
        "gateway.networking.k8s.io/certificate" = "true"
      }
    }
    spec = {
      secretName = each.value.secretName
      issuerRef = {
        name = each.value.issuerRef
        kind = each.value.issuerKind
      }
      dnsNames = each.value.dnsNames
      duration = each.value.duration
      renewBefore = each.value.renewBefore
    }
  }

  depends_on = [helm_release.cert_manager]
}
```

### 2. Usage in terraform.tfvars

```hcl
namespace_certificates = [
  {
    name        = "web-app-cert"
    namespace   = "web-apps"
    issuerRef   = "web-app-http01-issuer"
    issuerKind  = "Issuer"
    secretName  = "web-app-tls"
    domain      = "example.com"
    dnsNames    = ["example.com", "www.example.com"]
    duration    = "2160h"
    renewBefore = "720h"
  },
  {
    name        = "api-cert"
    namespace   = "api-services"
    issuerRef   = "api-http01-issuer"
    issuerKind  = "Issuer"
    secretName  = "api-tls"
    domain      = "api.example.com"
    dnsNames    = ["api.example.com"]
  }
]
```

## Complete Example YAML

### 1. Gateway

```yaml
apiVersion: gateway.networking.k8s.io/v1beta1
kind: Gateway
metadata:
  name: web-gateway
  namespace: web-apps
spec:
  gatewayClassName: istio  # or your gateway class
  listeners:
    - name: https
      port: 443
      protocol: HTTPS
      tls:
        mode: Terminate
        certificateRef:
          group: core
          kind: Secret
          name: web-app-tls  # References secret in same namespace
      allowedRoutes:
        namespaces:
          from: Same
    - name: http
      port: 80
      protocol: HTTP
      allowedRoutes:
        namespaces:
          from: Same
```

### 2. HTTPRoute (for ACME validation)

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web-app-route
  namespace: web-apps
  labels:
    acme.cert-manager.io/http01: "true"  # Critical: triggers HTTP01 validation
    gateway.networking.k8s.io/gateway-name: web-gateway
spec:
  parentRefs:
    - name: web-gateway
      kind: Gateway
      port: 80  # HTTP01 uses port 80
  hostnames:
    - "example.com"
    - "www.example.com"
  rules:
    - matches:
        - path:
            type: PathPrefix
            value: /
      backendRefs:
        - name: web-app-service
          port: 8080
```

### 3. Certificate Resource

```yaml
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: web-app-cert
  namespace: web-apps
  labels:
    app.kubernetes.io/managed-by: terraform
spec:
  secretName: web-app-tls  # Secret will be created in web-apps namespace
  issuerRef:
    name: web-app-http01-issuer
    kind: Issuer  # Namespace-scoped issuer
  dnsNames:
    - example.com
    - www.example.com
  duration: 2160h    # 90 days
  renewBefore: 720h  # 30 days
```

### 4. Issuer (in application namespace)

```yaml
apiVersion: cert-manager.io/v1
kind: Issuer
metadata:
  name: web-app-http01-issuer
  namespace: web-apps
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: admin@example.com
    privateKeySecretRef:
      name: web-app-http01-issuer-private-key
    solvers:
      - http01:
          gatewayHTTPRoute:
            labels:
              acme.cert-manager.io/http01: "true"
        selector:
          matchLabels:
            gateway.networking.k8s.io/gateway-name: web-gateway
```

## HTTP01 Validation Flow

```
1. Certificate resource created
   ├─ Cert-manager detects new Certificate
   └─ Initiates ACME challenge

2. Cert-manager creates Challenge
   ├─ Looks for HTTPRoute with label: acme.cert-manager.io/http01=true
   ├─ Validates route is in same namespace
   └─ Creates temporary ACME response handler

3. ACME server validates
   ├─ Sends HTTP GET to example.com/.well-known/acme-challenge/...
   ├─ Gateway forwards to HTTPRoute
   ├─ Traffic reaches challenge responder
   └─ ACME server verifies success

4. Certificate issued
   ├─ Cert-manager creates/updates Secret (web-app-tls)
   └─ Gateway immediately uses updated certificate (hot reload)
```

## Alternative Approaches

### Option 1: ReferenceGrant (Cross-namespace)

If you want certificates in a different namespace:

```yaml
apiVersion: gateway.networking.k8s.io/v1beta1
kind: ReferenceGrant
metadata:
  name: cert-manager-to-gateway
  namespace: cert-manager  # Secret namespace
spec:
  from:
    - group: gateway.networking.k8s.io
      kind: Gateway
      namespace: web-apps
  to:
    - group: core
      kind: Secret
```

Then Gateway can reference:
```yaml
certificateRef:
  group: core
  kind: Secret
  name: web-app-tls
  namespace: cert-manager  # Cross-namespace reference
```

### Option 2: Wildcard Certificate (Simplified)

For multiple hostnames under same domain:

```yaml
kind: Certificate
spec:
  commonName: "*.example.com"
  dnsNames:
    - "*.example.com"
    - "example.com"
```

Single certificate covers all subdomains.

### Option 3: Experimental ListenerSet (Future)

When available, Gateway API will support:

```yaml
listeners:
  - name: https
    protocol: HTTPS
    tls:
      certificateRefs:
        - name: auto-generated  # Managed by controller
```

Cert-manager controller would automatically generate certificates based on HTTPRoute hostnames.

## Terraform Module Enhancement

To support this pattern, we need to extend the cert-manager module:

```hcl
# In main.tf, add:

variable "certificate_config" {
  description = "Configuration for namespace-scoped certificates"
  type = object({
    create              = bool
    namespace_issuer_mapping = map(object({
      issuer_name = string
      issuer_kind = optional(string, "Issuer")
    }))
  })
  default = {
    create                   = true
    namespace_issuer_mapping = {}
  }
}

# Example tfvars:
# certificate_config = {
#   create = true
#   namespace_issuer_mapping = {
#     "web-apps" = {
#       issuer_name = "web-app-http01-issuer"
#       issuer_kind = "Issuer"
#     }
#   }
# }
```

## Best Practices

1. **Use namespace-scoped HTTP01 Issuers**
   - One issuer per namespace
   - Isolated certificate management
   - RBAC-friendly

2. **Label HTTPRoute appropriately**
   - `acme.cert-manager.io/http01: "true"` - Enables HTTP01 validation
   - `gateway.networking.k8s.io/gateway-name: <gateway-name>` - Links to gateway

3. **Keep Gateway in system namespace, Certificates in app namespace**
   - Gateway in shared system namespace (e.g., envoy-gateway-system)
   - Certificates/Secrets in application namespace (ownership clarity)
   - ReferenceGrant secures cross-namespace references
   - Scales to multiple applications per Gateway

4. **Use Certificate resources, not Annotations**
   - Explicit resource declaration
   - Terraform-manageable
   - Better visibility

5. **Monitor certificate status**
   ```bash
   kubectl get certificates -n web-apps
   kubectl describe certificate web-app-cert -n web-apps
   kubectl get secret web-app-tls -n web-apps -o yaml
   kubectl get referencegrant -n web-apps
   ```

## Verification

After applying everything:

```bash
# Check certificate is ready
kubectl get certificate web-app-cert -n web-apps
kubectl describe certificate web-app-cert -n web-apps

# Verify secret exists
kubectl get secret web-app-tls -n web-apps

# Check Gateway is using certificate
kubectl get gateway web-gateway -n web-apps -o yaml | grep -A5 certificateRef

# Monitor challenge
kubectl get challenges -n web-apps
kubectl describe challenge <challenge-name> -n web-apps

# View cert details
kubectl get secret web-app-tls -n web-apps -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -text -noout
```

## Troubleshooting

### Certificate stuck in Pending
```bash
# Check issuer is ready
kubectl get issuer web-app-http01-issuer -n web-apps
kubectl describe issuer web-app-http01-issuer -n web-apps

# Check HTTPRoute has correct labels
kubectl get httproute -n web-apps --show-labels
```

### Challenge fails
```bash
# Verify Gateway can reach ACME response
kubectl logs -n cert-manager -l app=cert-manager | grep challenge

# Test HTTP access manually
curl -v http://example.com/.well-known/acme-challenge/test

# Check HTTPRoute matches
kubectl get httproute -n web-apps
kubectl describe httproute web-app-route -n web-apps
```

### Gateway not using certificate
```bash
# Verify secret exists in correct namespace
kubectl get secret web-app-tls -n web-apps

# Check Gateway listener configuration
kubectl get gateway web-gateway -n web-apps -o yaml

# Verify Gateway controller logs
# (controller-specific - check your implementation)
```

## Security Considerations

1. **RBAC**: Limit service accounts that can create/manage Certificates
2. **NetworkPolicies**: Ensure cert-manager pods can reach ACME servers
3. **Secrets**: TLS secrets are sensitive - use RBAC to limit access
4. **Audit**: Enable Kubernetes audit logging for certificate changes
5. **ReferenceGrants**: If using cross-namespace, grant only required access

## Summary

The recommended pattern:
- ✅ Certificate resources in **application namespace**
- ✅ Namespace-scoped HTTP01 Issuers in **application namespace**
- ✅ Gateway resources in **application namespace**
- ✅ HTTPRoute with ACME labels in **application namespace**
- ✅ TLS Secret auto-generated in **application namespace**
- ✅ Gateway `certificateRef` points to **local Secret**

This provides:
- Isolation per application
- Simple secret references (no ReferenceGrant)
- Clear ownership and RBAC boundaries
- Terraform-manageable certificates
- Automatic renewal with zero-downtime
