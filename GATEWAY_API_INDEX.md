# Gateway API & Cert-Manager Integration Guide Index

## Overview

This directory contains guidance for managing TLS certificates in Kubernetes Gateway API using cert-manager, with a focus on namespace-scoped certificate architecture.

---

## 📚 Documentation Organization

### For Gateway API Integration Questions


| Document | Purpose | Length | Best For |
|----------|---------|--------|----------|
| **GATEWAY_API_SOLUTION.md** | Solution + architecture | Getting started, understanding the pattern |
| **GATEWAY_API_PATTERN.md** | Deep dive into the pattern | Understanding architectural details |
| **GATEWAY_API_IMPLEMENTATION.md** | Step-by-step implementation | Implementing the solution |

### Quick Navigation

```
Your Question
    │
    ├─ "What's the solution?"
    │  └─→ GATEWAY_API_SOLUTION.md (Section: "Problem")
    │
    ├─ "How does it work?"
    │  └─→ GATEWAY_API_PATTERN.md (Section: "Recommended Solution")
    │
    ├─ "Show me the YAML"
    │  └─→ examples/gateway-api/gateway-resource.yaml
    │
    ├─ "How do I implement it?"
    │  └─→ GATEWAY_API_IMPLEMENTATION.md (Section: "Phase 1-4")
    │
    ├─ "Can I use Terraform?"
    │  └─→ GATEWAY_API_IMPLEMENTATION.md (Section: "Phase 4: Scale")
    │  └─→ examples/gateway-api/main.tf
    │
    └─ "It's not working!"
       └─→ TROUBLESHOOTING.md
       └─→ GATEWAY_API_PATTERN.md (Section: "Troubleshooting")
```

---

## 📋 Document Summary

### GATEWAY_API_SOLUTION.md
**What**: Solution for the problem  
**Contents**:
- Solution
- The complete picture (architecture + flow)
- How this works
- Comparison of approaches
- Implementation steps
- Key takeaways

**Use this for**:
- Executive summary
- Getting the big picture
- Deciding on an approach
- Quick reference

---

### GATEWAY_API_PATTERN.md
**What**: Architectural deep dive with examples  
**Contents**:
- The challenge (3 limitations)
- The solution (namespace-scoped pattern)
- Complete example YAML
- HTTP01 validation flow
- Alternative approaches (ReferenceGrant, wildcard, ListenerSet)
- Terraform module enhancement
- Best practices
- Security considerations
- Verification & troubleshooting

**Use this for**:
- Understanding the pattern in depth
- Learning architectural concepts
- Reviewing complete examples
- Troubleshooting specific issues
- Designing for your use case

---

### GATEWAY_API_IMPLEMENTATION.md
**What**: Structured implementation guide  
**Contents**:
- Executive summary
- Problem statement (3 limitations + solutions)
- Phase 1: Preparation
- Phase 2: Single application setup
- Phase 3: Verification
- Phase 4: Scaling to multiple applications
- Terraform module enhancement
- Monitoring & maintenance
- Troubleshooting quick reference
- Best practices & comparison matrix
- Summary

**Use this for**:
- Step-by-step implementation
- Following a structured approach
- Terraform configuration details
- Production deployment planning
- Maintenance & monitoring setup

---

### examples/gateway-api/ Directory
**What**: Working code examples  

**Files**:
- **gateway-resource.yaml**: Complete YAML manifest
  - Full working example
  - Namespace + Issuer + Certificate
  - Gateway + HTTPRoute
  - Ready to `kubectl apply`

- **README.md**: Example-specific guide
  - Prerequisites
  - Deployment steps
  - Monitoring commands
  - Common issues
  - Advanced topics

- **main.tf** (optional): Terraform implementation
  - Creates all resources via Terraform
  - for_each patterns for scaling
  - Complete configuration management

**Use this for**:
- Fast testing
- Copy-paste starting point
- Learning by example
- Production deployment baseline

---

## 🎯 Common Scenarios

### Scenario 1: "I just want it to work"

1. Read: **GATEWAY_API_SOLUTION.md**
2. Deploy: **examples/gateway-api/gateway-resource.yaml**
3. Verify: Follow commands in **examples/gateway-api/README.md**

**Total time**: 30 minutes to working setup

---

### Scenario 2: "I need to understand the architecture"

1. Read: **GATEWAY_API_SOLUTION.md**
2. Read: **GATEWAY_API_PATTERN.md**
3. Study: **examples/gateway-api/gateway-resource.yaml**
4. Implement: Start with single app from **GATEWAY_API_IMPLEMENTATION.md** Phase 2

---

### Scenario 3: "I need to scale to multiple teams/apps"

1. Review: **GATEWAY_API_IMPLEMENTATION.md** Phase 4
2. Setup: Module enhancement code
3. Configure: terraform.tfvars with all applications
4. Deploy: Terraform for all namespaces

---

### Scenario 4: "I'm having issues"

1. Check: **TROUBLESHOOTING.md** (general issues)
2. Check: **GATEWAY_API_PATTERN.md** "Troubleshooting" section
3. Check: **GATEWAY_API_IMPLEMENTATION.md** "Troubleshooting Quick Reference"
4. Debug: Follow monitoring commands to identify root cause

---

## 🔄 Architecture at a Glance

