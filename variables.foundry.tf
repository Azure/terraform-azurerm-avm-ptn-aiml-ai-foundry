variable "ai_foundry" {
  type = object({
    name                           = optional(string, null)
    disable_local_auth             = optional(bool, false)
    allow_project_management       = optional(bool, true)
    create_ai_agent_service        = optional(bool, false)
    create_account_capability_host = optional(bool, false)
    network_injections = optional(list(object({
      scenario                   = optional(string, "agent")
      subnetArmId                = string
      useMicrosoftManagedNetwork = optional(bool, false)
    })), null)
    private_dns_zone_resource_ids = optional(list(string), [])
    private_endpoint = optional(object({
      name                             = optional(string)
      network_interface_name           = optional(string)
      resource_group_resource_id       = optional(string)
      location                         = optional(string)
      subnet_resource_id               = optional(string)
      private_dns_zone_resource_ids    = optional(list(string))
      unmanaged_dns_zone_group_enabled = optional(bool, false)
    }), {})
    sku                           = optional(string, "S0")
    public_network_access_enabled = optional(bool, null)
    network_acls = optional(object({
      default_action = optional(string, "Allow")
      bypass         = optional(string, null)
      ip_rules       = optional(list(string), [])
      virtual_network_rules = optional(list(object({
        subnet_resource_id                   = string
        ignore_missing_vnet_service_endpoint = optional(bool, false)
      })), [])
    }), null)
    managed_identities = optional(object({
      system_assigned            = optional(bool, true)
      user_assigned_resource_ids = optional(set(string), [])
    }), { system_assigned = true, user_assigned_resource_ids = [] })
    user_assigned_identities = optional(map(string), {})
    customer_managed_key = optional(object({
      key_vault_resource_id              = string
      key_name                           = string
      key_version                        = optional(string, null)
      user_assigned_identity_resource_id = string
    }), null)
    role_assignments = optional(map(object({
      role_definition_id_or_name             = string
      principal_id                           = string
      description                            = optional(string, null)
      skip_service_principal_aad_check       = optional(bool, false)
      condition                              = optional(string, null)
      condition_version                      = optional(string, null)
      delegated_managed_identity_resource_id = optional(string, null)
      principal_type                         = optional(string, null)
    })), {})
  })
  default     = {}
  description = <<DESCRIPTION
Configuration object for the Azure AI Foundry service to be created for AI workloads and model management.

- `name` - (Optional) The name of the AI Foundry service. If not provided, a name will be generated.
- `disable_local_auth` - (Optional) Whether to disable local authentication for the AI Foundry service. Default is false.
- `allow_project_management` - (Optional) Whether to allow project management capabilities in the AI Foundry service. Default is true.
- `create_ai_agent_service` - (Optional) Whether to create an AI agent service as part of the AI Foundry deployment. Default is false.
- `create_account_capability_host` - (Optional) Explicitly provision and own the account capability host for a VNet-injected account. Default is false (platform-owned injected host). Enable only after confirming the account has no existing or provisioning capability host. Requires agents enabled and exactly one `agent` injection with `useMicrosoftManagedNetwork = false` and a valid subnet ARM ID. Non-injected accounts retain automatic module-owned host creation without this opt-in.
- `network_injections` - (Optional) List of network injection configurations for the AI Foundry service.
  - `scenario` - (Optional) The scenario for the network injection. Default is "agent".
  - `subnetArmId` - The subnet ARM ID for the AI agent service.
  - `useMicrosoftManagedNetwork` - (Optional) Whether to use Microsoft managed network for the injection. Default is false.
- `private_dns_zone_resource_ids` - Existing private DNS zone IDs for AI Foundry. An empty list leaves DNS to the caller.
- `sku` - (Optional) The SKU of the AI Foundry service. Default is "S0".
- `public_network_access_enabled` - (Optional) Override the public network access setting on the Foundry account. When null (default), the value is derived from `create_private_endpoints` (`false` when private endpoints are enabled, `true` otherwise). Set to `true` or `false` to override.
- `network_acls` - (Optional) Network ACLs applied to the Foundry account. When null (default), the account allows traffic from all networks. Set to restrict traffic when running in production landing zones.
  - `default_action` - (Optional) `Allow` or `Deny`. Default `Allow`.
  - `bypass` - (Optional) Bypass rule for trusted Azure services. Use `AzureServices` to permit Microsoft services to bypass the rules.
  - `ip_rules` - (Optional) List of CIDR ranges or IPv4 addresses allowed inbound access.
  - `virtual_network_rules` - (Optional) List of subnet objects allowed inbound access. Each entry requires `subnet_resource_id` and optionally `ignore_missing_vnet_service_endpoint`.
- `private_endpoint` - (Optional) Override block for the AI Foundry account private endpoint. All fields are optional and fall back to the root-level `private_endpoint_subnet_resource_id`, `resource_group_resource_id`, `location`, and the top-level `private_dns_zone_resource_ids` when null. Used when the Foundry account PE must live in a different resource group, region, subnet, or use unmanaged DNS.
  - `name` - (Optional) Endpoint name. Defaults to `pe-<account name>`.
  - `network_interface_name` - (Optional) Endpoint NIC name. Omit to retain Azure naming.
  - `resource_group_resource_id` - (Optional) Overrides the root endpoint resource group. Defaults to the module's resource group.
  - `location` - (Optional) Overrides the root endpoint location. Must match the VNet region, not necessarily the account region.
  - `subnet_resource_id` - (Optional) Subnet resource ID for the private endpoint NIC. Defaults to `private_endpoint_subnet_resource_id`.
  - `private_dns_zone_resource_ids` - (Optional) Override list of private DNS zone resource IDs. Defaults to `ai_foundry.private_dns_zone_resource_ids`.
  - `unmanaged_dns_zone_group_enabled` - (Optional) When true, no `private_dns_zone_group` is created on the private endpoint. Use this when DNS A records are produced by an Azure Policy (DINE/Modify) on the platform DNS zones in a hub subscription. Default false.
- `managed_identities` - (Optional) Identity configuration for the AI Foundry account.
  - `system_assigned` - (Optional) Enable the system-assigned managed identity. Default true.
  - `user_assigned_resource_ids` - (Optional) Set of user-assigned managed identity resource IDs to attach to the account. When the Foundry account also creates an AI Agent service, every user-assigned identity is granted the Cosmos DB and Storage data-plane roles required by the Standard Agent Setup.
- `user_assigned_identities` - (Optional) Map of stable, readable aliases to user-assigned identity resource IDs. Use this for identities created in the same apply. Keys must be known at plan time; values may be computed. Do not also put these identities in `managed_identities.user_assigned_resource_ids`. Reuse the same alias when sharing an identity with a project.
- `customer_managed_key` - (Optional) Requires an existing Key Vault key and user-assigned managed identity. The module grants Key Vault Crypto User to that identity at vault scope.
  - `key_vault_resource_id` - Resource ID of the Key Vault containing the encryption key.
  - `key_name` - Name of the Key Vault key to use for encryption.
  - `key_version` - (Optional) Version of the Key Vault key. If not specified, uses the latest version.
  - `user_assigned_identity_resource_id` - Resource ID of the user-assigned managed identity with access to the Key Vault.
- `role_assignments` - (Optional) Map of role assignments to create on the AI Foundry service. The map key is deliberately arbitrary to avoid issues where map keys may be unknown at plan time.
  - `role_definition_id_or_name` - The role definition ID or name to assign.
  - `principal_id` - The principal ID to assign the role to.
  - `description` - (Optional) Description of the role assignment.
  - `skip_service_principal_aad_check` - (Optional) Whether to skip AAD check for service principal.
  - `condition` - (Optional) Condition for the role assignment.
  - `condition_version` - (Optional) Version of the condition.
  - `delegated_managed_identity_resource_id` - (Optional) Resource ID of the delegated managed identity.
  - `principal_type` - (Optional) Type of the principal (User, Group, ServicePrincipal).
DESCRIPTION

  validation {
    condition = (
      (var.ai_foundry.private_endpoint.resource_group_resource_id == null || can(provider::azapi::parse_resource_id("Microsoft.Resources/resourceGroups", var.ai_foundry.private_endpoint.resource_group_resource_id))) &&
      (var.ai_foundry.private_endpoint.subnet_resource_id == null || can(provider::azapi::parse_resource_id("Microsoft.Network/virtualNetworks/subnets", var.ai_foundry.private_endpoint.subnet_resource_id))) &&
      alltrue([for id in concat(var.ai_foundry.private_dns_zone_resource_ids, coalesce(var.ai_foundry.private_endpoint.private_dns_zone_resource_ids, [])) : can(provider::azapi::parse_resource_id("Microsoft.Network/privateDnsZones", id))])
    )
    error_message = "Foundry private endpoint overrides must use valid resource group, subnet and private DNS zone ARM IDs."
  }
  validation {
    condition = var.ai_foundry.customer_managed_key == null ? true : (
      can(provider::azapi::parse_resource_id("Microsoft.KeyVault/vaults", var.ai_foundry.customer_managed_key.key_vault_resource_id)) &&
      can(provider::azapi::parse_resource_id("Microsoft.ManagedIdentity/userAssignedIdentities", var.ai_foundry.customer_managed_key.user_assigned_identity_resource_id))
    )
    error_message = "The customer-managed key requires a Key Vault ARM ID and a user-assigned identity ARM ID."
  }
  validation {
    condition = !var.ai_foundry.create_account_capability_host || (
      var.ai_foundry.create_ai_agent_service &&
      (var.ai_foundry.network_injections == null ? false : (
        length([for injection in var.ai_foundry.network_injections : injection if injection.scenario == "agent"]) == 1 &&
        alltrue([
          for injection in var.ai_foundry.network_injections :
          contains(["agent", "none"], injection.scenario) &&
          (injection.scenario != "agent" || !injection.useMicrosoftManagedNetwork)
        ])
      ))
    )
    error_message = "ai_foundry.create_account_capability_host requires agents enabled and exactly one agent network injection using a customer-managed network. Only agent and none scenarios are supported."
  }
  validation {
    condition = !var.ai_foundry.create_account_capability_host || alltrue([
      for injection in(var.ai_foundry.network_injections == null ? [] : var.ai_foundry.network_injections) :
      can(provider::azapi::parse_resource_id("Microsoft.Network/virtualNetworks/subnets", injection.subnetArmId))
      if injection.scenario == "agent"
    ])
    error_message = "The explicitly provisioned account capability host requires a valid agent subnet ARM resource ID."
  }
  validation {
    condition = alltrue([
      for id in concat(values(var.ai_foundry.user_assigned_identities), tolist(var.ai_foundry.managed_identities.user_assigned_resource_ids)) :
      can(provider::azapi::parse_resource_id("Microsoft.ManagedIdentity/userAssignedIdentities", id))
    ])
    error_message = "Each ai_foundry.user_assigned_identities value must be a valid user-assigned identity resource ID."
  }
  validation {
    condition = length(distinct([
      for id in concat(values(var.ai_foundry.user_assigned_identities), tolist(var.ai_foundry.managed_identities.user_assigned_resource_ids)) : lower(id)
    ])) == length(var.ai_foundry.user_assigned_identities) + length(var.ai_foundry.managed_identities.user_assigned_resource_ids)
    error_message = "Each Foundry user-assigned identity must appear only once, either under one alias or in managed_identities.user_assigned_resource_ids."
  }
}
