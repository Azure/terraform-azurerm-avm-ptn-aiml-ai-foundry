module "regions" {
  source  = "Azure/avm-utl-regions/azurerm"
  version = "0.15.0"

  location         = var.location
  enable_telemetry = var.enable_telemetry
}

resource "azapi_resource" "this" {
  location  = var.location
  name      = var.name
  parent_id = var.parent_id
  type      = var.resource_types.documentdb_database_accounts
  body = {
    kind = "GlobalDocumentDB"
    properties = {
      databaseAccountOfferType           = "Standard"
      defaultIdentity                    = var.customer_managed_key == null ? null : "UserAssignedIdentity=${var.customer_managed_key.user_assigned_identity.resource_id}"
      keyVaultKeyUri                     = var.customer_managed_key == null ? null : coalesce(module.avm_interfaces.customer_managed_key_azapi.key_uri, module.avm_interfaces.customer_managed_key_azapi.versionless_key_uri)
      disableKeyBasedMetadataWriteAccess = true
      disableLocalAuth                   = var.local_authentication_disabled
      enableAnalyticalStorage            = var.analytical_storage_enabled
      enableAutomaticFailover            = var.automatic_failover_enabled
      enableMultipleWriteLocations       = var.multiple_write_locations_enabled
      enablePartitionMerge               = var.partition_merge_enabled
      minimalTlsVersion                  = "Tls12"
      publicNetworkAccess                = var.public_network_access_enabled ? "Enabled" : "Disabled"
      networkAclBypass                   = var.network_acl_bypass_for_azure_services ? "AzureServices" : "None"
      networkAclBypassResourceIds        = var.network_acl_bypass_resource_ids
      isVirtualNetworkFilterEnabled      = length(var.virtual_network_rules) > 0
      ipRules                            = [for ip in var.ip_range_filter : { ipAddressOrRange = trimspace(ip) }]
      virtualNetworkRules                = [for rule in var.virtual_network_rules : { id = rule.subnet_id, ignoreMissingVNetServiceEndpoint = false }]
      capabilities                       = var.capabilities
      capacity                           = { totalThroughputLimit = var.capacity.total_throughput_limit }
      analyticalStorageConfiguration     = var.analytical_storage_config == null ? null : { schemaType = var.analytical_storage_config.schema_type }
      backupPolicy = merge(
        { type = var.backup.type },
        var.backup.type == "Continuous" ? { continuousModeProperties = { tier = var.backup.tier } } : {},
        var.backup.type == "Periodic" ? {
          periodicModeProperties = {
            backupIntervalInMinutes        = var.backup.interval_in_minutes
            backupRetentionIntervalInHours = var.backup.retention_in_hours
            backupStorageRedundancy        = var.backup.storage_redundancy
          }
        } : {}
      )
      consistencyPolicy = {
        defaultConsistencyLevel = var.consistency_policy.consistency_level
        maxIntervalInSeconds    = var.consistency_policy.consistency_level == "BoundedStaleness" ? var.consistency_policy.max_interval_in_seconds : null
        maxStalenessPrefix      = var.consistency_policy.consistency_level == "BoundedStaleness" ? var.consistency_policy.max_staleness_prefix : null
      }
      cors = [for rule in var.cors_rule[*] : {
        allowedHeaders  = join(",", rule.allowed_headers)
        allowedMethods  = join(",", rule.allowed_methods)
        allowedOrigins  = join(",", rule.allowed_origins)
        exposedHeaders  = join(",", rule.exposed_headers)
        maxAgeInSeconds = rule.max_age_in_seconds
      }]
      locations = [for region in local.replicas : {
        locationName     = lookup(local.region_display_names, lower(region.location), region.location)
        failoverPriority = region.failover_priority
        isZoneRedundant  = region.zone_redundant
      }]
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.documentdb_database_accounts) > 0 ? var.ignore_body_changes.documentdb_database_accounts : null
  ignore_null_property   = true
  replace_triggers_refs  = ["kind"]
  response_export_values = []
  retry                  = var.retry
  tags                   = var.tags

  dynamic "identity" {
    for_each = var.customer_managed_key[*]

    content {
      type         = "UserAssigned"
      identity_ids = [identity.value.user_assigned_identity.resource_id]
    }
  }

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
    precondition {
      condition     = !(var.analytical_storage_enabled && var.partition_merge_enabled)
      error_message = "Analytical storage and partition merge cannot both be enabled."
    }
    precondition {
      condition     = var.backup.type != "Continuous" || !var.multiple_write_locations_enabled
      error_message = "Continuous backup and multiple write locations cannot both be enabled."
    }
  }
}
