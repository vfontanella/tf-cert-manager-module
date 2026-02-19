# Gateway API Architecture - Solution Summary

## Your Question Answered

**Q: How do I generate certificates in application namespaces for Gateway API when cert-manager can't directly interact with Gateway API?**

**A: You don't need cert-manager to "understand" Gateway API. Use namespace-scoped Certificates + Issuers in each application namespace, with HTTPRoute labels to enable HTTP01 validation.**

---

## The Complete Picture

### What Happens

```
1. Create Certificate in web-apps namespace
   spec:
     secretName: web-app-tls
     issuerRef: web-app-http01-issuer (Issuer in web-apps)
     dnsNames: [example.com, www.example.com]

2. Cert-manager detects Certificate
   - Initiates ACME HTTP01 challenge
   - Looks for HTTPRoute with label: acme.cert-manager.io/http01=true

3. Finds HTTPRoute in same namespace
   - Has matching labels
   - Defined with Gateway parentRef
   - Uses app backend service

4. Create temporary challenge responder
   - Cert-manager injects into cluster
   - Routes ACME validation through HTTPRoute

5. Let's Encrypt validates
   - GET http://example.com/.well-known/acme-challenge/TOKEN
   - HTTPRoute forwards to challenge responder
   - Validation succeeds ✓

6. Certificate issued
   - Cert-manager creates Secret web-app-tls in web-apps namespace
   - Contains: tls.crt, tls.key, ca.crt

7. Gateway uses certificate
   - Listener references: certificateRef.name=web-app-tls
   - Listener references: namespace=web-apps (implicit)
   - Immediately starts serving HTTPS
```

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                    envoy-gateway-system Namespace (System)                      │
├─────────────────────────────────────────────────────────────────────────────────┤
│                                                                                 │
│  Gateway                                                                        │
│  ├─ listener[https]: certificateRef points to Secret in app namespace           │
│  │  ├─ kind: Secret                                                             │
│  │  ├─ name: web-app-tls                                                        │
│  │  └─ namespace: web-apps ◄──────────────────--┐ Cross-namespace ref           │
│  └─ listener[http]: routes for ACME validation  |                               │
│                                                 │                               │
│                                                 │                               │
└─────────────────────────────────────────────────┼───────────────────────────────┘
                                                  │
                                                  │ ReferenceGrant secures this
                                                  │
┌─────────────────────────────────────────────────┼─────────────────────────────────┐
│                                    web-apps Namespace (Application)               │
├─────────────────────────────────────────────────┼─────────────────────────────────┤
│                                                 │                                 │
│  Issuer                                         │                                 │
│  ├─ name: web-app-http01-issuer                 │                                 │
│  ├─ type: ACME HTTP01                           │                                 │
│  └─ solvers: [http01.gatewayHTTPRoute] ────┐    │                                 │
│                                            │    │                                 │
│  Certificate                               │    │                                 │
│  ├─ name: web-app-cert                     │    │                                 │
│  ├─ issuerRef: web-app-http01-issuer ◄────-┤    │                                 │
│  ├─ dnsNames: [example.com, ...]           │    │                                 │
│  └─ secretName: web-app-tls ──────┐        │    │                                 │
│                                    │       │    │                                 │
│  Secret (auto-created)             │       │    │                                 │
│  ├─ name: web-app-tls ◄────────────┤───────┤    │ Referenced from system ns
│  ├─ tls.crt: [LE cert]             │       │    │ via ReferenceGrant
│  └─ tls.key: [key]                 │       │    │                                 │
│                                    │       │    │                                 │
│  HTTPRoute                         │       │    │                                 │
│  ├─ name: web-app-route            │       │    │                                 │
│  ├─ labels:                        │       │    │                                 │
│  │  └─ acme.cert-manager.io/..=true├───────┤    │                                 │
│  ├─ parentRefs:                    │       │    │                                 │
│  │  ├─ name: web-gateway           │       │    │                                 │
│  │  └─ namespace: env-gateway-sys  │───────┴-───┤ Cross-ns reference to Gateway
│  ├─ rules: [backend: web-app-svc]  │            │                                 │
│                                    │            │                                 │
│  ReferenceGrant                    │            │                                 │
│  ├─ allows Gateway from:           │            │                                 │
│  │  └─ envoy-gateway-system        │            │                                 │
│  └─ to reference: Secret, HTTPRoute├────────────┤ Secures cross-ns references
│                                                 │                                 │
│                                                 │                                 │
└────────────────────────────────────────────────────-──────────────────────────────┘
```

---

## How this Works

### 1. Certificate Creation in Application Namespace ✓

The Certificate resource is in web-apps namespace:
```yaml
kind: Certificate
namespace: web-apps  # ← Application namespace
spec:
  secretName: web-app-tls  # Secret will be created here
  issuerRef:
    kind: Issuer  # Namespace-scoped
    name: web-app-http01-issuer
