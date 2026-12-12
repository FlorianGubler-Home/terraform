# Terraform

Terraform in this directory provisions the Proxmox network and VMs used by Flo@Home. Start with the repository's [infrastructure documentation](../docs/README.md), especially [first-time bootstrap](../docs/bootstrap.md) and the [configuration reference](../docs/configuration.md).

The main module is `terraform/`; infrastructure and workload VM definitions are in `vm-configs/infra/` and `vm-configs/deployments/`. Keep credentials in an untracked `terraform.tfvars` or a protected secrets system. Terraform state and generated cloud-init data contain sensitive values and must be protected.
