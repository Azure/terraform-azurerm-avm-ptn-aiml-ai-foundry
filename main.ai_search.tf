#Moving AI_search to it's own file since we're basically creating a resource module for it.

resource "azapi_resource" "ai_search" {
  for_each = { for k, v in var.ai_search_definition : k => v if v.existing_resource_id == null && var.create_byor == true }

  location  = var.location
  name      = try(each.value.name, null) != null ? each.value.name : (try(var.base_name, null) != null ? "${var.base_name}-${each.key}-ai-foundry-ai-search-${random_string.resource_token.result}" : "${each.key}-ai-foundry-ai-search-${random_string.resource_token.result}")
  parent_id = var.resource_group_resource_id
  type      = var.resource_types.search_search_services
  body = {
    sku = {
      name = each.value.sku
    }

    identity = {
      type = "SystemAssigned"
    }

    properties = merge(
      {
        replicaCount   = each.value.replica_count
        partitionCount = each.value.partition_count
        hostingMode    = each.value.hosting_mode
        semanticSearch = each.value.semantic_search

        # Identity-related controls
        disableLocalAuth = each.value.local_authentication_enabled ? false : true #inverted logic to match the variable definition

        # Networking-related controls
        publicNetworkAccess = local.ai_search_public_network_access[each.key]
        networkRuleSet = merge(
          {
            bypass = each.value.network_rule_set.bypass
          },
          length(each.value.network_rule_set.ip_rules) > 0 ? {
            ipRules = [for ip in each.value.network_rule_set.ip_rules : { value = ip }]
          } : {}
        )
      },
      each.value.local_authentication_enabled ? {
        authOptions = {
          aadOrApiKey = {
            aadAuthFailureMode = "http401WithBearerChallenge"
          }
        }
      } : {}
    )
  }
  ignore_body_changes       = length(var.ignore_body_changes.search_search_services) > 0 ? var.ignore_body_changes.search_search_services : null
  response_export_values    = []
  retry                     = var.retry
  schema_validation_enabled = true
  tags                      = each.value.tags

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = timeouts.value.create
      read   = timeouts.value.read
      update = timeouts.value.update
      delete = timeouts.value.delete
    }
  }
}
