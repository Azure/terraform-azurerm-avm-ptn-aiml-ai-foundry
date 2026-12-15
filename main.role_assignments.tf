module "avm_interfaces" {
  source  = "Azure/avm-utl-interfaces/azure"
  version = "0.10.1"

  diagnostic_settings_v2           = local.diagnostic_settings
  enable_telemetry                 = var.enable_telemetry
  location                         = var.location
  role_assignment_definition_scope = azapi_resource.ai_foundry.id
  role_assignments = { for k, v in var.role_assignments : k => merge(v, {
    principal_type = v.principal_type == null && v.skip_service_principal_aad_check ? "ServicePrincipal" : v.principal_type
  }) }
}

resource "azapi_resource" "role_assignments" {
  for_each = module.avm_interfaces.role_assignments_azapi

  name                   = each.value.name
  parent_id              = azapi_resource.ai_foundry.id
  type                   = var.resource_types.authorization_role_assignments
  body                   = each.value.body
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  ignore_null_property   = true
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId", "properties.delegatedManagedIdentityResourceId"]
  response_export_values = []
  retry                  = var.retry

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]
    content {
      create = timeouts.value.create
      read   = timeouts.value.read
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }
}

module "legacy_account_roles" {
  source  = "Azure/avm-utl-interfaces/azure"
  version = "0.10.1"
  count   = length(var.ai_foundry.role_assignments) > 0 ? 1 : 0

  enable_telemetry                 = var.enable_telemetry
  location                         = var.location
  role_assignment_definition_scope = azapi_resource.ai_foundry.id
  role_assignments = { for k, v in var.ai_foundry.role_assignments : k => merge(v, {
    principal_type = v.principal_type == null && v.skip_service_principal_aad_check ? "ServicePrincipal" : v.principal_type
  }) }
}

module "search_roles" {
  source   = "Azure/avm-utl-interfaces/azure"
  version  = "0.10.1"
  for_each = { for k, v in var.ai_search_definition : k => v if length(v.role_assignments) > 0 }

  enable_telemetry                 = var.enable_telemetry
  location                         = var.location
  role_assignment_definition_scope = local.search_ids[each.key]
  role_assignments = { for k, v in each.value.role_assignments : k => merge(v, {
    principal_type = v.principal_type == null && v.skip_service_principal_aad_check ? "ServicePrincipal" : v.principal_type
  }) }
}

moved {
  from = azurerm_role_assignment.foundry_role_assignments
  to   = azapi_resource.foundry_role_assignments
}

resource "azapi_resource" "foundry_role_assignments" {
  for_each = length(module.legacy_account_roles) > 0 ? module.legacy_account_roles[0].role_assignments_azapi : {}

  name                   = each.value.name
  parent_id              = azapi_resource.ai_foundry.id
  type                   = var.resource_types.authorization_role_assignments
  body                   = each.value.body
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  ignore_null_property   = true
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId", "properties.delegatedManagedIdentityResourceId"]
  response_export_values = []
  retry                  = var.retry

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = timeouts.value.create
      delete = timeouts.value.delete
      read   = timeouts.value.read
      update = timeouts.value.update
    }
  }

  lifecycle {
    # Keep the UUID assigned by AzureRM on migrated grants.
    ignore_changes = [name]
  }
}

moved {
  from = azurerm_role_assignment.this_aisearch
  to   = azapi_resource.search_role_assignments
}

resource "azapi_resource" "search_role_assignments" {
  for_each = local.ai_search_rbac

  name                   = each.value.assignment.name
  parent_id              = local.search_ids[each.value.ai_key]
  type                   = var.resource_types.authorization_role_assignments
  body                   = each.value.assignment.body
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  ignore_null_property   = true
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId", "properties.delegatedManagedIdentityResourceId"]
  response_export_values = []
  retry                  = var.retry

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = timeouts.value.create
      delete = timeouts.value.delete
      read   = timeouts.value.read
      update = timeouts.value.update
    }
  }

  lifecycle {
    ignore_changes = [name]
  }
}
