mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
      tenant_id                = "00000000-0000-0000-0000-000000000002"
    }
  }
  mock_data "azapi_resource_list" {
    defaults = {
      output = {
        categories = [
          { name = "Audit", kind = "Logs", groups = ["allLogs", "audit"] },
          { name = "RequestResponse", kind = "Logs", groups = ["allLogs"] },
          { name = "AllMetrics", kind = "Metrics", groups = null }
        ]
        results = [{
          role_name = "Reader"
          id        = "/providers/Microsoft.Authorization/roleDefinitions/acdd72a7-3385-48ef-bd42-f606fba81ae7"
        }]
      }
    }
  }
}
mock_provider "random" {}
mock_provider "time" {}

override_resource {
  target = azapi_resource.search_private_endpoint
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/privateEndpoints/pe-index"
  }
}
override_resource {
  target = azapi_resource.foundry_private_endpoint
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/privateEndpoints/pe-foundry"
  }
}

override_module {
  target = module.avm_utl_regions
  outputs = {
    regions = [{ name = "eastus", display_name = "East US", paired_region_name = "westus" }]
  }
}
override_resource {
  target = azapi_resource.ai_foundry
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.CognitiveServices/accounts/foundry"
  }
}
override_resource {
  target = azapi_resource.ai_search
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Search/searchServices/index"
  }
}

variables {
  base_name                  = "testaz"
  location                   = "eastus"
  resource_group_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"
  enable_telemetry           = false
  ai_projects                = {}
}

run "regional_endpoints_and_zone_ownership" {
  command = apply

  variables {
    create_byor                              = true
    create_private_endpoints                 = true
    private_endpoint_resource_group_name     = "network"
    private_endpoint_resource_group_location = "westus"
    private_endpoint_subnet_resource_id      = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/hub/subnets/pe"
    ai_foundry = {
      name = "foundry"
      private_endpoint = {
        name                             = "pe-ai"
        network_interface_name           = "nic-ai"
        unmanaged_dns_zone_group_enabled = true
        private_dns_zone_resource_ids    = ["/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/privateDnsZones/privatelink.openai.azure.com"]
      }
    }
    ai_search_definition = {
      primary = {
        name                                    = "index"
        private_endpoint_name                   = "pe-index"
        private_endpoint_network_interface_name = "nic-index"
        private_dns_zone_resource_ids           = ["/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/privateDnsZones/privatelink.search.windows.net"]
      }
    }
  }

  assert {
    condition = (
      azapi_resource.foundry_private_endpoint[0].parent_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network" &&
      azapi_resource.foundry_private_endpoint[0].location == "westus" &&
      azapi_resource.foundry_private_endpoint[0].name == "pe-ai" &&
      azapi_resource.foundry_private_endpoint[0].body.properties.customNetworkInterfaceName == "nic-ai" &&
      azapi_resource.search_private_endpoint["primary"].name == "pe-index" &&
      azapi_resource.search_private_endpoint["primary"].body.properties.customNetworkInterfaceName == "nic-index"
    )
    error_message = "Endpoint names, NIC names and VNet region must not be derived from the service when overridden."
  }
  assert {
    condition = (
      length(azapi_resource.private_dns_zone_group) == 1 &&
      azapi_resource.private_dns_zone_group["search:primary"].parent_id == azapi_resource.search_private_endpoint["primary"].id &&
      azapi_resource.private_dns_zone_group["search:primary"].body.properties.privateDnsZoneConfigs[0].properties.privateDnsZoneId == var.ai_search_definition["primary"].private_dns_zone_resource_ids[0]
    )
    error_message = "Leave policy-managed Foundry DNS alone while managing Search DNS."
  }
}

