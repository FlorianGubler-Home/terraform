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
  ansible = {
    host          = "ansible.local.floriangubler.ch"
    callback_path = "/api/auth/oidc/authentik/redirect/"
    oidc_secret   = "REPLACE_WITH_DISTINCT_RANDOM_SEMAPHORE_SECRET"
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

Generate the token and each distinct OIDC secret with a secure random generator, using at least 32 letters, digits, underscores or hyphens. The previous `authentik_oidc_secrets` input is replaced by `authentik_applications`. Each lowercase-hyphenated application slug determines its client ID (`flohome-<slug>`) and admin/viewer groups. All five slugs above are needed: the Argo CD/Grafana charts select their four clients, and Terraform validates the Semaphore host and exact callback path, including its trailing slash.

## Semaphore login and TLS

Fresh management VMs use Semaphore `2.20.23` by default, with native HTTPS at `https://ansible.local.floriangubler.ch` and Authentik OIDC. Remove an older `semaphore_version` override or set it to `2.20.23`; future overrides must support the configured TLS/OIDC options and bootstrap CLI. The stable release uses per-template Ansible home directories rather than relying on a shared Galaxy cache. The existing project import and local administrator creation remain enabled.

Certbot uses the existing `authentik_cloudflare_token` for DNS-01 issuance for both Authentik and Semaphore. The token must have DNS edit access to the matching Cloudflare zone. Only the Semaphore application input is passed into management cloud-init; no Authentik resource outputs are fed back into VM creation. OIDC discovery occurs at login, after Terraform creates the provider and application.

The local `admin` account remains available for break-glass recovery. Grant `ansible-admin` or `ansible-viewer` in Authentik to allow SSO, then assign Semaphore project roles manually after the user's first login. These Authentik group names do not automatically grant Semaphore roles; group-to-project-role mapping requires Semaphore Enterprise.

These are **fresh-install cloud-init settings**, not an existing-VM migration. Template, DNS and firewall changes do not update running guests automatically; VM replacement can destroy the Semaphore database and project history. No live migration or replacement is performed by editing these files. See [operations](../docs/operations.md#semaphore-login-and-certificates) for certificate and login checks.

## Authentik resource lifecycle

Terraform manages applications, OAuth providers, admin/viewer groups and access bindings through the Authentik API. Argo CD/Grafana application changes do not change VM cloud-init; the Semaphore application's inputs are also rendered into management cloud-init, so changing its secret changes that snippet and does not rotate it on a running VM. Removing an application deletes its Authentik resources; rotate the matching Kubernetes Sealed Secret when changing an Argo CD/Grafana client secret.

The API token is bootstrapped only on a fresh Authentik database. For an existing installation, create an API token in Authentik with permissions to manage applications, OAuth providers, groups, policy bindings and users, and to read flows, scope mappings and certificates. Set `authentik_api_token` to that token before applying. For a new VM, the same input is used for automatic `akadmin` token bootstrap; protect it like an administrator credential.

This configuration assumes these applications and groups do not already exist. If an earlier cloud-init blueprint created them, do not apply without first disabling that blueprint on the running VM and importing its resources into Terraform state; otherwise the blueprint and Terraform would compete. Removing the blueprint from the template does not remove it from an existing VM. Moving away from the original cloud-init changes the Authentik VM's userdata snippet once; inspect the plan carefully for VM replacement before applying. Later application configuration changes do not affect that snippet.

Terraform manages `authentik_users` over the Authentik API after the VM becomes reachable. Application groups are managed by Terraform; any other referenced groups must already exist. Run Terraform where the Authentik hostname resolves and its HTTPS certificate is trusted. Cloud-init waits for Compose health checks and authenticated API flow lookups on first boot; provider initialization or planning can still require an infrastructure-first apply followed by the full configuration. Existing users must be imported into Terraform state before adding them to the map; removing an entry **deletes** that user. Users are created without passwords. To let a new user choose one, configure an Authentik recovery flow, create a single-use recovery link in that user's admin page and send it securely; email delivery additionally requires SMTP configuration. Terraform does not reset user passwords.

The input token and bootstrap passwords are stored in Terraform state and the VM's cloud-init snippet; OIDC secrets are stored in state. `sensitive` hides normal display but does not encrypt either. Protect state, snippets, `terraform.tfvars`, VM files and any secret-bearing commands.

## Seal OIDC client secrets

For a machine that has `kubectl` and `kubeseal` but no Terraform access, use the interactive sealing procedure in [Authentik](../docs/authentik.md#oidc-clients-and-sealed-secrets). Store the encrypted values in the chart environment files so Argo CD manages them.

The namespace must exist before applying. Use the correct cluster, namespace and Secret name when sealing. Test dev first and retain local administrator access.