```

Result: TLS secret automatically created in web-apps namespace where Gateway can reference it.

### 2. HTTP01 Validation Without Direct Gateway API Integration ✓

Cert-manager's HTTP01 solver:
- **Doesn't need** special Gateway API code
- **Does find** HTTPRoute via label selector
- **Uses existing** HTTP endpoint for validation
- **Works with** any gateway that implements Gateway API

```yaml
kind: Issuer
spec:
  acme:
    solvers:
      - http01:
          gatewayHTTPRoute:
            labels:
              acme.cert-manager.io/http01: "true"  # ← Find HTTPRoute by label
```

### 3. Gateway Certificate Reference Works ✓

Gateway listeners reference secrets from any namespace explicitly:

```yaml
kind: Gateway
spec:
  listeners:
    - name: https
      tls:
        certificateRef:
          kind: Secret
          name: web-app-tls        # Secret name in app namespace
          namespace: web-apps      # Explicit namespace reference
```

This requires a ReferenceGrant in the app namespace to allow the Gateway in system namespace to reference the Secret.

---

## Comparison: Different Approaches

### Approach 1: Namespace-Scoped (RECOMMENDED)

```
Pro:
  ✅ Certificate in application namespace
  ✅ Secret auto-created in same namespace
  ✅ Gateway in system namespace (scales to multiple apps)
  ✅ ReferenceGrant secures cross-namespace references
  ✅ Clean isolation per app
  ✅ Terraform-easily manageable
  ✅ RBAC boundaries clear

Con:
  ❌ Multiple Issuers to manage (one per namespace)
  ❌ Multiple Certificate resources
  ❌ ReferenceGrant configuration required

Use When:
  - Multiple teams/applications
  - Strict RBAC requirements
  - Each app manages own certificates
  - Single gateway shared across applications
  - Different renewal schedules needed
```

**Terraform Code**:
```hcl
variable "applications" {
  default = {
    web-apps = { domains = ["example.com"] }
    api-services = { domains = ["api.example.com"] }
  }
}

resource "kubernetes_manifest" "issuer" {
  for_each = var.applications
  manifest = {
    # Issuer in application namespace
    namespace = each.key
    # ...
  }
}

resource "kubernetes_manifest" "certificate" {
  for_each = var.applications
  manifest = {
    # Certificate in application namespace
    namespace = each.key
    # ...
  }
}
```

### Approach 2: Wildcard Certificate

```
Pro:
  ✅ Single certificate
  ✅ Single certificate generation
  ✅ Simpler configuration

Con:
  ❌ All subdomains share certificate
  ❌ If private key exposed, all subdomains compromised
  ❌ Less flexibility in renewal timing
  ❌ Overkill for single domain

Use When:
  - Single organization domain
  - All services under same domain
  - Simple architecture

Example:
  dnsNames:
    - "*.example.com"
    - "example.com"
```

### Approach 3: ReferenceGrant (Not Recommended)

```
Pro:
  ✅ Centralized certificate management
  ✅ Single secret location

Con:
  ❌ ReferenceGrant complexity
  ❌ Cross-namespace references
  ❌ More RBAC to manage
  ❌ Harder to debug permissions

Use When:
  - Corporate-wide certificate management
  - All applications share single CA
  - Cert-manager in separate namespace (anti-pattern)
```

### Approach 4: Experimental ListenerSet (Future)

```
Status: Not yet available (in proposal phase)

Concept:
  listeners:
    - certificateRefs:
        - auto-generated  # Controller manages

Benefit:
  - Cert-manager automatically generates certs
  - No manual Certificate resources

Current: Use Namespace-Scoped approach instead
Future: May simplify when standards stabilize
```

---

## Implementation Steps (TL;DR)

### Step 1: Create Application Namespace
```bash
kubectl create namespace web-apps
```

### Step 2: Create HTTP01 Issuer in Namespace
```yaml
kind: Issuer
namespace: web-apps
spec:
  acme:
    solvers:
      - http01:
          gatewayHTTPRoute:
            labels:
              acme.cert-manager.io/http01: "true"
```

### Step 3: Create Certificate in Namespace
```yaml
kind: Certificate
namespace: web-apps
spec:
  secretName: web-app-tls
  issuerRef:
    kind: Issuer
    name: web-app-http01-issuer
  dnsNames:
    - example.com
    - www.example.com
```

### Step 4: Create Gateway (references Secret)
```yaml
kind: Gateway
namespace: web-apps
spec:
  listeners:
    - https:
        tls:
          certificateRef:
            kind: Secret
            name: web-app-tls  # Implicit same namespace
```

### Step 5: Create HTTPRoute (with ACME labels)
```yaml
kind: HTTPRoute
namespace: web-apps
metadata:
  labels:
    acme.cert-manager.io/http01: "true"  # Critical!
spec:
  parentRefs:
    - name: web-gateway
  # ... routing rules
