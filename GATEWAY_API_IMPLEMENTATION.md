# Implementing Certificates for Gateway API with Cert-Manager

## Executive Summary

The key insight is that **cert-manager doesn't need to directly interact with Gateway API** to manage its certificates. Instead:

1. **Certificate creation** happens in application namespaces (Terraform-managed)
2. **HTTP01 validation** uses HTTPRoute labels to enable challenge resolution
3. **Secret generation** automatically occurs in the same namespace as the Certificate
4. **Gateway reference** simply points to the local TLS secret

This pattern avoids architectural limitations while keeping everything manageable via Terraform.

---

## The Problem

### Limitation 1: Cert-Manager HTTP01 Solver Architecture

Cert-manager's HTTP01 solver is designed to:
- Watch `Challenge` resources
- Find appropriate `Ingress` resources (traditional)
- Create temporary ACME response handlers
- Not directly manage Gateway API resources

### Limitation 2: Gateway API Certificate Management

Gateway API's TLS configuration:
- References `Secret` resources via `certificateRef`
- Expects secrets in same namespace (without ReferenceGrant)
- Doesn't trigger automatic certificate issuance
- Doesn't have built-in Let's Encrypt integration

### Limitation 3: Isolation Requirements

Real-world scenarios need:
- Multiple applications with separate certificate lifecycle
- Application teams managing their own certificates
- RBAC boundaries per namespace
- Separate Issuers per application (for cost tracking, audit)

---

## The Solution: Namespace-Scoped Certificate Pattern

### Architecture Overview

```
┌──────────────────────────────────────────────────────┐
│              Cert-Manager Namespace                   │
│  (ClusterIssuers - optional for fallback/admin)      │
└──────────────────────────────────────────────────────┘
                         │
        ┌────────────────┼────────────────┐
        │                │                │
        ▼                ▼                ▼
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│ web-apps NS  │  │ api-services │  │ database NS  │
├──────────────┤  ├──────────────┤  ├──────────────┤
│              │  │              │  │              │
│ Issuer       │  │ Issuer       │  │ Issuer       │
│ (HTTP01)     │  │ (HTTP01)     │  │ (DNS01)      │
│              │  │              │  │              │
│ Certificate  │  │ Certificate  │  │ Certificate  │
│ (example.com)│  │ (api.ex.com) │  │ (db.internal)│
│              │  │              │  │              │
│ Secret       │  │ Secret       │  │ Secret       │
│ (tls.crt)    │  │ (tls.crt)    │  │ (tls.crt)    │
│              │  │              │  │              │
│ Gateway      │  │ Gateway      │  │ (N/A)        │
│ (uses Secret)│  │ (uses Secret)│  │              │
│              │  │              │  │              │
│ HTTPRoute    │  │ HTTPRoute    │  │              │
│ (validates)  │  │ (validates)  │  │              │
└──────────────┘  └──────────────┘  └──────────────┘
```

### How It Solves Each Limitation

#### Solution 1: HTTP01 Validation Without Direct Gateway Interaction

```
Create Certificate in web-apps namespace
    ↓
Cert-manager controller watches Certificate
    ↓
Initiates ACME HTTP01 challenge
    ↓
Query for HTTPRoute with label: acme.cert-manager.io/http01=true
    ↓
Create temporary challenge responder
    ↓
Let's Encrypt validates via Gateway → HTTPRoute → responder
    ↓
Certificate issued, Secret created in web-apps namespace
```

**Key Insight**: We don't need cert-manager to "understand" Gateway API. We just need the Gateway/HTTPRoute there for traffic routing. The HTTP01 validation piggybacks on the existing HTTPRoute infrastructure.

#### Solution 2: Secret Management at Application Scope

```
Certificate spec:
  namespace: web-apps          ← Target namespace
  secretName: web-app-tls      ← Secret name

Result:
  Secret created in: web-apps namespace
  Secret name: web-app-tls

Gateway spec:
  certificateRef:
    kind: Secret
    name: web-app-tls          ← References same namespace
    # namespace implicit (same as Gateway)
```

**Key Insight**: Kubernetes defaults to local namespace references, so no ReferenceGrant needed.

#### Solution 3: Multi-Namespace Isolation

