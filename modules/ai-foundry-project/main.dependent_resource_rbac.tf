moved {
  from = azurerm_role_assignment.ai_search_role_assignments
  to   = azapi_resource.ai_search_role_assignments
}

resource "azapi_resource" "ai_search_role_assignments" {
  for_each = { for key, role in local.project_connection_roles : key => role if var.create_project_connections && contains(keys(local.ai_search_default_role_assignments), role.role_key) }

  name      = uuidv5("url", lower("${var.ai_search_id}/${each.value.role_id}/${each.value.principal_id}"))
  parent_id = var.ai_search_id
  type      = var.resource_types.authorization_role_assignments
  body = {
    properties = {
      principalId      = each.value.principal_id
      principalType    = "ServicePrincipal"
      roleDefinitionId = "/subscriptions/${split("/", var.ai_search_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/${each.value.role_id}"
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId"]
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

  lifecycle {
    ignore_changes = [name]
  }
  depends_on = [time_sleep.wait_project_identities]
}

moved {
  from = azurerm_role_assignment.cosmosdb_role_assignments
  to   = azapi_resource.cosmosdb_role_assignments
}

resource "azapi_resource" "cosmosdb_role_assignments" {
  for_each = { for key, role in local.project_connection_roles : key => role if var.create_project_connections && contains(keys(local.cosmosdb_default_role_assignments), role.role_key) }

  name      = uuidv5("url", lower("${var.cosmos_db_id}/${each.value.role_id}/${each.value.principal_id}"))
  parent_id = var.cosmos_db_id
  type      = var.resource_types.authorization_role_assignments
  body = {
    properties = {
      principalId      = each.value.principal_id
      principalType    = "ServicePrincipal"
      roleDefinitionId = "/subscriptions/${split("/", var.cosmos_db_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/${each.value.role_id}"
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId"]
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

  lifecycle {
    ignore_changes = [name]
  }
  depends_on = [time_sleep.wait_project_identities]
}

moved {
  from = azurerm_role_assignment.storage_role_assignments
  to   = azapi_resource.storage_role_assignments
}

resource "azapi_resource" "storage_role_assignments" {
  for_each = { for key, role in local.project_connection_roles : key => role if var.create_project_connections && contains(keys(local.storage_account_default_role_assignments), role.role_key) }

  name      = uuidv5("url", lower("${var.storage_account_id}/${each.value.role_id}/${each.value.principal_id}"))
  parent_id = var.storage_account_id
  type      = var.resource_types.authorization_role_assignments
  body = {
    properties = {
      principalId      = each.value.principal_id
      principalType    = "ServicePrincipal"
      roleDefinitionId = "/subscriptions/${split("/", var.storage_account_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/${each.value.role_id}"
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId"]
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

  lifecycle {
    ignore_changes = [name]
  }
  depends_on = [time_sleep.wait_project_identities]
}

moved {
  from = azurerm_cosmosdb_sql_role_assignment.enterprise_memory_db_project_smi
  to   = azapi_resource.enterprise_memory_db_project_smi
}

# Database scope covers agent containers created after the capability host.
resource "azapi_resource" "enterprise_memory_db_project_smi" {
  count = var.create_ai_agent_service && var.create_project_connections && var.managed_identities.system_assigned ? 1 : 0

  name      = uuidv5("dns", "${azapi_resource.ai_foundry_project.name}-projectsmi-enterprisememory_dbsqlrole")
  parent_id = var.cosmos_db_id
  type      = var.resource_types.documentdb_database_accounts_sql_role_assignments
  body = {
    properties = {
      principalId      = azapi_resource.ai_foundry_project.output.identity.principalId
      roleDefinitionId = "${var.cosmos_db_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
      scope            = "${var.cosmos_db_id}/dbs/enterprise_memory"
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.documentdb_database_accounts_sql_role_assignments) > 0 ? var.ignore_body_changes.documentdb_database_accounts_sql_role_assignments : null
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId", "properties.scope"]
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

  depends_on = [azapi_resource.ai_agent_capability_host]
}

moved {
  from = azurerm_cosmosdb_sql_role_assignment.enterprise_memory_db_account_umi
  to   = azapi_resource.enterprise_memory_db_account_umi
}

resource "azapi_resource" "enterprise_memory_db_account_umi" {
  for_each = var.create_ai_agent_service && var.create_project_connections ? local.account_umi_principal_ids : {}

  name      = uuidv5("dns", "${azapi_resource.ai_foundry_project.name}-accountumi-${each.value}-enterprisememory_dbsqlrole")
  parent_id = var.cosmos_db_id
  type      = var.resource_types.documentdb_database_accounts_sql_role_assignments
  body = {
    properties = {
      principalId      = each.value
      roleDefinitionId = "${var.cosmos_db_id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
      scope            = "${var.cosmos_db_id}/dbs/enterprise_memory"
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.documentdb_database_accounts_sql_role_assignments) > 0 ? var.ignore_body_changes.documentdb_database_accounts_sql_role_assignments : null
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId", "properties.scope"]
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

  lifecycle {
    precondition {
      condition     = length(distinct([for id in values(local.account_umi_principal_ids) : lower(id)])) == length(local.account_umi_principal_ids)
      error_message = "Each dependent-service principal must have one tracking key. Do not supply the same identity through legacy account principal IDs and project/account aliases."
    }
  }
  depends_on = [azapi_resource.ai_agent_capability_host]
}

moved {
  from = azurerm_role_assignment.storage_blob_data_owner_project_smi
  to   = azapi_resource.storage_blob_data_owner_project_smi
}

resource "azapi_resource" "storage_blob_data_owner_project_smi" {
  count = var.create_ai_agent_service && var.create_project_connections && var.managed_identities.system_assigned ? 1 : 0

  name      = uuidv5("dns", "${azapi_resource.ai_foundry_project.name}-projectsmi-${basename(var.storage_account_id)}storageblobdataowner")
  parent_id = var.storage_account_id
  type      = var.resource_types.authorization_role_assignments
  body = {
    properties = {
      principalId      = azapi_resource.ai_foundry_project.output.identity.principalId
      principalType    = "ServicePrincipal"
      roleDefinitionId = "/subscriptions/${split("/", var.storage_account_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/b7e6dc6d-f1e8-4753-8033-0f276bb0955b"
      condition        = local.storage_owner_condition
      conditionVersion = "2.0"
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId"]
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

  lifecycle {
    ignore_changes = [name]
  }
  depends_on = [azapi_resource.ai_agent_capability_host]
}

moved {
  from = azurerm_role_assignment.storage_blob_data_owner_account_umi
  to   = azapi_resource.storage_blob_data_owner_account_umi
}

resource "azapi_resource" "storage_blob_data_owner_account_umi" {
  for_each = var.create_ai_agent_service && var.create_project_connections ? local.account_umi_principal_ids : {}

  name      = uuidv5("dns", "${azapi_resource.ai_foundry_project.name}-accountumi-${each.value}-${basename(var.storage_account_id)}storageblobdataowner")
  parent_id = var.storage_account_id
  type      = var.resource_types.authorization_role_assignments
  body = {
    properties = {
      principalId      = each.value
      principalType    = "ServicePrincipal"
      roleDefinitionId = "/subscriptions/${split("/", var.storage_account_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/b7e6dc6d-f1e8-4753-8033-0f276bb0955b"
      condition        = local.storage_owner_condition
      conditionVersion = "2.0"
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.authorization_role_assignments) > 0 ? var.ignore_body_changes.authorization_role_assignments : null
  replace_triggers_refs  = ["properties.principalId", "properties.roleDefinitionId"]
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

  lifecycle {
    ignore_changes = [name]
    precondition {
      condition     = length(distinct([for id in values(local.account_umi_principal_ids) : lower(id)])) == length(local.account_umi_principal_ids)
      error_message = "Each dependent-service principal must have one tracking key. Do not supply the same identity through legacy account principal IDs and project/account aliases."
    }
  }
  depends_on = [azapi_resource.ai_agent_capability_host]
}
