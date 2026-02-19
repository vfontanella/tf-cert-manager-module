# Gateway API Example with Terraform

This Terraform configuration demonstrates managing Gateway API certificates in application namespaces.

## Usage

```bash
terraform init
terraform plan
terraform apply
```

## What It Creates

- Application namespaces (web-apps, api-services)
- Namespace-scoped HTTP01 issuers
- Certificate resources in each namespace
- Example Gateway and HTTPRoute manifests (as Kubernetes manifests)

## Key Patterns

1. **Namespace-scoped resources**: Each namespace has its own Issuer and Certificate
2. **Secret in application namespace**: TLS secret created where Gateway can reference it
3. **Label-based validation**: HTTPRoute labels enable HTTP01 ACME validation
4. **Terraform-managed lifecycle**: Easy to scale to multiple namespaces

## Variables

See `variables.tf` for all available options.

Key variables:
- `gateway_application_namespaces`: Namespaces requiring certificates
- `gateway_certificates`: Certificate configurations per namespace
- `gateway_configs`: Gateway + HTTPRoute configurations

## Outputs

The configuration outputs:
- Issuer names per namespace
- Certificate resource names
- Commands to verify everything works
