mock_provider "azapi" {
  mock_data "azapi_resource_list" {
    defaults = {
      output = {
        results = [{
          role_name = "Reader"
          id        = "/subscriptions/00000000-0000-0000-0000-000000000001/providers/Microsoft.Authorization/roleDefinitions/acdd72a7-3385-48ef-bd42-f606fba81ae7"
        }]
      }
    }
  }

  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.KeyVault/vaults/foundry-vault"
      output = {
        properties = { vaultUri = "https://foundry-vault.vault.azure.net/" }
      }
    }
  }
  mock_data "azapi_client_config" {
    defaults = {
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }
}

mock_provider "random" {}

variables {
  location         = "australiaeast"
  name             = "foundry-vault"
  parent_id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"
  tenant_id        = "00000000-0000-0000-0000-000000000002"
  enable_telemetry = false
  private_endpoints = {
    vault = {
      resource_group_name           = "network"
      subnet_resource_id            = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/virtualNetworks/vnet/subnets/pe"
      private_dns_zone_resource_ids = ["/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net"]
    }
  }
}

run "vault_with_managed_dns_and_diagnostics" {
  command = apply

  variables {
    public_network_access_enabled = false
    diagnostic_settings = {
      audit = {
        workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/logs"
        logs                  = [{ category = "AuditEvent" }]
      }
    }
    role_assignments = {
      reader = {
        principal_id               = "00000000-0000-0000-0000-000000000003"
        role_definition_id_or_name = "Reader"
      }
    }
  }

  assert {
    condition = (
      azapi_resource.this.body.properties.enableRbacAuthorization &&
      azapi_resource.this.body.properties.enablePurgeProtection &&
      azapi_resource.this.body.properties.publicNetworkAccess == "Disabled" &&
      azapi_resource.role_assignments["reader"].parent_id == output.resource_id &&
      endswith(azapi_resource.role_assignments["reader"].body.properties.roleDefinitionId, "/acdd72a7-3385-48ef-bd42-f606fba81ae7") &&
      azapi_resource.diagnostic_settings["audit"].body.properties.logs[0].category == "AuditEvent"
    )
    error_message = "Vault protection, authorization and diagnostics must be applied at the correct scope."
  }

  assert {
    condition = (
      azapi_resource.private_endpoints["vault"].parent_id == "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/network" &&
      azapi_resource.private_endpoints["vault"].body.properties.privateLinkServiceConnections[0].properties.privateLinkServiceId == output.resource_id &&
      azapi_resource.private_dns_zone_groups["vault"].body.properties.privateDnsZoneConfigs[0].properties.privateDnsZoneId == one(var.private_endpoints.vault.private_dns_zone_resource_ids)
    )
    error_message = "The endpoint must use its own resource group and the supplied private DNS zone."
  }
  providers = {
    azapi  = azapi
    random = random
  }
}

run "externally_managed_dns" {
  command = apply

  variables {
    private_endpoints_manage_dns_zone_group = false
  }

  assert {
    condition     = length(azapi_resource.private_endpoints) == 1 && length(azapi_resource.private_dns_zone_groups) == 0
    error_message = "External DNS ownership must not suppress endpoint creation."
  }
  providers = {
    azapi  = azapi
    random = random
  }
}