```
Each namespace has:
  - Its own Issuer (namespace-scoped)
  - Its own Certificate(s)
  - Its own TLS Secret(s)
  - Its own RBAC/access control

RBAC Example:
  Role: allow-certificate-management
  - apiGroups: ["cert-manager.io"]
    resources: ["certificates", "issuers"]
    verbs: ["get", "list", "watch", "create", "update"]
    namespaces: ["web-apps"]  ← Isolated to namespace
```

---

## Implementation Details

### Phase 1: Preparation

#### 1.1 Verify Prerequisites

```bash
# 1. Gateway API CRDs
kubectl get crd | grep gateway.networking.k8s.io
# Should show: gatewayclasses, gateways, httproutes, etc.

# 2. Gateway controller running
kubectl get pods -n <gateway-namespace> | grep gateway
# Should show running gateway controller pods

# 3. Cert-manager installed
kubectl get pods -n cert-manager | grep cert-manager
kubectl get crd | grep cert-manager.io
```

#### 1.2 Install gateway-api CRDs (if not present)

```bash
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.0.0/standard-install.yaml
# or experimental (with ListenerSet):
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.0.0/experimental-install.yaml
```

#### 1.3 Create test domain with accessible HTTP endpoint

```bash
# Let's Encrypt must be able to access:
http://<your-domain>/.well-known/acme-challenge/...

# Start with Staging to test:
acme_server = "https://acme-staging-v02.api.letsencrypt.org/directory"
```

### Phase 2: Single Application Setup

#### 2.1 Create Namespace

```hcl
resource "kubernetes_namespace" "web_apps" {
  metadata {
    name = "web-apps"
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
      "cert-manager.io/issuer-ready"  = "true"
    }
  }
}
```

#### 2.2 Create HTTP01 Issuer in Namespace

```hcl
resource "kubernetes_manifest" "web_app_issuer" {
  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Issuer"
    metadata = {
      name      = "web-app-http01-issuer"
      namespace = "web-apps"
    }
    spec = {
      acme = {
        server = var.acme_server  # Staging first, then production
        email  = var.acme_email
        privateKeySecretRef = {
          name = "web-app-http01-issuer-private-key"
        }
        solvers = [
          {
            http01 = {
              gatewayHTTPRoute = {
                labels = {
                  "acme.cert-manager.io/http01" = "true"
                }
              }
            }
            selector = {
              matchLabels = {
                "gateway.networking.k8s.io/gateway-name" = "web-gateway"
              }
            }
          }
        ]
      }
    }
  }
}
```

#### 2.3 Create Certificate Resource

```hcl
resource "kubernetes_manifest" "web_app_cert" {
  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Certificate"
    metadata = {
      name      = "web-app-cert"
      namespace = "web-apps"
      labels = {
        "app.kubernetes.io/managed-by" = "terraform"
      }
    }
    spec = {
      secretName = "web-app-tls"
      issuerRef = {
        kind = "Issuer"
        name = "web-app-http01-issuer"
      }
      dnsNames = [
        "example.com",
        "www.example.com"
      ]
      duration    = "2160h"  # 90 days
      renewBefore = "720h"   # 30 days
    }
  }

  depends_on = [kubernetes_manifest.web_app_issuer]
}
```

#### 2.4 Create Gateway

```hcl
resource "kubernetes_manifest" "web_gateway" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "Gateway"
    metadata = {
      name      = "web-gateway"
      namespace = "web-apps"
    }
    spec = {
      gatewayClassName = var.gateway_class  # e.g., "istio", "envoy"
      listeners = [
        {
          name     = "https"
          port     = 443
          protocol = "HTTPS"
          tls = {
            mode = "Terminate"
            certificateRef = {
              group = "core"
              kind  = "Secret"
              name  = "web-app-tls"  # References secret created by Certificate
            }
          }
          allowedRoutes = {
            namespaces = {
              from = "Same"
            }
          }
        },
        {
          name     = "http"
          port     = 80
          protocol = "HTTP"
          allowedRoutes = {
            namespaces = {
              from = "Same"
            }
          }
        }
      ]
    }
  }

  depends_on = [kubernetes_manifest.web_app_cert]
}
```

#### 2.5 Create HTTPRoute

