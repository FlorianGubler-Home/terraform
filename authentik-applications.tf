locals {
  authentik_application_slugs = toset(nonsensitive(keys(var.authentik_applications)))
  authentik_application_groups = {
    for pair in flatten([
      for slug in local.authentik_application_slugs : [
        for role in ["admin", "viewer"] : {
          name  = "${slug}-${role}"
          slug  = slug
          order = role == "admin" ? 1 : 2
        }
      ]
    ]) : pair.name => pair
  }
}

data "authentik_flow" "authorization" {
  slug       = "default-provider-authorization-implicit-consent"
  depends_on = [module.infra_vms]
}

data "authentik_flow" "invalidation" {
  slug       = "default-provider-invalidation-flow"
  depends_on = [module.infra_vms]
}

data "authentik_property_mapping_provider_scope" "oidc" {
  managed_list = [
    "goauthentik.io/providers/oauth2/scope-openid",
    "goauthentik.io/providers/oauth2/scope-email",
    "goauthentik.io/providers/oauth2/scope-profile",
  ]
  depends_on = [module.infra_vms]
}

data "authentik_certificate_key_pair" "signing" {
  name              = "authentik Self-signed Certificate"
  fetch_key         = false
  fetch_certificate = false
  depends_on        = [module.infra_vms]
}

resource "authentik_group" "application" {
  for_each   = local.authentik_application_groups
  name       = each.key
  depends_on = [module.infra_vms]
}

resource "authentik_provider_oauth2" "application" {
  for_each = local.authentik_application_slugs

  name               = each.key
  client_id          = "flohome-${each.key}"
  client_secret      = var.authentik_applications[each.key].oidc_secret
  grant_types        = ["authorization_code", "refresh_token"]
  authorization_flow = data.authentik_flow.authorization.id
  invalidation_flow  = data.authentik_flow.invalidation.id
  property_mappings  = data.authentik_property_mapping_provider_scope.oidc.ids
  signing_key        = data.authentik_certificate_key_pair.signing.id
  allowed_redirect_uris = [{
    matching_mode = "strict"
    url           = "https://${var.authentik_applications[each.key].host}${var.authentik_applications[each.key].callback_path}"
  }]
}

resource "authentik_application" "application" {
  for_each = local.authentik_application_slugs

  name               = each.key
  slug               = each.key
  protocol_provider  = authentik_provider_oauth2.application[each.key].id
  policy_engine_mode = "any"
}

resource "authentik_policy_binding" "application" {
  for_each = local.authentik_application_groups

  target = authentik_application.application[each.value.slug].uuid
  group  = authentik_group.application[each.key].id
  order  = each.value.order
}
