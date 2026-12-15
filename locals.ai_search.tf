locals {
  ai_search_public_network_access = { for k, v in var.ai_search_definition : k => (
    v.public_network_access_enabled != null ? (v.public_network_access_enabled ? "Enabled" : "Disabled") : (var.create_private_endpoints ? "Disabled" : "Enabled")
  ) }
  search_ids = {
    for key, service in var.ai_search_definition :
    key => service.existing_resource_id != null ? service.existing_resource_id : azapi_resource.ai_search[key].id
  }
  ai_search_rbac = merge([
    for key, roles in module.search_roles : {
      for role_key, assignment in roles.role_assignments_azapi : "${key}-${role_key}" => {
        ai_key     = key
        assignment = assignment
      }
    }
  ]...)
}
