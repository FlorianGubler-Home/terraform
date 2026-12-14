variable "pm_node" {
  type = string
}

variable "vm_password" {
  type        = string
  description = "The password for the VM's root user."
  sensitive   = true
}

variable "vm_ci_base_image_file_id" {
  type        = string
  description = "The file ID of the base image to be used for the VM."
}

variable "ssh_public_key" {
  type        = string
  description = "The SSH public key to be added to the VM for authentication."
  sensitive   = true
}

# Semaphore configuration variables
variable "semaphore_version" {
  type        = string
  description = "Semaphore version to install"
  default     = "2.20.23"
}

variable "ansible_oidc" {
  type = object({
    host          = string
    callback_path = string
    oidc_secret   = string
  })
  description = "Authentik ansible application inputs, independent of provider resources."
  sensitive   = true
}

variable "semaphore_admin_password" {
  type        = string
  sensitive   = true
  description = "Semaphore admin user password"
}

variable "semaphore_db_password" {
  type        = string
  sensitive   = true
  description = "Semaphore database user password"
}

variable "semaphore_ssh_private_key" {
  type        = string
  sensitive   = true
  description = "Unencrypted SSH private key for the imported Semaphore project"
}

variable "ansible_vault_password" {
  type        = string
  sensitive   = true
  description = "Password used by Ansible to decrypt vaulted variables"
}

variable "authentik_cloudflare_token" {
  type      = string
  sensitive = true
}

variable "authentik_bootstrap_password" {
  type      = string
  sensitive = true
}

variable "authentik_api_token" {
  type      = string
  sensitive = true
}
