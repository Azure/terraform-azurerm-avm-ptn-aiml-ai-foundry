mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      tenant_id                = "00000000-0000-0000-0000-000000000003"
      object_id                = "00000000-0000-0000-0000-000000000002"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
    }
  }
}

mock_provider "random" {}

mock_provider "time" {}

override_module {
  target = module.avm_utl_regions
  outputs = {
    regions = [{
      name               = "australiaeast"
      display_name       = "Australia East"
      paired_region_name = "australiasoutheast"
    }]
  }
}

override_resource {
  target = azapi_resource.ai_foundry
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.CognitiveServices/accounts/test-foundry"
    output = {
      properties = { endpoint = "https://test-foundry.cognitiveservices.azure.com/" }
      identity   = { principalId = "00000000-0000-0000-0000-000000000010" }
    }
  }
}

variables {
  base_name                  = "testauth"
  location                   = "australiaeast"
  resource_group_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"
  enable_telemetry           = false
  create_byor                = true
  create_private_endpoints   = false
  ai_foundry = {
    name                    = "test-foundry"
    create_ai_agent_service = false
  }
}

run "sql_account_without_databases_disables_local_authentication" {
  command = apply

  variables {
    cosmosdb_definition = {
      default = { name = "test-cosmos-default" }
      disabled = {
        name                          = "test-cosmos-disabled"
        local_authentication_disabled = true
      }
      enabled = {
        name                          = "test-cosmos-enabled"
        local_authentication_disabled = false
      }
    }
  }

  assert {
    condition = (
      length(module.cosmosdb) == 3 &&
      module.cosmosdb["default"].local_authentication_disabled == true &&
      module.cosmosdb["disabled"].local_authentication_disabled == true &&
      module.cosmosdb["enabled"].local_authentication_disabled == false
    )
    error_message = "The root must forward both explicit authentication values and its secure default to the Cosmos DB child, including accounts with no SQL databases."
  }
  assert {
    condition = alltrue([
      for key, account in module.cosmosdb :
      account.name == var.cosmosdb_definition[key].name
    ])
    error_message = "Each root definition must configure its own Cosmos DB child instance."
  }
}

run "standalone_cosmosdb_disables_local_authentication" {
  command = apply

  module {
    source = "./modules/cosmos-db"
  }

  variables {
    name                          = "test-cosmos"
    parent_id                     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"
    local_authentication_disabled = true
  }

  providers = {
    azapi  = azapi
    random = random
  }

  assert {
    condition     = output.local_authentication_disabled == true
    error_message = "The standalone account must retain its secure SQL API configuration."
  }
}

run "managed_dependencies_translate_legacy_diagnostics" {
  command = apply

  override_resource {
    target = module.key_vault["vault"].azapi_resource.this
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.KeyVault/vaults/test-vault"
      output = {
        properties = { vaultUri = "https://test-vault.vault.azure.net/" }
      }
    }
  }

  override_resource {
    target = module.cosmosdb["sql"].azapi_resource.this
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.DocumentDB/databaseAccounts/test-cosmos"
    }
  }

  override_resource {
    target = module.storage_account["sa"].azapi_resource.this
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/foundrytestsa"
    }
  }

  variables {
    key_vault_definition = {
      vault = {
        name = "test-vault"
        diagnostic_settings = {
          audit = {
            workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/logs"
            log_categories        = ["AuditEvent"]
          }
        }
      }
    }
    cosmosdb_definition = {
      sql = {
        name = "test-cosmos"
        diagnostic_settings = {
          db = {
            workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/logs"
            metric_categories     = ["Requests", "SLI"]
          }
        }
      }
    }
    storage_account_definition = {
      sa = {
        name                     = "foundrytestsa"
        account_replication_type = "LRS"
        diagnostic_settings_storage_account = {
          storage = {
            workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/logs"
            metric_categories     = ["Transaction"]
          }
        }
      }
    }
  }

  assert {
    condition = (
      one(local.byor_diagnostic_settings.key_vault.vault.audit.logs).category == "AuditEvent" &&
      one(local.byor_diagnostic_settings.cosmosdb.sql.db.logs).category_group == "allLogs" &&
      toset(local.byor_diagnostic_settings.cosmosdb.sql.db.metrics[*].category) == toset(["Requests", "SLI"]) &&
      module.storage_account["sa"].resource.body.sku.name == "Standard_LRS"
    )
    error_message = "Explicit log categories must replace default groups and each account must retain its selected metrics and SKU."
  }
}

run "telemetry_enabled_preserves_wildcard_delete" {
  command = plan

  variables {
    enable_telemetry = true
  }

  assert {
    condition = (
      length(azapi_resource.ai_foundry.delete_headers) == 1 &&
      azapi_resource.ai_foundry.delete_headers["If-Match"] == "*"
    )
    error_message = "Telemetry must not replace the wildcard deletion precondition or add obsolete custom request headers."
  }
}
