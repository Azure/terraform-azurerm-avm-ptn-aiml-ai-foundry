variable "location" {
  type        = string
  nullable    = false
  description = "Azure region for the Cosmos DB account."
}

variable "name" {
  type        = string
  nullable    = false
  description = "Globally unique Cosmos DB account name."
}

variable "parent_id" {
  type        = string
  nullable    = false
  description = "Resource ID of the existing resource group for the Cosmos DB account."

  validation {
    condition     = can(provider::azapi::parse_resource_id("Microsoft.Resources/resourceGroups", var.parent_id))
    error_message = "The parent_id must be a resource group resource ID."
  }
}

variable "analytical_storage_config" {
  type = object({
    schema_type = string
  })
  default     = null
  description = "Optional analytical storage schema_type, either WellDefined or FullFidelity."
}

variable "analytical_storage_enabled" {
  type        = bool
  default     = false
  nullable    = false
  description = "Whether the account uses analytical storage."
}

variable "automatic_failover_enabled" {
  type        = bool
  default     = true
  nullable    = false
  description = "Allow automatic failover to another region."
}

variable "backup" {
  type = object({
    retention_in_hours  = optional(number, 8)
    interval_in_minutes = optional(number, 240)
    storage_redundancy  = optional(string, "Geo")
    type                = optional(string, "Continuous")
    tier                = optional(string, "Continuous30Days")
  })
  default     = {}
  nullable    = false
  description = "Backup policy type. Continuous uses tier; Periodic uses interval_in_minutes, retention_in_hours and storage_redundancy."

  validation {
    condition     = contains(["Continuous", "Periodic"], var.backup.type)
    error_message = "The backup type must be Continuous or Periodic."
  }
}

variable "capabilities" {
  type = set(object({
    name = string
  }))
  default     = []
  nullable    = false
  description = "Account capabilities, each identified by its name."
}

variable "capacity" {
  type = object({
    total_throughput_limit = optional(number, -1)
  })
  default     = {}
  nullable    = false
  description = "The account total_throughput_limit in RU/s. Use -1 for no limit."
}

variable "consistency_policy" {
  type = object({
    consistency_level       = optional(string, "Session")
    max_interval_in_seconds = optional(number, 300)
    max_staleness_prefix    = optional(number, 100001)
  })
  default     = {}
  nullable    = false
  description = "The consistency_level. BoundedStaleness also uses max_interval_in_seconds and max_staleness_prefix."
}

variable "cors_rule" {
  type = object({
    allowed_headers    = set(string)
    allowed_methods    = set(string)
    allowed_origins    = set(string)
    exposed_headers    = set(string)
    max_age_in_seconds = optional(number)
  })
  default     = null
  description = "Optional CORS policy with allowed_headers, allowed_methods, allowed_origins, exposed_headers and preflight cache max_age_in_seconds."
}

variable "customer_managed_key" {
  type = object({
    key_vault_resource_id = string
    key_name              = string
    key_version           = optional(string, null)
    user_assigned_identity = optional(object({
      resource_id = string
    }), null)
  })
  default     = null
  description = "Key Vault key_vault_resource_id, key_name and optional key_version. A user_assigned_identity.resource_id with access to the key is required for encryption at account creation."

  validation {
    condition     = var.customer_managed_key == null || can(provider::azapi::parse_resource_id("Microsoft.KeyVault/vaults", var.customer_managed_key.key_vault_resource_id))
    error_message = "`customer_managed_key.key_vault_resource_id` must be a valid Azure Key Vault resource ID."
  }
  validation {
    condition     = var.customer_managed_key == null || can(provider::azapi::parse_resource_id("Microsoft.ManagedIdentity/userAssignedIdentities", var.customer_managed_key.user_assigned_identity.resource_id))
    error_message = "`customer_managed_key.user_assigned_identity.resource_id` must be a valid user-assigned managed identity resource ID."
  }
}

variable "geo_locations" {
  type = list(object({
    location          = string
    failover_priority = number
    zone_redundant    = optional(bool, true)
  }))
  default     = []
  nullable    = false
  description = "Each replica location, its failover_priority (zero for the primary) and whether it is zone_redundant. Defaults to the account region only."

  validation {
    condition     = alltrue([for priority in range(length(var.geo_locations)) : contains(var.geo_locations[*].failover_priority, priority)])
    error_message = "Failover priorities must be consecutive, starting at zero."
  }
}

variable "ip_range_filter" {
  type        = set(string)
  default     = []
  nullable    = false
  description = "IPv4 addresses or CIDR ranges allowed through the firewall."
}

variable "local_authentication_disabled" {
  type        = bool
  default     = true
  nullable    = false
  description = "Disable local authentication and require Microsoft Entra authentication."
}

variable "multiple_write_locations_enabled" {
  type        = bool
  default     = false
  nullable    = false
  description = "Allow writes in multiple regions with periodic backups."
}

variable "network_acl_bypass_for_azure_services" {
  type        = bool
  default     = true
  nullable    = false
  description = "Allow trusted Azure services to bypass network ACLs."
}

variable "network_acl_bypass_resource_ids" {
  type        = set(string)
  default     = []
  nullable    = false
  description = "Resource IDs of services permitted to bypass network ACLs."
}

variable "partition_merge_enabled" {
  type        = bool
  default     = false
  nullable    = false
  description = "Enable physical partition merges."
}

variable "public_network_access_enabled" {
  type        = bool
  default     = false
  nullable    = false
  description = "Allow access through the public endpoint subject to firewall rules."
}

variable "virtual_network_rules" {
  type = set(object({
    subnet_id = string
  }))
  default     = []
  nullable    = false
  description = "Virtual network rules, each with the subnet_id of an allowed subnet."

  validation {
    condition = alltrue([
      for rule in var.virtual_network_rules :
      can(provider::azapi::parse_resource_id("Microsoft.Network/virtualNetworks/subnets", rule.subnet_id))
    ])
    error_message = "Each subnet_id must be a subnet resource ID."
  }
}

variable "enable_telemetry" {
  type        = bool
  default     = true
  nullable    = false
  description = <<DESCRIPTION
This variable controls whether or not telemetry is enabled for the module.
For more information see <https://aka.ms/avm/telemetryinfo>.
If it is set to false, then no telemetry will be collected.
DESCRIPTION
}
