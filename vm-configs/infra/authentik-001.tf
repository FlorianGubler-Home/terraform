resource "random_password" "authentik_secret_key" {
  length  = 64
  special = false
}

output "authentik_secret_key" {
  description = "Authentik secret key."
  value       = random_password.authentik_secret_key.result
  sensitive   = true
}

resource "random_password" "authentik_postgres_password" {
  length  = 48
  special = false
}

output "authentik_postgres_password" {
  description = "Authentik PostgreSQL password."
  value       = random_password.authentik_postgres_password.result
  sensitive   = true
}

resource "random_password" "authentik_oidc" {
  for_each = toset(["argocd-dev", "argocd-prod", "grafana-dev", "grafana-prod"])
  length   = 48
  special  = false
}

output "authentik_oidc_secrets" {
  description = "OIDC client secrets for sealing in the corresponding clusters."
  value       = { for app, password in random_password.authentik_oidc : app => password.result }
  sensitive   = true
}

module "authentik_vm" {
  source = "../../modules/init_vm/"

  vm_name                     = "authentik-001"
  vm_id                       = 3012
  vm_password                 = var.vm_password
  vm_ci_userdata_file_path    = "vm-configs/infra/cloud-init/authentik-001/userdata.yaml.tftpl"
  vm_ci_networkdata_file_path = "vm-configs/infra/cloud-init/authentik-001/network.yaml.tftpl"
  vm_ci_base_image_file_id    = var.vm_ci_base_image_file_id
  vm_memory                   = 4096
  vm_cpu_cores                = 2
  vm_disk_size                = 40
  vm_network_devices = [
    {
      bridge = "infra"
      ip     = "10.30.0.201"
    }
  ]
  ssh_public_key = var.ssh_public_key
  pm_node        = var.pm_node
  extra_vars = {
    compose_b64   = filebase64("${path.root}/vm-configs/infra/cloud-init/authentik-001/compose.yml")
    nginx_b64     = filebase64("${path.root}/vm-configs/infra/cloud-init/authentik-001/nginx.conf")
    setup_b64     = filebase64("${path.root}/vm-configs/infra/cloud-init/authentik-001/setup.sh")
    blueprint_b64 = base64encode(templatefile("${path.root}/vm-configs/infra/cloud-init/authentik-001/blueprint.yml.tftpl", {
      applications = [
        { slug = "argocd-dev", host = "argocd.dev.local.floriangubler.ch", callback = "/auth/callback", secret_env = "OIDC_ARGOCD_DEV_SECRET" },
        { slug = "argocd-prod", host = "argocd.local.floriangubler.ch", callback = "/auth/callback", secret_env = "OIDC_ARGOCD_PROD_SECRET" },
        { slug = "grafana-dev", host = "grafana.dev.local.floriangubler.ch", callback = "/login/generic_oauth", secret_env = "OIDC_GRAFANA_DEV_SECRET" },
        { slug = "grafana-prod", host = "grafana.local.floriangubler.ch", callback = "/login/generic_oauth", secret_env = "OIDC_GRAFANA_PROD_SECRET" },
      ]
    }))
    env_b64 = base64encode(join("\n", [
      "PG_PASS=${random_password.authentik_postgres_password.result}",
      "AUTHENTIK_SECRET_KEY=${random_password.authentik_secret_key.result}",
      "AUTHENTIK_BOOTSTRAP_PASSWORD='${replace(var.authentik_bootstrap_password, "'", "\\'")}'",
      "OIDC_ARGOCD_DEV_SECRET=${random_password.authentik_oidc["argocd-dev"].result}",
      "OIDC_ARGOCD_PROD_SECRET=${random_password.authentik_oidc["argocd-prod"].result}",
      "OIDC_GRAFANA_DEV_SECRET=${random_password.authentik_oidc["grafana-dev"].result}",
      "OIDC_GRAFANA_PROD_SECRET=${random_password.authentik_oidc["grafana-prod"].result}",
      ""
    ]))
    cloudflare_b64 = base64encode("dns_cloudflare_api_token = ${var.authentik_cloudflare_token}\n")
  }

  depends_on = [module.dns_vm]
}
