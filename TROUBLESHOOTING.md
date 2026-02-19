# Troubleshooting Guide

## Common Issues and Solutions

### 1. Helm Release CrashLoop

**Problem**: Cert-manager pods keep crashing

**Solution**:
```bash
# Check logs
kubectl logs -n cert-manager -l app=cert-manager -f

# Check if CRDs are installed
kubectl get crd | grep cert-manager

# Reinstall with CRDs
terraform apply -var="install_crds=true" -refresh=true
```

### 2. ClusterIssuer Not Ready

**Problem**: `kubectl get clusterissuers` shows `READY: False`

**Solution**:
```bash
# Check issuer status
kubectl describe clusterissuer letsencrypt-dns01-route53

# Check for ACME account errors
kubectl get secret -n cert-manager | grep issuer

# Verify ACME server connectivity
curl https://acme-v02.api.letsencrypt.org/directory

# Check cert-manager controller logs
kubectl logs -n cert-manager -l app=cert-manager --tail=50
```

### 3. Certificate Stuck in Pending

**Problem**: Certificate remains in Pending state

**Solution**:
```bash
# Check certificate status
kubectl describe certificate <name> -n <namespace>

# Check for challenge objects
kubectl get challenges --all-namespaces

# Describe the challenge for details
kubectl describe challenge <challenge-name> -n <namespace>

# For DNS01: Verify DNS records are created
nslookup _acme-challenge.example.com

# For HTTP01: Verify ingress is correctly configured
kubectl get ingress -n <namespace>
kubectl describe ingress <ingress-name> -n <namespace>
```

### 4. Route53 DNS01 Failures

**Problem**: DNS01 challenges fail with Route53

**Solution**:
```bash
# Verify secret exists
kubectl get secret route53-credentials -n cert-manager -o yaml

# Check IAM permissions (AWS CLI)
aws iam list-attached-user-policies --user-name <iam-user>

# Required IAM policy:
# {
#   "Version": "2012-10-17",
#   "Statement": [
#     {
#       "Effect": "Allow",
#       "Action": [
#         "route53:GetChange",
#         "route53:ChangeResourceRecordSets",
#         "route53:ListResourceRecordSets"
#       ],
#       "Resource": "arn:aws:route53:::hostedzone/*"
#     },
#     {
#       "Effect": "Allow",
#       "Action": "route53:ListHostedZonesByName",
#       "Resource": "*"
#     }
#   ]
# }

# Verify secret key names
kubectl get secret route53-credentials -n cert-manager \
  -o jsonpath='{.data}' | jq .
```

### 5. Cloudflare DNS01 Failures

**Problem**: Cloudflare DNS01 challenges fail

**Solution**:
```bash
# Verify Cloudflare secret
kubectl get secret cloudflare-credentials -n cert-manager -o yaml

# Check API token validity (use your token)
curl -X GET "https://api.cloudflare.com/client/v4/user" \
  -H "Authorization: Bearer YOUR_API_TOKEN" \
  -H "Content-Type: application/json"

# Verify secret has correct key name
kubectl get secret cloudflare-credentials -n cert-manager \
  -o jsonpath='{.data}' | jq .
# Should contain: "api-token"
```

### 6. HTTP01 Ingress Challenges Fail

**Problem**: HTTP01 challenges not working with Ingress

**Solution**:
```bash
# Verify ingress class exists
kubectl get ingressclass

# Check ACME HTTP solver pod logs
kubectl logs -n cert-manager -l app=cert-manager --tail=50 | grep -i http01

# Verify ingress is reachable
kubectl get ingress -n <namespace>
kubectl describe ingress <name> -n <namespace>

# Check if challenges are being created
kubectl get challenges --all-namespaces

# Manually test HTTP validation endpoint
curl http://<your-domain>/.well-known/acme-challenge/<challenge-token>
```

### 7. Gateway API HTTP01 Not Working

**Problem**: Gateway API HTTPRoute challenges fail

**Solution**:
```bash
# Verify Gateway API CRDs are installed
kubectl get crd | grep gateway.networking.k8s.io

# If not installed, install gateway API CRDs:
kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.0.0/experimental-install.yaml

# Check HTTPRoute is created
kubectl get httproute --all-namespaces

# Verify Gateway exists
kubectl get gateway --all-namespaces

# Check for related challenges
kubectl get challenges --all-namespaces

# Verify labels match between HTTPRoute and solver
kubectl get httproute -n <namespace> --show-labels
```

