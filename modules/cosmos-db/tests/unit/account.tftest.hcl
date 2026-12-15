mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }
}

mock_provider "random" {}

variables {
  location         = "australiaeast"
  name             = "foundry-cosmos"
  parent_id        = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"
  enable_telemetry = false
}

run "account_access_and_replicas" {
  command = apply

  variables {
    geo_locations = [
      { location = "australiaeast", failover_priority = 0 },
      { location = "australiasoutheast", failover_priority = 1, zone_redundant = false }
    ]
    virtual_network_rules = [{
      subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/vnet/subnets/allowed"
    }]
    private_endpoints = {
      sql = {
        name                   = "custom-pe"
        network_interface_name = "custom-nic"
        location               = "australiasoutheast"
        subnet_resource_id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/vnet/subnets/pe"
      }
    }
  }

  assert {
    condition = (
      output.local_authentication_disabled &&
      azapi_resource.this.body.properties.disableKeyBasedMetadataWriteAccess &&
      azapi_resource.this.body.properties.publicNetworkAccess == "Disabled" &&
      azapi_resource.this.body.properties.isVirtualNetworkFilterEnabled &&
      azapi_resource.this.body.properties.locations[0].locationName == "Australia East" &&
      azapi_resource.this.body.properties.locations[1].locationName == "Australia Southeast" &&
      azapi_resource.this.body.properties.locations[1].failoverPriority == 1 &&
      !azapi_resource.this.body.properties.locations[1].isZoneRedundant
    )
    error_message = "Account network controls, authentication and failover regions must reach ARM."
  }

  assert {
    condition = (
      azapi_resource.private_endpoints["sql"].name == "custom-pe" &&
      azapi_resource.private_endpoints["sql"].location == "australiasoutheast" &&
      azapi_resource.private_endpoints["sql"].body.properties.customNetworkInterfaceName == "custom-nic" &&
      azapi_resource.private_endpoints["sql"].body.properties.privateLinkServiceConnections[0].properties.groupIds[0] == "Sql" &&
      length(azapi_resource.private_dns_zone_groups) == 0
    )
    error_message = "Private endpoints must honor overrides without creating an empty DNS zone group."
  }
  providers = {
    azapi  = azapi
    random = random
  }
}

run "customer_managed_key_and_periodic_backup" {
  command = apply

  assert {
    condition     = one(azapi_resource.this.body.properties.locations).locationName == "Australia East"
    error_message = "The default replica must use the display name returned by Cosmos DB on refresh."
  }

  variables {
    backup = { type = "Periodic", retention_in_hours = 24 }
    customer_managed_key = {
      key_vault_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.KeyVault/vaults/test-vault"
      key_name              = "cmk"
      user_assigned_identity = {
        resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test-id"
      }
    }
  }

  assert {
    condition = (
      azapi_resource.this.body.properties.defaultIdentity == "UserAssignedIdentity=${var.customer_managed_key.user_assigned_identity.resource_id}" &&
      azapi_resource.this.body.properties.keyVaultKeyUri == "https://test-vault.vault.azure.net/keys/cmk" &&
      azapi_resource.this.body.properties.backupPolicy.periodicModeProperties.backupRetentionIntervalInHours == 24
    )
    error_message = "Encryption must use the supplied identity and vault, and periodic backups must retain the configured recovery window."
  }
  providers = {
    azapi  = azapi
    random = random
  }
}
