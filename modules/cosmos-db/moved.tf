moved {
  from = azurerm_cosmosdb_account.this
  to   = azapi_resource.this
}

moved {
  from = azurerm_role_assignment.this
  to   = azapi_resource.role_assignments
}

moved {
  from = azurerm_monitor_diagnostic_setting.this
  to   = azapi_resource.diagnostic_settings
}

# The previous module selected one of two mutually exclusive endpoint addresses.
moved {
  from = azurerm_private_endpoint.this_unmanaged_dns_zone_groups
  to   = azurerm_private_endpoint.this_managed_dns_zone_groups
}

moved {
  from = azurerm_private_endpoint.this_managed_dns_zone_groups
  to   = azapi_resource.private_endpoints
}
