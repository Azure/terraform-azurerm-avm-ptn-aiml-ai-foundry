resource "azapi_resource" "ai_foundry" {
  location  = var.location
  name      = local.ai_foundry_name
  parent_id = var.resource_group_resource_id
  type      = var.resource_types.cognitiveservices_accounts
  body = {

    kind = "AIServices",
    sku = {
      name = var.ai_foundry.sku
    }
    identity = {
      type                   = local.ai_foundry_identity_type
      userAssignedIdentities = local.ai_foundry_user_assigned_identities
    }

    properties = {
      disableLocalAuth       = var.ai_foundry.disable_local_auth
      allowProjectManagement = var.ai_foundry.allow_project_management
      customSubDomainName    = local.ai_foundry_name
      publicNetworkAccess    = local.ai_foundry_public_network_access
      networkAcls            = local.ai_foundry_network_acls

      # Enable VNet injection for Standard Agents
      networkInjections = var.ai_foundry.create_ai_agent_service ? var.ai_foundry.network_injections : null
    }
  }
  # Child-project deletion changes the account ETag; preserve wildcard deletion.
  delete_headers      = { "If-Match" = "*" }
  ignore_body_changes = length(var.ignore_body_changes.cognitiveservices_accounts) > 0 ? var.ignore_body_changes.cognitiveservices_accounts : null
  # Preserve the released provider-default projection rather than invalidating existing outputs.
  response_export_values    = null
  retry                     = var.retry
  schema_validation_enabled = false
  tags                      = var.tags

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
    ignore_changes = [
      body.properties.encryption
    ]
  }
}

resource "azapi_resource" "ai_agent_capability_host" {
  count = local.ai_agent_account_capability_host_enabled ? 1 : 0

  name      = "ai-agent-service-${random_string.resource_token.result}"
  parent_id = azapi_resource.ai_foundry.id
  type      = var.resource_types.cognitiveservices_accounts_capability_hosts
  body = {
    properties = merge({
      capabilityHostKind = "Agents"
      }, var.ai_foundry.create_account_capability_host ? {
      customerSubnet = local.ai_agent_customer_subnet
    } : {})
  }
  ignore_body_changes       = length(var.ignore_body_changes.cognitiveservices_accounts_capability_hosts) > 0 ? var.ignore_body_changes.cognitiveservices_accounts_capability_hosts : null
  response_export_values    = []
  retry                     = var.retry
  schema_validation_enabled = false

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = timeouts.value.create
      read   = timeouts.value.read
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }

  depends_on = [azapi_resource.ai_foundry]
}

resource "azapi_resource" "ai_model_deployment" {
  for_each = var.ai_model_deployments

  name      = each.value.name
  parent_id = azapi_resource.ai_foundry.id
  type      = var.resource_types.cognitiveservices_accounts_deployments
  body = {
    properties = {
      model = {
        format  = each.value.model.format
        name    = each.value.model.name
        version = each.value.model.version
      }
      raiPolicyName        = each.value.rai_policy_name
      versionUpgradeOption = each.value.version_upgrade_option
    }
    sku = {
      name     = each.value.scale.type
      capacity = each.value.scale.capacity
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.cognitiveservices_accounts_deployments) > 0 ? var.ignore_body_changes.cognitiveservices_accounts_deployments : null
  response_export_values = []
  retry                  = var.retry
  tags                   = var.tags

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = timeouts.value.create
      read   = timeouts.value.read
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }

  depends_on = [azapi_resource.ai_foundry]
}

data "azapi_resource" "cmk_vault" {
  count = local.cmk != null ? 1 : 0

  resource_id            = local.cmk.key_vault_resource_id
  type                   = var.resource_types.keyvault_vaults_lookup
  response_export_values = ["properties.vaultUri"]
}

data "azapi_resource" "cmk_key" {
  count = local.cmk != null ? 1 : 0

  name                   = local.cmk.key_name
  parent_id              = local.cmk.key_vault_resource_id
  type                   = var.resource_types.keyvault_vaults_keys
  response_export_values = ["properties.keyUriWithVersion"]
}

data "azapi_resource" "cmk_identity" {
  count = local.cmk != null ? 1 : 0

  resource_id            = local.cmk.user_assigned_identity_resource_id
  type                   = var.resource_types.managedidentity_user_assigned_identities
  response_export_values = ["properties.principalId", "properties.clientId"]
}

moved {
  from = azurerm_role_assignment.cmk_key_vault_crypto_user
  to   = azapi_resource.cmk_key_vault_crypto_user
}

resource "azapi_resource" "cmk_key_vault_crypto_user" {
  count = local.cmk != null ? 1 : 0

  name      = uuidv5("url", lower("${local.cmk.key_vault_resource_id}/${data.azapi_resource.cmk_identity[0].output.properties.principalId}/key-vault-crypto-user"))
  parent_id = local.cmk.key_vault_resource_id
  type      = var.resource_types.authorization_role_assignments
  body = {
    properties = {
      principalId      = data.azapi_resource.cmk_identity[0].output.properties.principalId
      principalType    = "ServicePrincipal"
      roleDefinitionId = "/subscriptions/${split("/", local.cmk.key_vault_resource_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/12338af0-0e69-4776-bea7-57ae8d297424"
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
      delete = timeouts.value.delete
      read   = timeouts.value.read
      update = timeouts.value.update
    }
  }

  lifecycle {
    ignore_changes = [name]
  }
  depends_on = [azapi_resource.ai_foundry]
}

# Wait for role assignment propagation
resource "time_sleep" "cmk_rbac_wait" {
  count = var.ai_foundry.customer_managed_key != null ? 1 : 0

  create_duration = "60s"
  triggers = {
    assignment_id = azapi_resource.cmk_key_vault_crypto_user[0].id
  }
}

# Update AI Foundry with CMK encryption
resource "azapi_update_resource" "ai_foundry_cmk" {
  count = var.ai_foundry.customer_managed_key != null ? 1 : 0

  resource_id = azapi_resource.ai_foundry.id
  type        = var.resource_types.cognitiveservices_accounts
  body = {
    properties = {
      encryption = {
        keySource = "Microsoft.KeyVault"
        keyVaultProperties = {
          keyVaultUri      = data.azapi_resource.cmk_vault[0].output.properties.vaultUri
          keyName          = local.cmk.key_name
          keyVersion       = local.cmk_version
          identityClientId = data.azapi_resource.cmk_identity[0].output.properties.clientId
        }
      }
    }
  }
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

  depends_on = [
    azapi_resource.ai_foundry,
    time_sleep.cmk_rbac_wait
  ]
}

resource "time_sleep" "ai_foundry_wait" {
  create_duration = "5m"

  depends_on = [azapi_resource.ai_foundry, azapi_update_resource.ai_foundry_cmk]
}