```
┌─────────────────────────────────────────┐
│   Application Namespace (e.g., web-apps)│
├─────────────────────────────────────────┤
│                                         │
│  ┌──────────────────────────────────┐   │
│  │ Issuer (HTTP01, namespace-scoped)│   │
│  └──────────────────┬───────────────┘   │
│                     │                   │
│                     ▼                   │
│  ┌──────────────────────────────────┐   │
│  │ Certificate (web-app-cert)       │   │
│  │ ├─ secretName: web-app-tls       │   │
│  │ ├─ dnsNames: [example.com, ...]  │   │
│  │ └─ issuerRef: issuer above       │   │
│  └──────────────────┬───────────────┘   │
│                     │                   │
│                     ▼                   │
│  ┌──────────────────────────────────┐   │
│  │ Secret (auto-created by cert-mgr)│   │
│  │ ├─ tls.crt                       │   │
│  │ ├─ tls.key                       │   │
│  │ └─ ca.crt                        │   │
│  └──────────────────┬───────────────┘   │
│                     │                   │
│                References               │
│                     │                   │
│  ┌──────────────────┴───────────────┐   │
│  │ Gateway                          │   │
│  │ ├─ listener[https]:              │   │
│  │ │  └─ certificateRef: Secret     │   │
│  │ └─ listener[http]: (port 80)     │   │
│  └────────────┬─────────────────────┘   │
│               │                         │
│  ┌────────────▼──────────────────────┐  │
│  │ HTTPRoute (web-app-route)         │  │
│  │ ├─ labels:                        │  │
│  │ │  ├─ acme.cert-manager.io/http01 │  │
│  │ │  └─ gateway.networking.k8s.io/..│  │
│  │ ├─ parentRefs: [Gateway]          │  │
│  │ └─ rules: [backend service]       │  │
│  └─────────────────────────────────-─┘  │
│                                         │
└─────────────────────────────────────────┘
        │                        │
        │ HTTP01 Validation      │ HTTPS Traffic
        │ (port 80)              │ (port 443)
        │                        │
    Let's Encrypt            Clients
```

---

## 🔗 Related Documentation

Within this module:
- **README.md** - Main module documentation
- **ARCHITECTURE.md** - Overall module architecture
- **TROUBLESHOOTING.md** - General troubleshooting
- **QUICKSTART.md** - Basic module setup
- **examples/simple/** - Simple cert-manager example
- **examples/complex/** - Complex multi-issuer example

External:
- [Cert-Manager Docs](https://cert-manager.io/)
- [Kubernetes Gateway API](https://gateway-api.sigs.k8s.io/)
- [HTTP01 Challenge - RFC 8555](https://datatracker.ietf.org/doc/html/rfc8555#section-8.3)

---

## 📞 Quick Reference

### Commands Cheat Sheet

```bash
# Check Issuer status
kubectl get issuer -n <app-namespace>
kubectl describe issuer <issuer-name> -n <app-namespace>

# Monitor Certificate issuance
kubectl get certificate -n <app-namespace> -w
kubectl describe certificate <cert-name> -n <app-namespace>

# Watch challenges
kubectl get challenges -n <app-namespace>
kubectl describe challenge <challenge-name> -n <app-namespace>

# Verify secret
kubectl get secret <secret-name> -n <app-namespace>
kubectl get secret <secret-name> -n <app-namespace> -o yaml

# View cert details
kubectl get secret <secret-name> -n <app-namespace> \
  -o jsonpath='{.data.tls\.crt}' | base64 -d | \
  openssl x509 -text -noout

# Check Gateway
kubectl get gateway -n <app-namespace>
kubectl describe gateway <gateway-name> -n <app-namespace>

# Check HTTPRoute
kubectl get httproute -n <app-namespace>
kubectl describe httproute <route-name> -n <app-namespace>

# Monitor logs
kubectl logs -n cert-manager -l app=cert-manager -f
kubectl logs -n cert-manager -l app=webhook -f

# Test HTTPS
curl -v https://<your-domain>
```

---

## ❓ FAQ

**Q: Do I need to modify cert-manager code?**
A: No. The pattern works with stock cert-manager using only configuration.

**Q: Can I use wildcard certificates instead?**
A: Yes, but namespace-scoped pattern is better for multi-team environments.

**Q: What if I only have one application?**
A: Start with simple example, pattern still applies.

**Q: Can I use DNS01 instead of HTTP01?**
A: Yes, create a DNS01 Issuer instead of HTTP01 in your namespace.

**Q: Do I need to understand ListenerSet?**
A: No, use this pattern now. ListenerSet is future enhancement.

**Q: Can Terraform manage all of this?**
A: Yes, see GATEWAY_API_IMPLEMENTATION.md Phase 4 & examples/gateway-api/main.tf

**Q: What about ReferenceGrant?**
A: You don't need it with namespace-scoped pattern.

**Q: Is this production-ready?**
A: Yes, used in production environments (though still relatively new pattern).

---

## 📝 Notes

- Always test with ACME Staging first
- HTTP port 80 must be accessible to ACME servers
- Start simple, scale gradually
- Monitor certificate renewal cycles
- Keep documentation updated for your team

---

## 🎉 Summary

The namespace-scoped certificate pattern elegantly solves the cert-manager + Gateway API integration challenge by:

1. Creating certificates in application namespaces
2. Using HTTPRoute labels for ACME HTTP01 validation
3. Leveraging automatic secret generation
4. Avoiding ReferenceGrant complexity

This approach is:
- ✅ Simple to understand
- ✅ Easy to implement
- ✅ Terraform-manageable
- ✅ Scales to multiple teams
- ✅ Follows Kubernetes conventions
---

