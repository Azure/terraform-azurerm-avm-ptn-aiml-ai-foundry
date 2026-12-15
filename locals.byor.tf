locals {
  paired_region       = one([for region in module.avm_utl_regions.regions : region.paired_region_name if contains([lower(region.name), lower(region.display_name)], lower(var.location))])
  resource_group_name = basename(var.resource_group_resource_id)
  cosmosdb_secondary_regions = {
    for key, account in var.cosmosdb_definition : key => length(account.secondary_regions) > 0 ? account.secondary_regions : concat(
      [{ location = var.location, zone_redundant = false, failover_priority = 0 }],
      local.paired_region == null ? [] : [{ location = local.paired_region, zone_redundant = false, failover_priority = 1 }]
    )
  }

  # Preserve the public category-based inputs while the dependencies use AVM diagnostics v2.
  byor_diagnostic_settings = {
    for kind, definitions in {
      key_vault = var.key_vault_definition
      cosmosdb  = var.cosmosdb_definition
      } : kind => {
      for key, definition in definitions : key => {
        for id, setting in definition.diagnostic_settings : id => merge(setting, {
          logs = concat(
            [for category in setting.log_categories : { category = category }],
            [for group in setting.log_groups : { category_group = group } if length(setting.log_categories) == 0]
          )
          metrics = [for category in setting.metric_categories : { category = category }]
        })
      }
    }
  }
  storage_account_names = {
    for k, v in var.storage_account_definition : k => coalesce(v.name, "${var.base_name == null ? "" : local.base_name_storage}${lower(k)}fndrysa${random_string.resource_token.result}")
  }
  storage_account_network_rules = { for k, v in var.storage_account_definition : k => (
    v.network_rules != null ? v.network_rules : (var.create_private_endpoints ? {
      bypass                     = ["AzureServices"]
      default_action             = "Deny"
      ip_rules                   = []
      virtual_network_subnet_ids = []
      private_link_access        = null
    } : null)
  ) }
}
