module "avm_utl_regions" {
  source  = "Azure/avm-utl-regions/azurerm"
  version = "0.15.0"

  location         = var.location
  enable_telemetry = var.enable_telemetry
}

module "key_vault" {
  source   = "./modules/key-vault"
  for_each = { for k, v in var.key_vault_definition : k => v if v.existing_resource_id == null && var.create_byor == true }

  location                        = var.location
  name                            = try(each.value.name, null) != null ? each.value.name : (try(var.base_name, null) != null ? "${var.base_name}-kv-${random_string.resource_token.result}" : "kv-fndry-${random_string.resource_token.result}")
  parent_id                       = var.resource_group_resource_id
  tenant_id                       = coalesce(each.value.tenant_id, data.azapi_client_config.current.tenant_id)
  diagnostic_settings             = local.byor_diagnostic_settings.key_vault[each.key]
  enable_telemetry                = var.enable_telemetry
  enabled_for_deployment          = true
  enabled_for_disk_encryption     = true
  enabled_for_template_deployment = true
  ignore_body_changes             = var.ignore_body_changes.keyvault_vaults
  network_acls                    = each.value.network_acls
  private_endpoints = var.create_private_endpoints ? {
    "vault" = {
      location                      = coalesce(var.private_endpoint_resource_group_location, var.location)
      name                          = each.value.private_endpoint_name
      network_interface_name        = each.value.private_endpoint_network_interface_name
      private_dns_zone_resource_ids = coalesce(each.value.private_dns_zone_resource_ids, each.value.private_dns_zone_resource_id[*])
      resource_group_name           = var.private_endpoint_resource_group_name
      subnet_resource_id            = var.private_endpoint_subnet_resource_id
      subresource_name              = "vault"
    }
  } : {}
  private_endpoints_manage_dns_zone_group = var.private_endpoints_manage_dns_zone_groups
  public_network_access_enabled           = each.value.public_network_access_enabled != null ? each.value.public_network_access_enabled : (var.create_private_endpoints ? false : true)
  resource_types                          = var.resource_types.keyvault_vaults
  retry                                   = var.retry
  role_assignments                        = each.value.role_assignments
  sku_name                                = each.value.sku
  tags                                    = merge(var.tags, each.value.tags)
  timeouts                                = var.timeouts
}

module "storage_account" {
  source   = "Azure/avm-res-storage-storageaccount/azurerm"
  version  = "0.11.0"
  for_each = { for k, v in var.storage_account_definition : k => v if v.existing_resource_id == null && var.create_byor == true }

  location         = var.location
  name             = local.storage_account_names[each.key]
  parent_id        = var.resource_group_resource_id
  access_tier      = each.value.access_tier
  account_kind     = each.value.account_kind
  account_sku_name = "${each.value.account_tier}_${each.value.account_replication_type}"
  # Storage account scope supports metrics only. Logs belong to the individual services.
  diagnostic_settings_storage_account = {
    for id, setting in each.value.diagnostic_settings_storage_account : id => merge(setting, {
      name    = coalesce(setting.name, "diag-${id}")
      metrics = [for category in setting.metric_categories : { category = category }]
    })
  }
  enable_telemetry = var.enable_telemetry
  network_rules    = local.storage_account_network_rules[each.key]
  private_endpoints = var.create_private_endpoints ? {
    for endpoint in each.value.endpoints :
    endpoint.type => {
      location                        = coalesce(var.private_endpoint_resource_group_location, var.location)
      name                            = coalesce(endpoint.private_endpoint_name, "${local.storage_account_names[each.key]}-${endpoint.type}-pe")
      network_interface_name          = endpoint.private_endpoint_network_interface_name
      private_dns_zone_resource_ids   = coalesce(endpoint.private_dns_zone_resource_ids, endpoint.private_dns_zone_resource_id[*])
      private_service_connection_name = "pse-${local.storage_account_names[each.key]}"
      resource_group_name             = var.private_endpoint_resource_group_name
      subnet_resource_id              = var.private_endpoint_subnet_resource_id
      subresource_name                = endpoint.type
      tags                            = merge(var.tags, each.value.tags)
    }
  } : {}
  private_endpoints_manage_dns_zone_group = var.private_endpoints_manage_dns_zone_groups
  public_network_access_enabled           = each.value.public_network_access_enabled != null ? each.value.public_network_access_enabled : (var.create_private_endpoints ? false : true)
  retry                                   = var.retry
  role_assignments                        = each.value.role_assignments
  shared_access_key_enabled               = each.value.shared_access_key_enabled
  tags                                    = merge(var.tags, each.value.tags)
  timeouts                                = var.timeouts
}

module "cosmosdb" {
  source   = "./modules/cosmos-db"
  for_each = { for k, v in var.cosmosdb_definition : k => v if v.existing_resource_id == null && var.create_byor == true }

  location                              = var.location
  name                                  = try(each.value.name, null) != null ? each.value.name : (try(var.base_name, null) != null ? "${var.base_name}-${each.key}-foundry-cosmosdb-${random_string.resource_token.result}" : "${each.key}-foundry-cosmosdb-${random_string.resource_token.result}")
  parent_id                             = var.resource_group_resource_id
  analytical_storage_config             = each.value.analytical_storage_config
  analytical_storage_enabled            = each.value.analytical_storage_enabled
  automatic_failover_enabled            = each.value.automatic_failover_enabled
  backup                                = each.value.backup
  capabilities                          = each.value.capabilities
  capacity                              = each.value.capacity
  consistency_policy                    = each.value.consistency_policy
  cors_rule                             = each.value.cors_rule
  diagnostic_settings                   = local.byor_diagnostic_settings.cosmosdb[each.key]
  enable_telemetry                      = var.enable_telemetry
  geo_locations                         = local.cosmosdb_secondary_regions[each.key]
  ignore_body_changes                   = var.ignore_body_changes.documentdb_database_accounts
  ip_range_filter                       = each.value.ip_range_filter
  local_authentication_disabled         = each.value.local_authentication_disabled
  multiple_write_locations_enabled      = each.value.multiple_write_locations_enabled
  network_acl_bypass_for_azure_services = each.value.network_acl_bypass_for_azure_services
  network_acl_bypass_resource_ids       = each.value.network_acl_bypass_resource_ids
  partition_merge_enabled               = each.value.partition_merge_enabled
  private_endpoints = var.create_private_endpoints ? {
    "sql" = {
      location                      = coalesce(var.private_endpoint_resource_group_location, var.location)
      name                          = each.value.private_endpoint_name
      network_interface_name        = each.value.private_endpoint_network_interface_name
      private_dns_zone_resource_ids = coalesce(each.value.private_dns_zone_resource_ids, each.value.private_dns_zone_resource_id[*])
      resource_group_name           = var.private_endpoint_resource_group_name
      subnet_resource_id            = var.private_endpoint_subnet_resource_id
      subresource_name              = "Sql"
    }
  } : {}
  private_endpoints_manage_dns_zone_group = var.private_endpoints_manage_dns_zone_groups
  public_network_access_enabled           = each.value.public_network_access_enabled
  resource_types                          = var.resource_types.documentdb_database_accounts
  retry                                   = var.retry
  role_assignments                        = each.value.role_assignments
  tags                                    = merge(var.tags, each.value.tags)
  timeouts                                = var.timeouts
  virtual_network_rules                   = each.value.virtual_network_rules
}
