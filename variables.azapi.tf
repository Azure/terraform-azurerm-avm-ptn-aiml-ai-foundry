variable "ignore_body_changes" {
  type = object({
    authorization_role_assignments                    = optional(list(string), [])
    cognitiveservices_accounts                        = optional(list(string), [])
    cognitiveservices_accounts_capability_hosts       = optional(list(string), [])
    cognitiveservices_accounts_deployments            = optional(list(string), [])
    insights_diagnostic_settings                      = optional(list(string), [])
    network_private_endpoints                         = optional(list(string), [])
    network_private_endpoints_private_dns_zone_groups = optional(list(string), [])
    search_search_services                            = optional(list(string), [])
    keyvault_vaults = optional(object({
      authorization_locks                               = optional(list(string), [])
      authorization_role_assignments                    = optional(list(string), [])
      insights_diagnostic_settings                      = optional(list(string), [])
      keyvault_vaults                                   = optional(list(string), [])
      network_private_endpoints                         = optional(list(string), [])
      network_private_endpoints_private_dns_zone_groups = optional(list(string), [])
    }), {})
    documentdb_database_accounts = optional(object({
      authorization_locks                               = optional(list(string), [])
      authorization_role_assignments                    = optional(list(string), [])
      insights_diagnostic_settings                      = optional(list(string), [])
      documentdb_database_accounts                      = optional(list(string), [])
      network_private_endpoints                         = optional(list(string), [])
      network_private_endpoints_private_dns_zone_groups = optional(list(string), [])
    }), {})
    cognitiveservices_accounts_projects = optional(object({
      documentdb_database_accounts_sql_role_assignments = optional(list(string), [])
      authorization_role_assignments                    = optional(list(string), [])
    }), {})
  })
  default     = {}
  description = <<DESCRIPTION
Body-relative paths in dot notation. Empty lists send all configured properties. Ignored configuration is not sent to Azure until the path is removed; changes take effect after apply.

- `authorization_role_assignments` - Account, Search and CMK role assignments.
- `cognitiveservices_accounts` - Foundry account.
- `cognitiveservices_accounts_capability_hosts` - Account agent capability host.
- `cognitiveservices_accounts_deployments` - Model deployments.
- `insights_diagnostic_settings` - Account and Search diagnostic settings.
- `network_private_endpoints` - Account and Search private endpoints.
- `network_private_endpoints_private_dns_zone_groups` - Managed DNS zone groups.
- `search_search_services` - Search services.
- `cognitiveservices_accounts_projects.documentdb_database_accounts_sql_role_assignments` - Body-relative paths ignored on Cosmos DB SQL role assignments.
- `cognitiveservices_accounts_projects.authorization_role_assignments` - Paths passed to project role assignments.
- `keyvault_vaults` - key-vault child overrides: `authorization_locks`, `authorization_role_assignments`, `insights_diagnostic_settings`, `keyvault_vaults`, `network_private_endpoints`, `network_private_endpoints_private_dns_zone_groups`.
- `documentdb_database_accounts` - cosmos-db child overrides: `authorization_locks`, `authorization_role_assignments`, `insights_diagnostic_settings`, `documentdb_database_accounts`, `network_private_endpoints`, `network_private_endpoints_private_dns_zone_groups`.
DESCRIPTION
  nullable    = false
}

