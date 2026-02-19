# Cert-Manager Helm Chart Installation
resource "helm_release" "cert_manager" {
  name             = var.release_name
  repository       = var.helm_repository
  chart            = var.helm_chart
  namespace        = var.namespace
  create_namespace = var.create_namespace
  version          = var.chart_version

  values = [
    templatefile("${path.module}/helm-values.yaml.tpl", {
      replicas       = var.replicas
      image_tag      = var.cert_manager_image_tag
      install_crds   = var.install_crds
      service_account_name = var.service_account_name
    })
  ]

  depends_on = [kubernetes_namespace.cert_manager]

  set {
    name  = "installCRDs"
    value = var.install_crds
  }

  set {
    name  = "replicaCount"
    value = var.replicas
  }
}

# Kubernetes namespace
resource "kubernetes_namespace" "cert_manager" {
  count = var.create_namespace ? 1 : 0

  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/name"       = "cert-manager"
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

# ClusterIssuer with ACME DNS01 resolver
resource "kubernetes_manifest" "cluster_issuer_dns01" {
  count = var.create_dns01_issuer ? 1 : 0

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "ClusterIssuer"
    metadata = {
      name = var.dns01_issuer_name
      labels = {
        "app.kubernetes.io/managed-by" = "terraform"
      }
    }
    spec = {
      acme = {
        server   = var.acme_server
        email    = var.acme_email
        privateKeySecretRef = {
          name = "${var.dns01_issuer_name}-private-key"
        }
        solvers = [
          {
            dns01 = {
              route53 = var.dns01_provider == "route53" ? {
                region       = var.dns01_route53_region
                secretRef = {
                  name = var.dns01_route53_secret_name
                }
              } : null
              cloudflare = var.dns01_provider == "cloudflare" ? {
                email = var.dns01_cloudflare_email
                apiTokenSecretRef = {
                  name = var.dns01_cloudflare_secret_name
                  key  = "api-token"
                }
              } : null
            }
            selector = {
              dnsNames = var.dns01_solver_dns_names
            }
          }
        ]
      }
    }
  }

  depends_on = [helm_release.cert_manager]
}

# ClusterIssuer with ACME HTTP01 resolver (for Ingress)
resource "kubernetes_manifest" "cluster_issuer_http01_ingress" {
  count = var.create_http01_ingress_issuer ? 1 : 0

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "ClusterIssuer"
    metadata = {
      name = var.http01_ingress_issuer_name
      labels = {
        "app.kubernetes.io/managed-by" = "terraform"
      }
    }
    spec = {
      acme = {
        server   = var.acme_server
        email    = var.acme_email
        privateKeySecretRef = {
          name = "${var.http01_ingress_issuer_name}-private-key"
        }
        solvers = [
          {
            http01 = {
              ingress = {
                class = var.http01_ingress_class
                serviceType = var.http01_service_type
              }
            }
            selector = {
              matchLabels = var.http01_ingress_selector_labels
            }
          }
        ]
      }
    }
  }

  depends_on = [helm_release.cert_manager]
}

# ClusterIssuer with ACME HTTP01 resolver (for Gateway API)
resource "kubernetes_manifest" "cluster_issuer_http01_gateway" {
  count = var.create_http01_gateway_issuer ? 1 : 0

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "ClusterIssuer"
    metadata = {
      name = var.http01_gateway_issuer_name
      labels = {
        "app.kubernetes.io/managed-by" = "terraform"
      }
    }
    spec = {
      acme = {
        server   = var.acme_server
        email    = var.acme_email
        privateKeySecretRef = {
          name = "${var.http01_gateway_issuer_name}-private-key"
        }
        solvers = [
          {
            http01 = {
              gatewayHTTPRoute = {
                labels = var.http01_gateway_labels
              }
            }
            selector = {
              matchLabels = var.http01_gateway_selector_labels
            }
          }
        ]
      }
    }
  }

  depends_on = [helm_release.cert_manager]
}

# Optional: Namespace-scoped Issuer with DNS01 resolver
resource "kubernetes_manifest" "issuer_dns01" {
  for_each = var.create_namespace_issuers ? {
    for issuer in var.namespace_dns01_issuers : issuer.name => issuer
  } : {}

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Issuer"
    metadata = {
      name      = each.value.name
      namespace = each.value.namespace
      labels = {
        "app.kubernetes.io/managed-by" = "terraform"
      }
    }
    spec = {
      acme = {
        server   = var.acme_server
        email    = var.acme_email
        privateKeySecretRef = {
          name = "${each.value.name}-private-key"
        }
        solvers = [
          {
            dns01 = {
              route53 = each.value.provider == "route53" ? {
                region       = each.value.route53_region
                secretRef = {
                  name = each.value.secret_name
                }
              } : null
            }
            selector = {
              dnsNames = each.value.dns_names
            }
          }
        ]
      }
    }
  }

  depends_on = [helm_release.cert_manager]
}

# Optional: Namespace-scoped Issuer with HTTP01 resolver
resource "kubernetes_manifest" "issuer_http01" {
  for_each = var.create_namespace_issuers ? {
    for issuer in var.namespace_http01_issuers : issuer.name => issuer
  } : {}

  manifest = {
    apiVersion = "cert-manager.io/v1"
    kind       = "Issuer"
    metadata = {
      name      = each.value.name
      namespace = each.value.namespace
      labels = {
        "app.kubernetes.io/managed-by" = "terraform"
      }
    }
    spec = {
      acme = {
        server   = var.acme_server
        email    = var.acme_email
        privateKeySecretRef = {
          name = "${each.value.name}-private-key"
        }
        solvers = [
          {
            http01 = {
              ingress = {
                class = each.value.ingress_class
              }
            }
            selector = {
              matchLabels = each.value.selector_labels
            }
          }
        ]
      }
    }
  }

  depends_on = [helm_release.cert_manager]
}