run "legacy_account_endpoint_defaults" {
  command   = apply
  state_key = "legacy-endpoint"

  variables {
    create_private_endpoints            = true
    private_endpoint_subnet_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/spoke/subnets/pe"
    ai_foundry = {
      name = "foundry"
      private_dns_zone_resource_ids = [
        "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateDnsZones/privatelink.openai.azure.com",
        "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateDnsZones/privatelink.cognitiveservices.azure.com"
      ]
    }
  }
  assert {
    condition = (
      azapi_resource.foundry_private_endpoint[0].name == "pe-foundry" &&
      azapi_resource.foundry_private_endpoint[0].body.properties.customNetworkInterfaceName == null &&
      azapi_resource.foundry_private_endpoint[0].body.properties.privateLinkServiceConnections[0].name == "psc-foundry" &&
      azapi_resource.private_dns_zone_group["foundry"].name == "pe-foundry-dns" &&
      toset([for config in azapi_resource.private_dns_zone_group["foundry"].body.properties.privateDnsZoneConfigs : config.properties.privateDnsZoneId]) == toset(var.ai_foundry.private_dns_zone_resource_ids)
    )
    error_message = "Existing configurations must preserve endpoint, connection and group names and all zone IDs without forcing a NIC rename."
  }
}

run "account_and_existing_search_diagnostics" {
  command   = apply
  state_key = "diagnostics"

  variables {
    ai_foundry = { name = "foundry" }
    diagnostic_settings = {
      logs = { workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/logs" }
    }
    ai_search_definition = {
      existing = {
        existing_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Search/searchServices/existing"
        diagnostic_settings = {
          logs = {
            workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/logs"
            log_groups            = []
            log_categories        = ["Audit"]
          }
        }
        role_assignments = {
          read = {
            principal_id                     = "00000000-0000-0000-0000-000000000003"
            role_definition_id_or_name       = "Reader"
            skip_service_principal_aad_check = true
          }
        }
      }
    }
  }
  assert {
    condition = (
      { for log in azapi_resource.diagnostic_settings["logs"].body.properties.logs : log.categoryGroup => log.enabled } == { allLogs = true, audit = false } &&
      { for log in azapi_resource.search_diagnostic_settings["existing-logs"].body.properties.logs : log.category => log.enabled } == { Audit = true, RequestResponse = false } &&
      azapi_resource.search_diagnostic_settings["existing-logs"].parent_id == var.ai_search_definition["existing"].existing_resource_id &&
      azapi_resource.search_role_assignments["existing-read"].parent_id == var.ai_search_definition["existing"].existing_resource_id &&
      azapi_resource.search_role_assignments["existing-read"].body.properties.principalType == "ServicePrincipal"
    )
    error_message = "Preserve independent diagnostic selections and scope Search grants to the supplied service ID."
  }
}

run "latest_key_version_from_arm" {
  command   = apply
  state_key = "cmk"

  variables {
    ai_foundry = {
      customer_managed_key = {
        key_vault_resource_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.KeyVault/vaults/foundry"
        key_name                           = "encryption"
        user_assigned_identity_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/cmk"
      }
    }
  }
  override_data {
    target = data.azapi_resource.cmk_vault
    values = { output = { properties = { vaultUri = "https://foundry.vault.azure.net/" } } }
  }
  override_data {
    target = data.azapi_resource.cmk_key
    values = { output = { properties = { keyUriWithVersion = "https://foundry.vault.azure.net/keys/encryption/00000000000000000000000000000001" } } }
  }
  override_data {
    target = data.azapi_resource.cmk_identity
    values = { output = { properties = { principalId = "00000000-0000-0000-0000-000000000003", clientId = "00000000-0000-0000-0000-000000000004" } } }
  }
  assert {
    condition = (
      azapi_resource.cmk_key_vault_crypto_user[0].body.properties.principalId == "00000000-0000-0000-0000-000000000003" &&
      azapi_update_resource.ai_foundry_cmk[0].body.properties.encryption.keyVaultProperties.identityClientId == "00000000-0000-0000-0000-000000000004" &&
      azapi_update_resource.ai_foundry_cmk[0].body.properties.encryption.keyVaultProperties.keyVersion == "00000000000000000000000000000001" &&
      output.ai_foundry_encryption_status.key_version == "00000000000000000000000000000001"
    )
    error_message = "Use the identity principal for RBAC, the client ID for encryption and the ARM key version for the account and output."
  }
}
