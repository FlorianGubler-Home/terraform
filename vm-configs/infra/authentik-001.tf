resource "random_password" "authentik_secret_key" {
  length  = 64
  special = false
}

output "authentik_secret_key" {
  description = "Authentik secret key."
  value       = random_password.authentik_secret_key.result
  sensitive   = true
}

output "authentik_vm_id" {
  description = "Authentik VM ID."
  value       = module.authentik_vm.vm.id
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
    env_b64 = base64encode(join("\n", [
      "PG_PASS=${random_password.authentik_postgres_password.result}",
      "AUTHENTIK_SECRET_KEY=${random_password.authentik_secret_key.result}",
      "AUTHENTIK_BOOTSTRAP_PASSWORD='${replace(var.authentik_bootstrap_password, "'", "\\'")}'",
      "AUTHENTIK_BOOTSTRAP_TOKEN=${var.authentik_api_token}",
      ""
    ]))
    cloudflare_b64 = base64encode("dns_cloudflare_api_token = ${var.authentik_cloudflare_token}\n")
  }

  depends_on = [module.dns_vm]
}