### 8. Certificate Secret Not Created

**Problem**: TLS secret not created after certificate issued

**Solution**:
```bash
# Verify certificate is ready
kubectl get certificate <name> -n <namespace> -o wide

# Check secret
kubectl get secret <secret-name> -n <namespace>

# If secret not created, check certificate events
kubectl describe certificate <name> -n <namespace>

# Restart cert-manager if needed
kubectl delete pod -n cert-manager -l app=cert-manager
kubectl wait --for=condition=Ready pod \
  -l app=cert-manager -n cert-manager --timeout=300s
```

### 9. Rate Limit Errors

**Problem**: "too many certificates already issued" error

**Solution**:
```bash
# Reduce issuance attempts
# Delete failed certificate and try again after waiting:
kubectl delete certificate <name> -n <namespace>

# Use Let's Encrypt Staging for testing
# Set in terraform.tfvars:
# acme_server = "https://acme-staging-v02.api.letsencrypt.org/directory"

# Check rate limits documentation
# Refer to: https://letsencrypt.org/docs/rate-limits/

# For limits exceeded, migrate certificates to staging:
terraform apply -var="acme_server=https://acme-staging-v02.api.letsencrypt.org/directory"
```

### 10. RBAC Permission Errors

**Problem**: "forbidden" errors in logs

**Solution**:
```bash
# Verify cert-manager service account permissions
kubectl get clusterrolebinding | grep cert-manager
kubectl get clusterrole | grep cert-manager

# Check webhook permissions
kubectl get validatingwebhookconfigurations
kubectl get mutatingwebhookconfigurations

# Reinstall if needed (Helm should handle this)
terraform apply -refresh=true
```

### 11. Webhook Not Working

**Problem**: "connection refused" or webhook errors

**Solution**:
```bash
# Check webhook pod status
kubectl get pods -n cert-manager | grep webhook

# Check webhook service
kubectl get svc -n cert-manager | grep webhook

# Check webhook logs
kubectl logs -n cert-manager -l app=webhook -f

# Verify webhook is ready
kubectl get validatingwebhookconfigurations \
  -o jsonpath='{.items[0].webhooks[0].clientConfig}'
```

## Verification Checklist

Use this checklist to verify a healthy installation:

```bash
# 1. Cert-manager pods running
kubectl get pods -n cert-manager

# 2. CRDs installed
kubectl get crd | grep cert-manager

# 3. ClusterIssuers ready
kubectl get clusterissuers -o wide

# 4. Issuers ready
kubectl get issuers --all-namespaces

# 5. No webhook errors
kubectl logs -n cert-manager -l app=webhook

# 6. No controller errors
kubectl logs -n cert-manager -l app=cert-manager | grep -i error

# 7. ACME account ready
kubectl get secret -n cert-manager | grep issuer

# 8. Webhooks configured
kubectl get validatingwebhookconfigurations | grep cert-manager
kubectl get mutatingwebhookconfigurations | grep cert-manager
```

## Getting Help

If issues persist:

1. **Collect logs and state**:
```bash
mkdir cert-manager-debug
kubectl get all -n cert-manager -o yaml > cert-manager-debug/resources.yaml
kubectl logs -n cert-manager -l app=cert-manager --all-containers=true > cert-manager-debug/controller.log
kubectl logs -n cert-manager -l app=webhook > cert-manager-debug/webhook.log
kubectl logs -n cert-manager -l app=cainjector > cert-manager-debug/cainjector.log
kubectl get clusterissuers -o yaml > cert-manager-debug/clusterissuers.yaml
kubectl get challenge --all-namespaces -o yaml > cert-manager-debug/challenges.yaml
```

2. **Check documentation**:
   - [Cert-Manager Docs](https://cert-manager.io/)
   - [Cert-Manager Troubleshooting](https://cert-manager.io/docs/troubleshooting/)

3. **Check for known issues**:
   - [Cert-Manager GitHub Issues](https://github.com/cert-manager/cert-manager/issues)
