# Simple Cert-Manager Example

This example demonstrates a basic cert-manager setup with DNS01 and HTTP01 (Ingress) issuers.

## Usage

1. Update `terraform.tfvars` with your configuration:
   - Set `acme_email` to your email
   - Update DNS names if using DNS01
   - Configure DNS provider credentials

2. Initialize and apply:

```bash
terraform init
terraform plan
terraform apply
```

3. Verify installation:

```bash
kubectl get pods -n cert-manager
kubectl get clusterissuers
```

## What It Creates

- Cert-manager Helm release in `cert-manager` namespace
- DNS01 ClusterIssuer using Route53
- HTTP01 ClusterIssuer for Ingress-based challenges
- All necessary RBAC and service accounts

## Next Steps

1. Create Route53 secret (if using DNS01):
```bash
kubectl create secret generic route53-credentials \
  --from-literal=aws-access-key-id=<KEY> \
  --from-literal=aws-secret-access-key=<SECRET> \
  -n cert-manager
```

2. Create a Certificate resource:
```bash
kubectl apply -f certificate-example.yaml
```

3. Monitor certificate issuance:
```bash
kubectl describe certificate <name> -n default
```
