locals {
  authentik_user_groups = toset(flatten([
    for user in values(var.authentik_users) : tolist(user.groups)
  ]))
  authentik_external_groups = setsubtract(local.authentik_user_groups, toset(keys(local.authentik_application_groups)))
}

data "authentik_group" "users" {
  for_each      = local.authentik_external_groups
  name          = each.key
  include_users = false
  depends_on    = [module.infra_vms]
}

resource "authentik_user" "users" {
  for_each = var.authentik_users

  username = each.key
  name     = each.value.name
  email    = each.value.email
  groups   = [for group in sort(tolist(each.value.groups)) : contains(keys(local.authentik_application_groups), group) ? authentik_group.application[group].id : data.authentik_group.users[group].id]

  depends_on = [module.infra_vms]
}
