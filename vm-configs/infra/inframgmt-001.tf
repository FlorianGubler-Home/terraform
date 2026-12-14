resource "random_password" "semaphore_cookie_hash" {
  length  = 32
  special = true
}

resource "random_password" "semaphore_cookie_encryption" {
  length  = 32
  special = true
}

resource "random_password" "semaphore_access_key_encryption" {
  length  = 32
  special = true
}

module "ansible_vm" {
  source = "../../modules/init_vm/"

  vm_name                     = "inframgmt-001"
  vm_id                       = 3011
  vm_password                 = var.vm_password
  vm_ci_userdata_file_path    = "vm-configs/infra/cloud-init/inframgmt-001/userdata.yaml.tftpl"
  vm_ci_networkdata_file_path = "vm-configs/infra/cloud-init/inframgmt-001/network.yaml.tftpl"
  vm_ci_base_image_file_id    = var.vm_ci_base_image_file_id
  vm_memory                   = 4096
  vm_cpu_cores                = 2
  vm_disk_size                = 20
  vm_network_devices = [
    {
      bridge = "infra"
      ip     = "10.30.0.20"
    }
  ]
  ssh_public_key = var.ssh_public_key

  # Semaphore configuration
  extra_vars = {
    semaphore_version        = var.semaphore_version
    semaphore_admin_password = var.semaphore_admin_password
    semaphore_db_password    = var.semaphore_db_password
    semaphore_project_backup = filebase64("${path.root}/vm-configs/infra/cloud-init/inframgmt-001/semaphore-project.json")
    semaphore_ssh_key_json   = base64encode(jsonencode({ login = "", passphrase = "", private_key = var.semaphore_ssh_private_key }))
    ansible_vault_password   = var.ansible_vault_password
    semaphore_config_b64 = base64encode(jsonencode({
      postgres = {
        host    = "localhost"
        user    = "semaphore"
        pass    = var.semaphore_db_password
        name    = "semaphore"
        options = { sslmode = "disable" }
      }
      dialect                      = "postgres"
      tmp_path                     = "/tmp/semaphore"
      port                         = "443"
      web_host                     = "https://${var.ansible_oidc.host}"
      cookie_hash                  = base64encode(random_password.semaphore_cookie_hash.result)
      cookie_encryption            = base64encode(random_password.semaphore_cookie_encryption.result)
      access_key_encryption        = base64encode(random_password.semaphore_access_key_encryption.result)
      password_login_disable       = false
      external_auth_email_matching = "never"
      ansible = {
        host       = "127.0.0.1"
        connection = "local"
      }
      tls = {
        enabled   = true
        cert_file = "/etc/semaphore/tls/fullchain.pem"
        key_file  = "/etc/semaphore/tls/privkey.pem"
      }
      oidc_providers = {
        authentik = {
          display_name   = "Sign in with Authentik"
          provider_url   = "https://authentik.local.floriangubler.ch/application/o/ansible/"
          client_id      = "flohome-ansible"
          client_secret  = var.ansible_oidc.oidc_secret
          redirect_url   = "https://${var.ansible_oidc.host}${var.ansible_oidc.callback_path}"
          scopes         = ["openid", "profile", "email"]
          username_claim = "preferred_username"
          name_claim     = "name"
          email_claim    = "email"
        }
      }
    }))
    semaphore_tls_setup_b64 = filebase64("${path.root}/vm-configs/infra/cloud-init/inframgmt-001/setup-tls.sh")
    semaphore_cert_hook_b64 = filebase64("${path.root}/vm-configs/infra/cloud-init/inframgmt-001/deploy-certificate.sh")
    cloudflare_b64          = base64encode("dns_cloudflare_api_token = ${var.authentik_cloudflare_token}\n")
  }

  pm_node = var.pm_node

  depends_on = [module.dns_vm]
}