```

### Step 6: Verify
```bash
kubectl get certificate -n web-apps                    # Ready?
kubectl get secret web-app-tls -n web-apps            # Created?
kubectl get gateway -n web-apps -o yaml | grep -A5 tls  # Using cert?
curl https://example.com                              # Works?
```

---

## Complete Working Example Files

### File Structure
```
examples/gateway-api/
├── README.md                           # Overview
├── README-terraform.md                 # Terraform approach
├── gateway-resource.yaml               # Complete YAML example
├── main.tf                             # Terraform automation (optional)
└── terraform.tfvars                    # Configuration
```

### What Each File Contains

**gateway-resource.yaml**:
- Full working example
- Namespace, Issuer, Certificate
- Gateway, HTTPRoute
- Ready to `kubectl apply`

**main.tf** (optional - Terraform automation):
- Create 1-N applications
- Manage all resources via Terraform
- for_each pattern for scaling

---

## Security Considerations

### Secret Location
- Namespace-scoped = each app owns its secret
- Better for data isolation
- Easier RBAC

### ACME Email
- Per-Issuer configuration
- Different teams can use own email
- Better audit trail

### Network Access
- Gateway must reach ACME server
- ACME server must reach Gateway on port 80
- No special requirements beyond standard HTTP

### RBAC Example
```yaml
kind: Role
namespace: web-apps
rules:
  - apiGroups: ["cert-manager.io"]
    resources: ["issuers", "certificates"]
    verbs: ["get", "list", "watch", "create", "update"]
  - apiGroups: [""]
    resources: ["secrets"]
    verbs: ["get", "list"]
  - apiGroups: ["gateway.networking.k8s.io"]
    resources: ["gateways", "httproutes"]
    verbs: ["get", "list"]
```

---

## Monitoring & Troubleshooting

### Verify Each Component

```bash
# 1. Issuer ready?
kubectl get issuer -n web-apps
kubectl describe issuer web-app-http01-issuer -n web-apps

# 2. Certificate issued?
kubectl get certificate -n web-apps
kubectl describe certificate web-app-cert -n web-apps

# 3. Secret created?
kubectl get secret web-app-tls -n web-apps

# 4. Challenge validated?
kubectl get challenges -n web-apps
kubectl describe challenge <name> -n web-apps

# 5. Gateway using certificate?
kubectl get gateway web-gateway -n web-apps
kubectl get secret web-app-tls -n web-apps -o yaml | grep tls.crt | head -1

# 6. HTTPS working?
curl -v https://example.com
```

### Common Issues

**Certificate Pending**:
```bash
kubectl describe certificate web-app-cert -n web-apps
# Check: issuer ready? status conditions?
```

**Challenge Failed**:
```bash
kubectl get challenge -n web-apps
kubectl logs -n cert-manager -l app=cert-manager | grep web-apps
# Check: HTTPRoute has correct labels? Gateway reachable?
```

**Gateway not using cert**:
```bash
kubectl describe gateway -n web-apps
# Check: certificateRef matches Secret name?
# Check: Secret has tls.crt, tls.key fields?
```

---

## Terraform Integration

### Module Extension

To make the cert-manager module fully support this:

```hcl
# Add to variables.tf
variable "gateway_api_applications" {
  type = map(object({
    domains      = list(string)
    gateway_class = string
    service_name = string
    service_port = number
  }))
  default = {}
}

# Add to main.tf
resource "kubernetes_manifest" "gateway_issuer" {
  for_each = var.gateway_api_applications
  manifest = {
    # HTTP01 Issuer per application
  }
}

resource "kubernetes_manifest" "gateway_certificate" {
  for_each = var.gateway_api_applications
  manifest = {
    # Certificate per application
  }
}
```

### Usage

```hcl
module "cert_manager" {
  source = "./cert-manager"
  
  acme_email = "admin@example.com"
  
  gateway_api_applications = {
    web-apps = {
      domains       = ["example.com", "www.example.com"]
      gateway_class = "istio"
      service_name  = "web-app-service"
      service_port  = 8080
    }
    api = {
      domains       = ["api.example.com"]
      gateway_class = "istio"
      service_name  = "api-service"
      service_port  = 5000
    }
  }
}
```

---

## Key Takeaways

1. **Architecture**: Certificate + Secret in app namespace, HTTPRoute routes traffic, Issuer validates via HTTP01
2. **No Gateway API integration needed**: Cert-manager uses existing HTTP01 + HTTPRoute labels
3. **Simplicity**: No ReferenceGrant, no complex permissions
4. **Scalability**: for_each patterns allow 1→N applications
5. **Isolation**: RBAC boundaries clear, per-app secret management
6. **Automation**: Fully Terraform-manageable

---

## Documentation References

For more details, see:
- [GATEWAY_API_PATTERN.md](GATEWAY_API_PATTERN.md) - Comprehensive architecture
- [GATEWAY_API_IMPLEMENTATION.md](GATEWAY_API_IMPLEMENTATION.md) - Step-by-step guide
- [examples/gateway-api/](examples/gateway-api/) - Working examples
- [examples/gateway-api/gateway-resource.yaml](examples/gateway-api/gateway-resource.yaml) - Complete YAML

---
