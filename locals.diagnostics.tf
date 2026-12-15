locals {
  search_diagnostics = merge([
    for key, service in var.ai_search_definition : {
      for setting_key, setting in service.diagnostic_settings : "${key}-${setting_key}" => merge(setting, {
        target_id = local.search_ids[key]
      })
    }
  ]...)
  diagnostic_targets = merge(
    { for k, v in var.diagnostic_settings : "account:${k}" => merge(v, { target_id = azapi_resource.ai_foundry.id }) },
    { for k, v in local.search_diagnostics : "search:${k}" => v }
  )
  # Azure returns disabled categories alongside those requested. Match its readback
  # without ignoring later changes to the consumer's enabled categories.
  diagnostic_categories = {
    for k, result in data.azapi_resource_list.diagnostic_categories : k => result.output.categories
  }
  diagnostic_settings = { for k, v in local.diagnostic_targets : k => merge(v, {
    logs = length(v.log_groups) > 0 ? [
      for group in setunion(v.log_groups, toset(flatten([for c in local.diagnostic_categories[k] : coalesce(c.groups, []) if c.kind == "Logs"]))) : {
        category       = null
        category_group = group
        enabled        = contains(v.log_groups, group)
      }
      ] : [
      for category in setunion(v.log_categories, toset([for c in local.diagnostic_categories[k] : c.name if c.kind == "Logs"])) : {
        category       = category
        category_group = null
        enabled        = contains(v.log_categories, category)
      }
    ]
    metrics = [
      for category in setunion(v.metric_categories, toset([for c in local.diagnostic_categories[k] : c.name if c.kind == "Metrics"])) : {
        category = category
        enabled  = contains(v.metric_categories, category)
      }
    ]
  }) }
}
