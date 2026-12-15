variable "location" {
  type        = string
  description = "Azure region for the Key Vault."
  nullable    = false
}

variable "name" {
  type        = string
  description = "Globally unique Key Vault name."
  nullable    = false
}

variable "parent_id" {
  type        = string
  description = "Resource ID of the existing resource group for the Key Vault."
  nullable    = false

  validation {
    condition     = can(provider::azapi::parse_resource_id("Microsoft.Resources/resourceGroups", var.parent_id))
    error_message = "The parent_id must be a resource group resource ID."
  }
}

variable "tenant_id" {
  type        = string
  description = "Microsoft Entra tenant ID for vault authentication."
  nullable    = false
}

variable "enable_telemetry" {
  type        = bool
  default     = true
  description = <<DESCRIPTION
This variable controls whether or not telemetry is enabled for the module.
For more information see <https://aka.ms/avm/telemetryinfo>.
If it is set to false, then no telemetry will be collected.
DESCRIPTION
  nullable    = false
}

variable "enabled_for_deployment" {
  type        = bool
  default     = false
  description = "Allow virtual machines to retrieve certificates from the vault."
  nullable    = false
}

variable "enabled_for_disk_encryption" {
  type        = bool
  default     = false
  description = "Allow Azure Disk Encryption to retrieve secrets and unwrap keys."
  nullable    = false
}

variable "enabled_for_template_deployment" {
  type        = bool
  default     = false
  description = "Allow Azure Resource Manager to retrieve vault secrets during template deployments."
  nullable    = false
}

variable "network_acls" {
  type = object({
    bypass                     = optional(string, "AzureServices")
    default_action             = optional(string, "Deny")
    ip_rules                   = optional(list(string), [])
    virtual_network_subnet_ids = optional(list(string), [])
  })
  default     = {}
  description = "Firewall default_action and trusted service bypass, with allowed IPv4 ip_rules and virtual_network_subnet_ids."
  nullable    = false

  validation {
    condition = alltrue([
      for id in var.network_acls.virtual_network_subnet_ids :
      can(provider::azapi::parse_resource_id("Microsoft.Network/virtualNetworks/subnets", id))
    ])
    error_message = "Each virtual_network_subnet_ids entry must be a subnet resource ID."
  }
}

variable "public_network_access_enabled" {
  type        = bool
  default     = true
  description = "Allow access through the public endpoint subject to network ACLs."
  nullable    = false
}

variable "sku_name" {
  type        = string
  default     = "premium"
  description = "The Key Vault SKU, standard or premium."
  nullable    = false

  validation {
    condition     = contains(["standard", "premium"], var.sku_name)
    error_message = "sku_name must be standard or premium."
  }
}
