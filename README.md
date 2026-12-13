# Terraform

Terraform in this directory provisions the Proxmox network and VMs used by Flo@Home. Start with the repository's [infrastructure documentation](../docs/README.md), especially [first-time bootstrap](../docs/bootstrap.md) and the [configuration reference](../docs/configuration.md).

The main module is `terraform/`; infrastructure and workload VM definitions are in `vm-configs/infra/` and `vm-configs/deployments/`. Keep credentials in an untracked `terraform.tfvars` or a protected secrets system. Terraform state and generated cloud-init data contain sensitive values and must be protected.

## Authentik configuration

Define the API token, applications and users in the untracked `terraform.tfvars`:

```hcl
authentik_api_token = "REPLACE_WITH_RANDOM_TOKEN_AT_LEAST_32_CHARACTERS"

authentik_applications = {
  argocd-dev = {
    host          = "argocd.dev.local.floriangubler.ch"
    callback_path = "/auth/callback"
    oidc_secret   = "REPLACE_WITH_DISTINCT_RANDOM_DEV_ARGOCD_SECRET"
  }
  argocd-prod = {
    host          = "argocd.local.floriangubler.ch"
    callback_path = "/auth/callback"
    oidc_secret   = "REPLACE_WITH_DISTINCT_RANDOM_PROD_ARGOCD_SECRET"
  }
  grafana-dev = {
    host          = "grafana.dev.local.floriangubler.ch"
    callback_path = "/login/generic_oauth"
    oidc_secret   = "REPLACE_WITH_DISTINCT_RANDOM_DEV_GRAFANA_SECRET"
  }
  grafana-prod = {
    host          = "grafana.local.floriangubler.ch"
    callback_path = "/login/generic_oauth"
    oidc_secret   = "REPLACE_WITH_DISTINCT_RANDOM_PROD_GRAFANA_SECRET"
  }
}

authentik_users = {
  alice = {
    name   = "Alice Example"
    email  = "alice@example.com"
    groups = ["argocd-dev-admin", "grafana-dev-viewer"]
  }
}
```

Generate the token and each distinct OIDC secret with a secure random generator, using at least 32 letters, digits, underscores or hyphens. The previous `authentik_oidc_secrets` input is replaced by `authentik_applications`. Each lowercase-hyphenated application slug determines its client ID (`flohome-<slug>`) and admin/viewer groups. The four slugs above are required by the existing Argo CD and Grafana chart settings.

Terraform manages applications, OAuth providers, admin/viewer groups and access bindings through the Authentik API. Changing `authentik_applications` updates those resources without changing VM cloud-init. Removing an application deletes these resources; rotate the matching Kubernetes Sealed Secret when changing its client secret.

The API token is bootstrapped only on a fresh Authentik database. For an existing installation, create an API token in Authentik with permissions to manage applications, OAuth providers, groups, policy bindings and users, and to read flows, scope mappings and certificates. Set `authentik_api_token` to that token before applying. For a new VM, the same input is used for automatic `akadmin` token bootstrap; protect it like an administrator credential.

This configuration assumes these applications and groups do not already exist. If an earlier cloud-init blueprint created them, do not apply without first disabling that blueprint on the running VM and importing its resources into Terraform state; otherwise the blueprint and Terraform would compete. Removing the blueprint from the template does not remove it from an existing VM. Moving away from the original cloud-init changes the Authentik VM's userdata snippet once; inspect the plan carefully for VM replacement before applying. Later application configuration changes do not affect that snippet.

Terraform manages `authentik_users` over the Authentik API after the VM becomes reachable. Application groups are managed by Terraform; any other referenced groups must already exist. Run Terraform with Python 3 where the Authentik hostname resolves and its HTTPS certificate is trusted. Initial installation waits up to 15 minutes for the API and built-in flows; if the provider cannot initialize before the new VM is ready, apply the VM first and then apply the full configuration. Existing users must be imported into Terraform state before adding them to the map; removing an entry **deletes** that user. Users are created without passwords. To let a new user choose one, configure an Authentik recovery flow, create a single-use recovery link in that user's admin page and send it securely; email delivery additionally requires SMTP configuration. Terraform does not reset user passwords.

The input token and bootstrap passwords are stored in Terraform state and the VM's cloud-init snippet; OIDC secrets are stored in state. `sensitive` hides normal display but does not encrypt either. Protect state, snippets, `terraform.tfvars`, VM files and any secret-bearing commands.

## Seal OIDC client secrets

Install `kubectl`, `kubeseal` and Python 3, and replace the context names below with the actual dev/prod contexts. From `terraform/`, run the following in a trusted shell. It writes four encrypted YAML files and applies them to their respective clusters; the temporary plaintext file is removed on exit.

```bash
set -euo pipefail
umask 077
tmp_dir=$(mktemp -d)
trap 'rm -f "$tmp_dir/secret" "$tmp_dir/dev.pem" "$tmp_dir/prod.pem"; rmdir "$tmp_dir"' EXIT

for env in dev prod; do
  case "$env" in
    dev) context="REPLACE_WITH_DEV_CONTEXT" ;;
    prod) context="REPLACE_WITH_PROD_CONTEXT" ;;
  esac
  kubeseal --context "$context" --controller-name sealed-secrets-controller \
    --controller-namespace kube-system --fetch-cert > "$tmp_dir/$env.pem"
  for app in argocd grafana; do
    slug="$app-$env"
    terraform output -json authentik_oidc_secrets |
      python3 -c 'import json,sys; sys.stdout.write(json.load(sys.stdin)[sys.argv[1]])' "$slug" \
      > "$tmp_dir/secret"
    kubectl --context "$context" -n "$app" create secret generic authentik-oidc \
      --from-file=clientSecret="$tmp_dir/secret" --dry-run=client -o yaml |
      kubectl label --local -f - app.kubernetes.io/part-of=argocd -o yaml |
      kubeseal --cert "$tmp_dir/$env.pem" --format yaml > "$slug-sealed.yaml"
    kubectl --context "$context" apply -f "$slug-sealed.yaml"
  done
done
```

The namespace must exist before applying. The label is required by Argo CD and harmless on the Grafana Secret. Store only the encrypted files in Git; the current application charts do not automatically include these files, so arrange GitOps ownership separately if desired. Enable `sso.enabled` in each chart's environment values only after the Secrets, Authentik groups, network and TLS are working. Test dev first and retain local administrator access.
