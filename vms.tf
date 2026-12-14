##########################
# Download Cloud Images to Proxmox Storage
##########################
resource "proxmox_virtual_environment_download_file" "vm_ci_base_image" {
  node_name    = local.pm_node
  datastore_id = "local"

  content_type = "import"
  url          = var.vm_base_image_url
  file_name    = "debian-13-cloud.qcow2"
  overwrite    = var.overwrite_vm_base_image # Download image can change as "latest" will be updated and we want to keep it up to date
}

############################
# Infrastructure VM Module
############################

module "infra_vms" {
  source = "./vm-configs/infra"

  pm_node                  = local.pm_node
  vm_ci_base_image_file_id = proxmox_virtual_environment_download_file.vm_ci_base_image.id
  vm_password              = var.vm_password
  ssh_public_key           = var.ssh_public_key

  # Semaphore configuration
  semaphore_version            = var.semaphore_version
  semaphore_admin_password     = var.semaphore_admin_password
  semaphore_db_password        = var.semaphore_db_password
  semaphore_ssh_private_key    = var.semaphore_ssh_private_key
  ansible_oidc                 = var.authentik_applications["ansible"]
  ansible_vault_password       = var.ansible_vault_password
  authentik_cloudflare_token   = var.authentik_cloudflare_token
  authentik_bootstrap_password = var.authentik_bootstrap_password
  authentik_api_token          = var.authentik_api_token

  depends_on = [proxmox_virtual_environment_sdn_applier.sdn_applier]
}

############################
# Deployments VM Module
############################

module "deployments_vms" {
  source = "./vm-configs/deployments"

  pm_node                  = local.pm_node
  vm_ci_base_image_file_id = proxmox_virtual_environment_download_file.vm_ci_base_image.id
  vm_password              = var.vm_password
  ssh_public_key           = var.ssh_public_key

  depends_on = [proxmox_virtual_environment_sdn_applier.sdn_applier, module.infra_vms]
}
