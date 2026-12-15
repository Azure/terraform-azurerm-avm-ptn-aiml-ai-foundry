locals {
  endpoint_parent_id = var.private_endpoint_resource_group_name == null ? var.resource_group_resource_id : "/subscriptions/${split("/", var.resource_group_resource_id)[2]}/resourceGroups/${var.private_endpoint_resource_group_name}"
  endpoint_location  = coalesce(var.private_endpoint_resource_group_location, var.location)
  foundry_endpoint   = var.ai_foundry.private_endpoint
  foundry_subnet_id  = local.foundry_endpoint.subnet_resource_id != null ? local.foundry_endpoint.subnet_resource_id : var.private_endpoint_subnet_resource_id
  foundry_zone_ids   = coalesce(local.foundry_endpoint.private_dns_zone_resource_ids, var.ai_foundry.private_dns_zone_resource_ids)
  search_endpoints = {
    for key, service in var.ai_search_definition : key => service
    if var.create_private_endpoints && var.create_byor && service.existing_resource_id == null
  }
  search_zone_ids = {
    for key, service in local.search_endpoints :
    key => coalesce(service.private_dns_zone_resource_ids, service.private_dns_zone_resource_id[*])
  }
  endpoint_zone_groups = merge(
    { for endpoint in azapi_resource.foundry_private_endpoint : "foundry" => {
      parent_id = endpoint.id
      name      = "${endpoint.name}-dns"
      zone_ids  = local.foundry_zone_ids
    } if var.private_endpoints_manage_dns_zone_groups && !local.foundry_endpoint.unmanaged_dns_zone_group_enabled && length(local.foundry_zone_ids) > 0 },
    { for key, endpoint in azapi_resource.search_private_endpoint : "search:${key}" => {
      parent_id = endpoint.id
      name      = "${azapi_resource.ai_search[key].name}-dns-config"
      zone_ids  = local.search_zone_ids[key]
    } if var.private_endpoints_manage_dns_zone_groups && length(local.search_zone_ids[key]) > 0 }
  )
}
