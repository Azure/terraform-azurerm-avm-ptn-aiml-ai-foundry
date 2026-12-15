variable "ignore_body_changes" {
  type = object({
    authorization_locks                               = optional(list(string), [])
    authorization_role_assignments                    = optional(list(string), [])
    insights_diagnostic_settings                      = optional(list(string), [])
    documentdb_database_accounts                      = optional(list(string), [])
    network_private_endpoints                         = optional(list(string), [])
    network_private_endpoints_private_dns_zone_groups = optional(list(string), [])
  })
  default     = {}
  description = <<DESCRIPTION
Body-relative paths in dot notation. Ignored configuration is not sent to Azure until the path is removed. Changes take effect only after apply.

- `authorization_locks` - Paths on endpoint locks.
- `authorization_role_assignments` - Paths on role assignments.
- `insights_diagnostic_settings` - Paths on diagnostic settings.
- `documentdb_database_accounts` - Paths on the Cosmos DB account.
- `network_private_endpoints` - Paths on private endpoints.
- `network_private_endpoints_private_dns_zone_groups` - Paths on private DNS zone groups.
DESCRIPTION
  nullable    = false
}

variable "resource_types" {
  type = object({
    authorization_locks                               = optional(string, "Microsoft.Authorization/locks@2020-05-01")
    authorization_role_assignments                    = optional(string, "Microsoft.Authorization/roleAssignments@2022-04-01")
    insights_diagnostic_settings                      = optional(string, "Microsoft.Insights/diagnosticSettings@2021-05-01-preview")
    documentdb_database_accounts                      = optional(string, "Microsoft.DocumentDB/databaseAccounts@2025-10-15")
    network_private_endpoints                         = optional(string, "Microsoft.Network/privateEndpoints@2025-05-01")
    network_private_endpoints_private_dns_zone_groups = optional(string, "Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2025-05-01")
  })
  default     = {}
  description = <<DESCRIPTION
AzAPI resource types and API versions.

- `authorization_locks` - Private endpoint locks.
- `authorization_role_assignments` - Role assignments on the resource or endpoints.
- `insights_diagnostic_settings` - Diagnostic settings.
- `documentdb_database_accounts` - The Cosmos DB account.
- `network_private_endpoints` - Private endpoints.
- `network_private_endpoints_private_dns_zone_groups` - Private DNS zone groups.
DESCRIPTION
  nullable    = false
}

variable "retry" {
  type = object({
    error_message_regex  = optional(list(string))
    interval_seconds     = optional(number)
    max_interval_seconds = optional(number)
  })
  default     = null
  description = "Retry on errors matching error_message_regex, starting at interval_seconds up to max_interval_seconds."
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default     = null
  description = "AzAPI create, read, update and delete operation timeouts as Go durations, such as 30m."
}
