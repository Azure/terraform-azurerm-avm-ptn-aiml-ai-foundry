moved {
  from = azurerm_private_endpoint.ai_foundry
  to   = azapi_resource.foundry_private_endpoint
}

moved {
  from = azurerm_private_endpoint.pe_aisearch
  to   = azapi_resource.search_private_endpoint
}

# The two former DNS variants were mutually exclusive. Chain the old bindings
# so changing DNS ownership no longer changes the endpoint address.
moved {
  from = azurerm_private_endpoint.unmanaged_ai_foundry
  to   = azurerm_private_endpoint.ai_foundry
}

moved {
  from = azurerm_private_endpoint.unmanaged_pe_aisearch
  to   = azurerm_private_endpoint.pe_aisearch
}

resource "azapi_resource" "foundry_private_endpoint" {
  count = var.create_private_endpoints ? 1 : 0

  location  = coalesce(local.foundry_endpoint.location, local.endpoint_location)
  name      = coalesce(local.foundry_endpoint.name, "pe-${azapi_resource.ai_foundry.name}")
  parent_id = coalesce(local.foundry_endpoint.resource_group_resource_id, local.endpoint_parent_id)
  type      = var.resource_types.network_private_endpoints
  body = {
    properties = {
      subnet                     = { id = local.foundry_subnet_id }
      customNetworkInterfaceName = local.foundry_endpoint.network_interface_name
      privateLinkServiceConnections = [{
        name = "psc-${azapi_resource.ai_foundry.name}"
        properties = {
          privateLinkServiceId = azapi_resource.ai_foundry.id
          groupIds             = ["account"]
        }
      }]
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.network_private_endpoints) > 0 ? var.ignore_body_changes.network_private_endpoints : null
  ignore_null_property   = true
  replace_triggers_refs  = ["properties.subnet.id", "properties.customNetworkInterfaceName", "properties.privateLinkServiceConnections[0].properties.privateLinkServiceId"]
  response_export_values = []
  retry                  = var.retry
  tags                   = var.tags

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
      condition     = local.foundry_subnet_id != null
      error_message = "Provide a private endpoint subnet at the root or in ai_foundry.private_endpoint."
    }
  }
  depends_on = [time_sleep.ai_foundry_wait]
}

resource "azapi_resource" "search_private_endpoint" {
  for_each = local.search_endpoints

  location  = local.endpoint_location
  name      = coalesce(each.value.private_endpoint_name, "${azapi_resource.ai_search[each.key].name}-private-endpoint")
  parent_id = local.endpoint_parent_id
  type      = var.resource_types.network_private_endpoints
  body = {
    properties = {
      subnet                     = { id = var.private_endpoint_subnet_resource_id }
      customNetworkInterfaceName = each.value.private_endpoint_network_interface_name
      privateLinkServiceConnections = [{
        name = "${azapi_resource.ai_search[each.key].name}-private-link-service-connection"
        properties = {
          privateLinkServiceId = azapi_resource.ai_search[each.key].id
          groupIds             = ["searchService"]
        }
      }]
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.network_private_endpoints) > 0 ? var.ignore_body_changes.network_private_endpoints : null
  ignore_null_property   = true
  replace_triggers_refs  = ["properties.subnet.id", "properties.customNetworkInterfaceName", "properties.privateLinkServiceConnections[0].properties.privateLinkServiceId"]
  response_export_values = []
  retry                  = var.retry
  tags                   = var.tags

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
      condition     = var.private_endpoint_subnet_resource_id != null
      error_message = "Provide private_endpoint_subnet_resource_id for Search endpoints."
    }
  }
  depends_on = [module.cosmosdb]
}

resource "azapi_resource" "private_dns_zone_group" {
  for_each = local.endpoint_zone_groups

  name      = each.value.name
  parent_id = each.value.parent_id
  type      = var.resource_types.network_private_endpoints_private_dns_zone_groups
  body = {
    properties = {
      privateDnsZoneConfigs = [for id in each.value.zone_ids : {
        name       = "zone-${sha256(lower(id))}"
        properties = { privateDnsZoneId = id }
      }]
    }
  }
  ignore_body_changes     = length(var.ignore_body_changes.network_private_endpoints_private_dns_zone_groups) > 0 ? var.ignore_body_changes.network_private_endpoints_private_dns_zone_groups : null
  list_unique_id_property = { "properties.privateDnsZoneConfigs" = "name" }
  response_export_values  = []
  retry                   = var.retry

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