```hcl
resource "kubernetes_manifest" "web_app_route" {
  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "web-app-route"
      namespace = "web-apps"
      labels = {
        # Critical labels for ACME HTTP01 validation
        "acme.cert-manager.io/http01"                 = "true"
        "gateway.networking.k8s.io/gateway-name"      = "web-gateway"
        "app.kubernetes.io/managed-by"                = "terraform"
      }
    }
    spec = {
      parentRefs = [
        {
          name = "web-gateway"
          kind = "Gateway"
        }
      ]
      hostnames = [
        "example.com",
        "www.example.com"
      ]
      rules = [
        {
          matches = [
            {
              path = {
                type  = "PathPrefix"
                value = "/"
              }
            }
          ]
          backendRefs = [
            {
              kind = "Service"
              name = "web-app-service"
              port = 8080
            }
          ]
        }
      ]
    }
  }

  depends_on = [kubernetes_manifest.web_gateway]
}
```

### Phase 3: Verify Single Application

```bash
# 1. Check issuer status
kubectl get issuer -n web-apps
kubectl describe issuer web-app-http01-issuer -n web-apps

# 2. Check certificate status (watch for Pending → Ready)
kubectl get certificate -n web-apps -w
kubectl describe certificate web-app-cert -n web-apps

# 3. Monitor challenges during issuance
kubectl get challenges -n web-apps
kubectl describe challenge <challenge-name> -n web-apps

# 4. Verify secret was created
kubectl get secret web-app-tls -n web-apps -o yaml

# 5. Check Gateway loaded certificate
kubectl get gateway -n web-apps
kubectl describe gateway web-gateway -n web-apps

# 6. Test HTTPS endpoint
curl -v https://example.com

# 7. View certificate details
kubectl get secret web-app-tls -n web-apps \
  -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -text -noout
```

### Phase 4: Scale to Multiple Applications

Use Terraform `for_each` to replicate pattern:

```hcl
variable "applications" {
  default = {
    web-apps = {
      domains = ["example.com", "www.example.com"]
      service = "web-app-service"
      port    = 8080
    }
    api-services = {
      domains = ["api.example.com"]
      service = "api-service"
      port    = 5000
    }
  }
}

# Create namespace, issuer, certificate, gateway, route for each app
resource "kubernetes_namespace" "app" {
  for_each = var.applications
  metadata {
    name = each.key
  }
}

resource "kubernetes_manifest" "issuer" {
  for_each = var.applications
  manifest = {
    # ... issuer config for each.key namespace
  }
}

# ... repeat for certificate, gateway, route
```

---

## Terraform Module Enhancement

To make the cert-manager module fully support this pattern, add:

```hcl
variable "gateway_applications" {
  description = "Gateway API applications requiring certificates"
  type = map(object({
    domains         = list(string)
    service_name    = string
    service_port    = number
    gateway_class   = string
    issuer_email    = string
    acme_server     = optional(string)
  }))
  default = {}
}

# Create all resources per application
resource "kubernetes_namespace" "gateway_app" {
  for_each = var.gateway_applications
  metadata {
    name = each.key
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

resource "kubernetes_manifest" "gateway_issuer" {
  for_each = var.gateway_applications
  # ... HTTP01 Issuer per application
}

resource "kubernetes_manifest" "gateway_certificate" {
  for_each = var.gateway_applications
  # ... Certificate per application
}

resource "kubernetes_manifest" "gateway_resource" {
  for_each = var.gateway_applications
  # ... Gateway resource per application
}

resource "kubernetes_manifest" "gateway_route" {
  for_each = var.gateway_applications
  # ... HTTPRoute per application
}
```

Example `terraform.tfvars`:

```hcl
gateway_applications = {
  web-apps = {
    domains       = ["example.com", "www.example.com"]
    service_name  = "web-app-service"
    service_port  = 8080
    gateway_class = "istio"
    issuer_email  = "web-team@example.com"
  }
  api-services = {
    domains       = ["api.example.com"]
    service_name  = "api-service"
    service_port  = 5000
    gateway_class = "istio"
    issuer_email  = "api-team@example.com"
  }
}
```

---

## Monitoring and Maintenance

### Certificate Lifecycle Monitoring

```bash
# Watch certificate renewal cycle
kubectl get certificate <name> -n <namespace> -w

# Check renewal automation
kubectl logs -n cert-manager -l app=cert-manager | grep renew

# View upcoming expiration
kubectl get secret <secret-name> -n <namespace> \
  -o jsonpath='{.data.tls\.crt}' | base64 -d | \
  openssl x509 -noout -enddate
```

### ACME Challenge Debugging

