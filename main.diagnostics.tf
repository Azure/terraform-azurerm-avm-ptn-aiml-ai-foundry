data "azapi_resource_list" "diagnostic_categories" {
  for_each = local.diagnostic_targets

  parent_id = each.value.target_id
  type      = var.resource_types.insights_diagnostic_settings_categories
  response_export_values = {
    categories = "value[].{name: name, kind: properties.categoryType, groups: properties.categoryGroups}"
  }

  lifecycle {
    precondition {
      condition     = length(each.value.log_groups) == 0 || length(each.value.log_categories) == 0
      error_message = "Use log groups or individual categories, not both. Set log_groups = [] when selecting individual categories."
    }
  }
}

moved {
  from = azurerm_monitor_diagnostic_setting.this
  to   = azapi_resource.diagnostic_settings
}

resource "azapi_resource" "diagnostic_settings" {
  for_each = var.diagnostic_settings

  name                 = coalesce(each.value.name, "diag-${local.ai_foundry_name}")
  parent_id            = azapi_resource.ai_foundry.id
  type                 = var.resource_types.insights_diagnostic_settings
  body                 = module.avm_interfaces.diagnostic_settings_azapi_v2["account:${each.key}"].body
  ignore_body_changes  = length(var.ignore_body_changes.insights_diagnostic_settings) > 0 ? var.ignore_body_changes.insights_diagnostic_settings : null
  ignore_null_property = true
  list_unique_id_property = {
    "properties.logs"    = length(each.value.log_groups) > 0 ? "categoryGroup" : "category"
    "properties.metrics" = "category"
  }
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
}

moved {
  from = azurerm_monitor_diagnostic_setting.this_aisearch
  to   = azapi_resource.search_diagnostic_settings
}

resource "azapi_resource" "search_diagnostic_settings" {
  for_each = local.search_diagnostics

  name                 = coalesce(each.value.name, "diag-${basename(each.value.target_id)}")
  parent_id            = each.value.target_id
  type                 = var.resource_types.insights_diagnostic_settings
  body                 = module.avm_interfaces.diagnostic_settings_azapi_v2["search:${each.key}"].body
  ignore_body_changes  = length(var.ignore_body_changes.insights_diagnostic_settings) > 0 ? var.ignore_body_changes.insights_diagnostic_settings : null
  ignore_null_property = true
  list_unique_id_property = {
    "properties.logs"    = length(each.value.log_groups) > 0 ? "categoryGroup" : "category"
    "properties.metrics" = "category"
  }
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
}
