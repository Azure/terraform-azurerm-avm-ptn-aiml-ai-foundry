# Configure Azure AI Foundry

[Foundry module](../README.md) | [Networking](#private-endpoints-across-regions) | [Agent hosts](#agent-capability-hosts-with-private-network-injection) | [Identities](#user-assigned-identities-created-in-the-same-deployment) | [Access](#account-and-project-access)

## Production guidance: BYOR vs CYOR

Choose who manages Key Vault, Storage, Cosmos DB and Azure AI Search.

| Environment | Configuration | Example |
| --- | --- | --- |
| Production landing zones | Bring your own resources (BYOR). Keep `create_byor = false` and pass existing resource IDs. | [Private BYOR](../examples/private-byor) |
| Proofs of concept and demos | Create your own resources (CYOR). Set `create_byor = true` and supply service definitions. | [Public](../examples/public) |

BYOR is the only supported production model. Manage shared services in a
separate stack so that destroying Foundry cannot delete them. Your platform
team controls encryption, diagnostics, private DNS and regional placement.
The pattern manages the Foundry account and the projects, connections,
permissions and private endpoints you configure.

Supply your own network, DNS and monitoring destinations. The examples create
their own prerequisites, including Bastion and a VM in some private scenarios.
See the [AI Landing Zone Accelerator](https://github.com/Azure/terraform-azurerm-avm-ptn-aiml-landing-zone).

For service-specific settings, use BYOR. Feature requests for CYOR-only
settings are generally out of scope. Foundry features apply to both modes.

## Private endpoints across regions

Place the endpoint in the **VNet's region**. The resource group's metadata
location does not determine the endpoint region. For a shared hub, set
`private_endpoint_resource_group_location` to the hub region and supply its
subnet ID. Use `ai_foundry.private_endpoint` to override the account only:

```hcl
create_private_endpoints = true
ai_foundry = {
  private_endpoint = {
    name                             = "pe-foundry"
    network_interface_name           = "nic-foundry"
    location                         = "westus"
    resource_group_resource_id       = var.hub_resource_group_id
    subnet_resource_id               = var.hub_subnet_id
    unmanaged_dns_zone_group_enabled = true
  }
}
```

Use unmanaged DNS when the platform owns zone groups. Otherwise pass the
private DNS zone IDs and link the zones to client VNets or provide DNS forwarding.
For zones created in the same apply, use `private_dns_zone_resource_ids` with
a known list length. For regional isolation, use separate pattern instances
and regional subnets. A remote private endpoint provides connectivity, not
model replication, failover or regional capacity. Changing the NIC name or subnet
on an existing endpoint may replace it.

## Agent capability hosts with private network injection

With agents enabled and `ai_foundry.network_injections = null`, the module
creates the account-level `Agents` capability host as before. With a non-null
injection list, the default remains platform-owned account-host provisioning.
The module does not discover, adopt, or wait for that platform-owned host.
Ensure it has finished provisioning before creating a project host.

For an injected account that has finished provisioning but has **no existing or
provisioning account capability host**, explicitly opt into module ownership:

```hcl
ai_foundry = {
  create_ai_agent_service        = true
  create_account_capability_host = true
  network_injections = [{
    scenario                   = "agent"
    subnetArmId                = var.agent_subnet_resource_id
    useMicrosoftManagedNetwork = false
  }]
}
```

See [module-owned-agent-host](../examples/module-owned-agent-host) for the explicit
opt-in configuration using the existing BYOR fixture. Read its absent-host,
state-address and deployment limitations before using it.

The opt-in requires exactly one `agent` entry on a customer-managed network
and sends its subnet ARM ID as the string `properties.customerSubnet` on the
account host. The subnet must match the injection recorded on the account.
Other entries may only use scenario `none`; no entry is selected by position.
Null/empty injections, disabled agents, ambiguous agent entries, invalid subnet
IDs and Microsoft-managed agent networks are rejected when opting in.
No project-host subnet property or public-hosting flag is added.

The managed account host retains its resource address
`azapi_resource.ai_agent_capability_host[0]` and generated name. Each project
with connections enabled retains its existing dependency on that host and its
BYO connections/RBAC. The output `ai_agent_account_capability_host_id` is the
module-owned host ID, or `null` for disabled agents and platform-owned injected
hosts; it is not an inventory of platform resources.

### Ownership and compatibility

Release `0.13.0` skipped explicit account-host creation for every non-null
injection list, including an empty list. That default remains unchanged;
opting in adds the managed host. Existing non-injected addresses and names
are unchanged. No state move is introduced.

Before applying, inspect both the plan and the account's existing capability
hosts. Network injection can automatically create
`<account-name>@aml_aiagentservice`; a second host can fail with a conflict.
The opt-in is an ownership declaration, not an automatic check for absence:
do not enable it when a host exists or while the account/host is provisioning.
Azure permits only one host per scope and does not support configuration
updates. Do not blindly import, rename, delete, or create a second host.
Changing the subnet is not an in-place host update. Disabling the opt-in
after applying it plans deletion of the managed host and can disrupt agents;
a code revert is not a proven rollback.

See [Capability hosts for Foundry Agent Service](https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/capability-hosts)
and the [official private-network sample](https://github.com/microsoft-foundry/foundry-samples/tree/main/infrastructure/infrastructure-setup-bicep/15-private-network-standard-agent-setup)
for service constraints and platform-host behavior. The
[account-host API schema](https://learn.microsoft.com/en-us/azure/templates/microsoft.cognitiveservices/2025-10-01-preview/accounts/capabilityhosts)
defines the subnet payload. Provider-mocked tests check payload shape,
ownership defaults, validation, BYOR connections, identities and CMK.
They do not prove Azure readiness or state-backed upgrade behavior.

## User-assigned identities created in the same deployment

Use readable, stable aliases rather than computed Azure IDs as iteration keys:

```hcl
ai_foundry = {
  user_assigned_identities = {
    application = module.application_identity.resource_id
  }
}
ai_projects = {
  research = {
    name         = "research"
    display_name = "Research"
    description  = "Research project"
    user_assigned_identities = {
      application = module.application_identity.resource_id
    }
  }
}
```

The alias must be known at plan time; its resource ID and principal ID may be
unknown until apply. Reuse the same alias for an identity shared by the account
and a project so dependent-service grants are not duplicated. Give distinct
identities distinct aliases. Do not configure one identity through both the
alias map and `managed_identities.user_assigned_resource_ids`.

The released Foundry identity set remains supported for existing identities whose
IDs are known during planning. Keep existing configurations on that path to
preserve their principal-keyed grant addresses. Switching an existing grant to an
alias changes its Terraform address; it is not an automatic state migration.
Inspect the plan and preserve the existing binding before changing that input.
The new maps do not change Azure assignment naming formulas or existing
system-assigned identity grant keys. The `user-assigned-identities` example
creates an identity and attaches it to the account and two projects in one apply.

## Account and project access

Use the root `role_assignments` map for access **on the Foundry account** and
`ai_projects[<key>].role_assignments` for access **on that project**. These are
independent of the service-identity grants on dependent storage, Search, and Cosmos DB.
Both maps default to `{}` and create no assignments when omitted. Projects retain
their existing identity and connection defaults.

For example, add these arguments to your Foundry module call:

```hcl
role_assignments = {
  account_reader = {
    role_definition_id_or_name = "Reader"
    principal_id               = var.reader_group_object_id
    principal_type             = "Group"
    description                = "Read access to the Foundry account"
  }
}

ai_projects = {
  research = {
    name         = "research"
    display_name = "Research"
    description  = "Research project"
    role_assignments = {
      developer = {
        role_definition_id_or_name = var.project_role_definition_resource_id
        principal_id               = var.developer_service_principal_object_id
        principal_type             = "ServicePrincipal"
      }
    }
  }
}
```

Use principal **object IDs**, not application/client IDs or managed-identity resource
IDs. Role definitions accept a display name or a fully qualified role definition
resource ID. The AVM interfaces utility resolves names at the exact target scope.
Optional fields are `name` (a lowercase UUID), `description`, `condition`,
`condition_version`, `delegated_managed_identity_resource_id`, and `principal_type`.
Use `condition_version = "2.0"` with a condition. AzAPI makes no Entra principal
lookup. On account and Search grants `skip_service_principal_aad_check = true`
defaults an omitted principal type to `ServicePrincipal`. An explicit type wins.
The utility generates a persistent random UUID when `name` is omitted. Keep map
keys stable, even when principal IDs are not known until apply. To change a role or
principal after creation, replace the map entry using a new key.

The nested `ai_foundry.role_assignments` interface remains independent.
Its assignments move to `azapi_resource.foundry_role_assignments` with the same
keys. Do not configure the same scope/principal/role through both interfaces:
Azure rejects duplicate assignments. Removing an entry revokes the grant.

The independently consumable `modules/ai-foundry-project` submodule also accepts
`role_assignments` directly and returns a keyed `role_assignments` summary.

## Unit testing

Run `avm test unit` from the repository root. The
[development override](../.avm/tool-version-overrides.json) selects Terraform
`1.17.0` for managed commands so tests can mock the Storage dependency's
ephemeral AzAPI action. It does not change the Terraform requirement for callers.

The root tests exercise the actual
project and Cosmos DB child modules, checking parameter propagation rather than
testing Registry modules in isolation. Coverage includes independent project
role assignments and scopes, empty assignment defaults, and Cosmos DB local
authentication with default, explicitly disabled, and explicitly enabled values.
Azure operations are mocked or overridden; these tests do not deploy resources.
Standalone project tests provide additional identity and ARM body coverage.