variable "resource_types" {
  type = object({
    authorization_role_assignments                    = optional(string, "Microsoft.Authorization/roleAssignments@2022-04-01")
    cognitiveservices_accounts                        = optional(string, "Microsoft.CognitiveServices/accounts@2025-10-01-preview")
    cognitiveservices_accounts_capability_hosts       = optional(string, "Microsoft.CognitiveServices/accounts/capabilityHosts@2025-10-01-preview")
    cognitiveservices_accounts_deployments            = optional(string, "Microsoft.CognitiveServices/accounts/deployments@2025-10-01-preview")
    search_search_services                            = optional(string, "Microsoft.Search/searchServices@2024-06-01-preview")
    insights_diagnostic_settings                      = optional(string, "Microsoft.Insights/diagnosticSettings@2021-05-01-preview")
    insights_diagnostic_settings_categories           = optional(string, "Microsoft.Insights/diagnosticSettingsCategories@2021-05-01-preview")
    network_private_endpoints                         = optional(string, "Microsoft.Network/privateEndpoints@2024-05-01")
    network_private_endpoints_private_dns_zone_groups = optional(string, "Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01")
    keyvault_vaults_lookup                            = optional(string, "Microsoft.KeyVault/vaults@2023-07-01")
    keyvault_vaults_keys                              = optional(string, "Microsoft.KeyVault/vaults/keys@2023-07-01")
    managedidentity_user_assigned_identities          = optional(string, "Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31")
    keyvault_vaults = optional(object({
      authorization_locks                               = optional(string)
      authorization_role_assignments                    = optional(string)
      insights_diagnostic_settings                      = optional(string)
      keyvault_vaults                                   = optional(string)
      network_private_endpoints                         = optional(string)
      network_private_endpoints_private_dns_zone_groups = optional(string)
    }), {})
    documentdb_database_accounts = optional(object({
      authorization_locks                               = optional(string)
      authorization_role_assignments                    = optional(string)
      insights_diagnostic_settings                      = optional(string)
      documentdb_database_accounts                      = optional(string)
      network_private_endpoints                         = optional(string)
      network_private_endpoints_private_dns_zone_groups = optional(string)
    }), {})
    cognitiveservices_accounts_projects = optional(object({
      documentdb_database_accounts_sql_role_assignments    = optional(string)
      authorization_role_assignments                       = optional(string)
      cognitiveservices_accounts_projects                  = optional(string)
      cognitiveservices_accounts_projects_capability_hosts = optional(string)
      cognitiveservices_accounts_projects_connections      = optional(string)
    }), {})
  })
  default     = {}
  description = <<DESCRIPTION
AzAPI resource types and API versions used by this module.

- `authorization_role_assignments` - Account, Search and CMK role assignments.
- `insights_diagnostic_settings` - Account and Search diagnostic settings.
- `insights_diagnostic_settings_categories` - Diagnostic category discovery.
- `network_private_endpoints` - Account and Search private endpoints.
- `network_private_endpoints_private_dns_zone_groups` - Managed DNS zone groups.
- `keyvault_vaults_lookup` - CMK vault metadata lookup.
- `keyvault_vaults_keys` - CMK key version lookup.
- `managedidentity_user_assigned_identities` - Account and CMK identity lookups.
- `cognitiveservices_accounts` - Resource type and API version for the AI Foundry account. Defaults to `2025-10-01-preview`; use `2025-07-01-preview` for compatibility with AzAPI provider versions that do not include `2025-10-01-preview`.
- `cognitiveservices_accounts_capability_hosts` - Resource type and API version for the account-level AI agent capability host. Defaults to `2025-10-01-preview`; use `2025-07-01-preview` for compatibility with AzAPI provider versions that do not include `2025-10-01-preview`.
- `cognitiveservices_accounts_deployments` - Resource type and API version for AI model deployments. Defaults to `2025-10-01-preview`; use `2025-07-01-preview` for compatibility with AzAPI provider versions that do not include `2025-10-01-preview`.
- `search_search_services` - Resource type and API version for AI Search services created by this pattern module.
- `cognitiveservices_accounts_projects` - Resource type overrides passed to the AI Foundry project submodule.
- `cognitiveservices_accounts_projects.documentdb_database_accounts_sql_role_assignments` - Resource type and API version for Cosmos DB SQL role assignments.
- `cognitiveservices_accounts_projects.authorization_role_assignments` - Resource type and API version for project and dependent-service role assignments.
- `cognitiveservices_accounts_projects.cognitiveservices_accounts_projects` - Resource type and API version for AI Foundry projects.
- `cognitiveservices_accounts_projects.cognitiveservices_accounts_projects_capability_hosts` - Resource type and API version for project-level AI agent capability hosts.
- `cognitiveservices_accounts_projects.cognitiveservices_accounts_projects_connections` - Resource type and API version for project connections.
- `keyvault_vaults` - key-vault child overrides: `authorization_locks`, `authorization_role_assignments`, `insights_diagnostic_settings`, `keyvault_vaults`, `network_private_endpoints`, `network_private_endpoints_private_dns_zone_groups`.
- `documentdb_database_accounts` - cosmos-db child overrides: `authorization_locks`, `authorization_role_assignments`, `insights_diagnostic_settings`, `documentdb_database_accounts`, `network_private_endpoints`, `network_private_endpoints_private_dns_zone_groups`.
DESCRIPTION
  nullable    = false
}

variable "retry" {
  type = object({
    error_message_regex  = optional(list(string), ["IfMatchPreconditionFailed", "RequestConflict", "CannotDeleteResource", "provisioning state is not terminal", "nested resources exist", "http2: client connection lost"])
    interval_seconds     = optional(number)
    max_interval_seconds = optional(number)
  })
  default     = {}
  description = <<DESCRIPTION
Retry configuration applied to supported AzAPI resources declared by this module and its applicable submodules.

- `error_message_regex` - List of regex patterns matching error messages that trigger a retry.
- `interval_seconds` - Initial interval between retries in seconds.
- `max_interval_seconds` - Maximum interval between retries in seconds.
DESCRIPTION
}

variable "timeouts" {
  type = object({
    create = optional(string, "90m")
    read   = optional(string, "5m")
    update = optional(string, "90m")
    delete = optional(string, "90m")
  })
  default     = {}
  description = <<DESCRIPTION
Default per-operation timeouts applied to supported AzAPI resources declared by this module and its applicable submodules. GMU Foundry deployments can exceed 45 minutes, so create, update, and delete default to 90 minutes.

- `create` - Timeout for create operations.
- `read` - Timeout for read operations.
- `update` - Timeout for update operations.
- `delete` - Timeout for delete operations.
DESCRIPTION
}