```bash
# Monitor active challenges
watch 'kubectl get challenges --all-namespaces'

# Check specific challenge
kubectl describe challenge <name> -n <namespace>

# View challenge status details
kubectl get challenge <name> -n <namespace> -o yaml
```

### Security Monitoring

```bash
# Audit certificate access
kubectl get events -n <namespace> | grep Certificate

# Review RBAC
kubectl get role,rolebinding -n <namespace> -l cert-manager

# Check secret access logs
kubectl logs -n cert-manager -l app=cert-manager | grep "secret"
```

---

## Troubleshooting Quick Reference

| Issue | Diagnosis | Solution |
|-------|-----------|----------|
| Certificate Pending | `kubectl describe cert -n ns` | Check issuer ready, logs |
| Challenge Failed | `kubectl describe challenge -n ns` | Verify HTTPRoute reachable |
| Gateway has no cert | `kubectl get secret -n ns` | Verify Certificate is Ready |
| HTTPS not working | `curl -v https://domain` | Check Gateway listener config |
| Secret in wrong NS | Certificate created elsewhere | Verify namespace in spec |

---

## Best Practices

1. **Use Namespace Isolation**
   - One Issuer per namespace
   - One Certificate per application
   - RBAC limited to namespace scope

2. **Label Everything**
   - `app.kubernetes.io/managed-by: terraform` - Terraform management
   - `acme.cert-manager.io/http01: true` - ACME validation
   - `gateway.networking.k8s.io/gateway-name` - Gateway reference

3. **Separate Concerns**
   - Gateway SRE team manages Gateway resources
   - App team manages Certificate + HTTPRoute
   - Cert-manager handles secret generation

4. **Test Before Production**
   - Always use ACME Staging first
   - Verify HTTP01 validation works
   - Monitor first renewal cycle

5. **Automate Everything**
   - Terraform for infrastructure
   - Helm for cert-manager
   - GitOps for application resources

---

## Comparison: This Pattern vs Alternatives

| Aspect | Namespace Pattern | Wildcard | ReferenceGrant | Ingress |
|--------|------------------|----------|----------------|---------|
| Cert location | App NS | Any | Central | App NS |
| Complexity | Low | Medium | Medium | Low |
| Isolation | Good | Poor | Medium | Good |
| Authorization | Easy | Hard | Hard | Easy |
| Gateway native | Yes | No | Yes | No |
| Multi-app | Scalable | Complex | Scalable | Limited |

**Recommendation**: Use namespace-scoped pattern for:
- Multi-team environments
- Multiple applications per cluster
- Strict RBAC requirements
- Gateway API adoption

---

## Future: ListenerSet Implementation

When Kubernetes Gateway API adds `ListenerSet` support (experimental):

```yaml
listeners:
  - name: certificates
    type: ListenerSet
    certificateRefs:
      - auto-generated  # Controller manages certificates
```

Cert-manager could then:
1. Watch ListenerSet listeners
2. Generate certificates automatically
3. Update secrets in-place
4. Simplify configuration

Until then, the namespace-scoped pattern is the recommended approach.

---

## Summary

**The Pattern**:
- Create Certificate resources in application namespaces
- Create HTTP01 Issuers in application namespaces
- Use HTTPRoute labels to enable ACME validation
- Create Gateway in system namespace (e.g., envoy-gateway-system)
- Gateway references TLS secrets from app namespaces via explicit namespace field
- Use ReferenceGrant to secure cross-namespace references
- Terraform manages lifecycle

**Key Benefits**:
- ✅ No architectural limitations
- ✅ Clean namespace isolation (per-app)
- ✅ Single shared Gateway serves multiple apps
- ✅ Terraform-manageable
- ✅ Scales to multiple teams
- ✅ Compatible with existing cert-manager HTTP01 design
- ✅ Secure cross-namespace references via ReferenceGrant

**Deployment**:
- Use examples/gateway-api/ directory
- Follow phases: Prepare → Single App → Scale → Monitor
- Start with ACME Staging
- Verify each phase before proceeding

---

## References

- [Kubernetes Gateway API](https://gateway-api.sigs.k8s.io/)
- [Cert-Manager Gateway Integration](https://cert-manager.io/)
- [HTTP01 Challenge](https://cert-manager.io/docs/challenges/http01/)
- [ACME HTTP Challenge](https://datatracker.ietf.org/doc/html/rfc8555#section-8.3)
