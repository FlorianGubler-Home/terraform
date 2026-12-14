variable "overwrite_vm_base_image" {
  type        = bool
  description = "Whether to overwrite the existing VM base image if it already exists"
  default     = false
}

variable "vm_base_image_url" {
  type        = string
  description = "URL of the base image to be used for the VMs"
  default     = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2"
}

variable "pm_api_token_secret" {
  type        = string
  sensitive   = true
  description = "Proxmox API token secret"
}

variable "vm_password" {
  type        = string
  sensitive   = true
  description = "Default password for VMs"
}

variable "ssh_public_key" {
  type        = string
  description = "SSH public key for VM access"
  sensitive   = true
}

# Semaphore configuration
variable "semaphore_version" {
  type        = string
  description = "Semaphore version to install"
  default     = "2.20.23"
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

  validation {
    condition     = length(trimspace(var.semaphore_ssh_private_key)) > 0
    error_message = "The Semaphore SSH private key must not be empty."
  }
}

variable "ansible_vault_password" {
  type        = string
  sensitive   = true
  description = "Password used by Ansible to decrypt vaulted variables"
}

variable "authentik_cloudflare_token" {
  type        = string
  description = "Cloudflare DNS-01 API token for the Authentik and Semaphore hostnames."
  sensitive   = true
}

variable "authentik_bootstrap_password" {
  type        = string
  description = "Initial Authentik akadmin password."
  sensitive   = true
  validation {
    condition     = length(var.authentik_bootstrap_password) >= 20 && !strcontains(var.authentik_bootstrap_password, "\u0000")
    error_message = "Use at least 20 characters without NUL characters."
  }
}

variable "authentik_api_token" {
  type        = string
  description = "Terraform API token, bootstrapped on new Authentik installations."
  sensitive   = true
  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{32,}$", var.authentik_api_token))
    error_message = "Use an API token of at least 32 letters, digits, underscores or hyphens."
  }
}

variable "authentik_applications" {
  type = map(object({
    host          = string
    callback_path = string
    oidc_secret   = string
  }))
  description = "Terraform-managed Authentik applications keyed by slug."
  sensitive   = true
  validation {
    condition = nonsensitive(try(
      var.authentik_applications["ansible"].host == "ansible.local.floriangubler.ch" &&
      var.authentik_applications["ansible"].callback_path == "/api/auth/oidc/authentik/redirect/",
      false
    ))
    error_message = "Include an ansible application with host ansible.local.floriangubler.ch and callback_path /api/auth/oidc/authentik/redirect/."
  }
  validation {
    condition = nonsensitive(
      length(var.authentik_applications) > 0 &&
      alltrue([for slug, app in var.authentik_applications :
        can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", slug)) &&
        can(regex("^[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?$", app.host)) &&
        can(regex("^/[^?#[:space:]]*$", app.callback_path)) &&
        can(regex("^[A-Za-z0-9_-]{32,}$", app.oidc_secret))
      ]) &&
      length(toset([for app in values(var.authentik_applications) : app.oidc_secret])) == length(var.authentik_applications)
    )
    error_message = "Applications need lowercase hyphenated slugs, valid hostnames and callback paths, and distinct secrets of at least 32 letters, digits, underscores or hyphens."
  }
}

variable "authentik_users" {
  type = map(object({
    name   = string
    email  = string
    groups = set(string)
  }))
  description = "Users keyed by username; groups must already exist in Authentik."
  default     = {}
  validation {
    condition = alltrue([for username, user in var.authentik_users :
      length(trimspace(username)) > 0 &&
      length(trimspace(user.name)) > 0 &&
      can(regex("^[^@[:space:]]+@[^@[:space:]]+$", user.email)) &&
      alltrue([for group in user.groups : length(trimspace(group)) > 0])
    ])
    error_message = "Users require a username, name, email and non-empty group names."
  }
}