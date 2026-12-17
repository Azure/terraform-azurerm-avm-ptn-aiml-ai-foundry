# Azure AI Foundry Pattern Module

Deploys Azure AI Foundry (account, projects, agent service, connections, RBAC) and lets you either bring your own dependent data services or have the module create them for you. Use **BYOR** for production AI landing zones, **CYOR** for POCs.

## What this module deploys

| Category | Resources | Notes |
| --- | --- | --- |
| **Core** (always deployed) | <ul><li>AI Foundry account</li><li>Projects</li><li>Connections</li><li>RBAC</li><li>Resource locks</li><li>Agent capability host (optional)</li></ul> | Module-owned. |
| **Dependent data services** (BYOR or CYOR) | <ul><li>Key Vault</li><li>Storage Account</li><li>Cosmos DB</li><li>AI Search</li></ul> | Either bring existing IDs (BYOR) or let the module create them (CYOR). See [Production guidance](#production-guidance-byor-vs-cyor). |
| **Networking** (private deployments) | <ul><li>Foundry private endpoint</li><li>VNet, subnets, private DNS (example)</li><li>Bastion, jump VM (example)</li></ul> | Foundry PE is module-owned. VNet / DNS / Bastion / VM live in the examples and in your landing zone. Designed to pair with the [AI Landing Zone Accelerator](https://github.com/Azure/terraform-azurerm-avm-ptn-aiml-landing-zone). |
| **Observability** | <ul><li>Diagnostic settings</li><li>Log Analytics workspace (example)</li></ul> | Workspace lives in the example / landing zone. |

## Upgrading from 0.14.0

This is a **breaking provider and state migration**. Azure control-plane operations
use `Azure/azapi` `~> 2.12`. The `/azurerm` suffix in older Registry module
addresses is a namespace, not a provider requirement. The pattern keeps its
existing AzAPI account, model, project, connection and capability host addresses.
It uses local Key Vault and Cosmos DB modules because the published Terraform
resource modules still required AzureRM at the time of migration.

Test on a disposable copy of the deployment first. A new deployment does not
test an upgrade. Keep resource names, map keys, identity aliases, regions, DNS
ownership and encryption inputs unchanged during the move.

1. With the previous version initialized, stop concurrent runs, take a protected
   backend snapshot and inventory `terraform state list`. Record the ARM IDs and
   assignment UUIDs of affected resources. Treat state and saved plans as sensitive.
2. Switch the module version and run `terraform init -upgrade`. Keep the old
   provider configuration available for state reads until migration is complete.
   Declarative moves cover the primary managed accounts, Foundry and Search
   endpoints (including both previous DNS ownership variants), diagnostics
   and grants, and project grants. Provider conversion
   still requires a successful Azure read. If conversion fails, use the import
   procedure below rather than accepting replacement.
3. Check each module-managed Key Vault's **actual SKU** in Azure. Version
   0.14.0 did not forward the `sku` input to the vault module, which defaulted
   to Premium. Version 0.15.0 honors the input and defaults to Standard.
   For an existing Premium vault, set `sku = "premium"` in its
   `key_vault_definition` entry before planning. A successful state move
   alone does not prevent an in-place SKU change.
4. Adopt previously inline DNS groups and remap Storage extensions as applicable.
   Run `terraform plan -out=upgrade.tfplan` and inspect `terraform show upgrade.tfplan`.
   Stop on unexpected deletion, replacement, encryption or access changes.
   Apply only a reviewed plan and run a second plan to confirm no drift before
   removing any now-unused provider configuration.

### Adopt existing private DNS zone groups

Skip this step if you have no inline DNS groups managed by the module. Do not
import groups managed by Azure Policy or another deployment. AzureRM stored the
group inside the endpoint, so it has no separate state address for a `moved`
block. Moving the endpoint does not adopt the group.

Before planning the upgrade, add one `import` block per existing module-managed
group to your **root configuration**. Use the actual group ARM ID from Azure,
not a zone ID. Replace the placeholders, module address and keys with yours.
The ID must be known at plan time. For the Foundry endpoint:

```hcl
import {
  to = module.foundry.azapi_resource.private_dns_zone_group["foundry"]
  id = "/subscriptions/<subscription-id>/resourceGroups/<resource-group>/providers/Microsoft.Network/privateEndpoints/<endpoint-name>/privateDnsZoneGroups/<group-name>"
}
```

Use a configuration-driven import because `terraform import` can fail with
`Invalid for_each argument` while the endpoint move is pending. The import
block lets Terraform plan the import and the moves together. Verify that the
plan imports the existing group rather than creating it. Configuration names
may change in place; verify the group ID and all zone IDs are unchanged.
After applying the reviewed plan, remove the temporary import blocks and
confirm a refreshed plan reports no changes.

Inside the pattern the group addresses are
`azapi_resource.private_dns_zone_group["foundry"]`,
`azapi_resource.private_dns_zone_group["search:primary"]` and, under each
Key Vault or Cosmos DB module, `azapi_resource.private_dns_zone_groups["vault"]`
or `azapi_resource.private_dns_zone_groups["sql"]`.

### Storage extensions and other unsupported moves

Storage 0.11.0 moves the account itself, but extensions may require per-key
adoption. Terraform may also report deletion of the old Storage module's
`time_sleep.wait_for_rbac`. This removes a local wait, not an Azure resource.
The following paths are relative to `module.foundry.module.storage_account["primary"]`:

| Previous binding | Destination |
| --- | --- |
| `azurerm_private_endpoint.this["blob"]` or `azurerm_private_endpoint.this_unmanaged_dns_zone_groups["blob"]` | `module.private_endpoints["blob"].azapi_resource.this` |
| Inline managed Storage DNS group | `module.private_endpoints["blob"].azapi_resource.private_dns_zone_group[0]` |
| `azurerm_monitor_diagnostic_setting.storage_account["logs"]` | `module.diagnostic_setting_storage_account.azapi_resource.this["logs"]` |
| `azurerm_role_assignment.storage_account["reader"]` | `module.role_assignments.azapi_resource.this["reader"]` |

For an unsupported move, first verify the live ARM ID and your state backup.
Use `terraform state rm` only on the exact old binding, then `terraform import`
at the destination **before applying**. For diagnostics use
`<target-id>/providers/Microsoft.Insights/diagnosticSettings/<name>`, not the
old compound state ID. For Storage grants import the original UUID into the
corresponding `module.role_assignments.module.interfaces.random_uuid.role_assignment_name["reader"]`
as well as importing the role assignment by ARM ID. If adoption fails, stop,
restore the snapshot and previous configuration together, and investigate.

CMK lookup now uses ARM vault and key metadata reads rather than Key Vault
data-plane reads. An omitted version resolves to the latest version returned by
ARM. The encryption identity still needs Key Vault Crypto User. The deployment
identity must be able to read the vault, key and identity and manage assignments.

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

## Production guidance: BYOR vs CYOR

This module supports two ways of providing the dependent data services (Key Vault, Storage Account, Cosmos DB, AI Search):

| Mode | What it does | Resources you own | Use it for |
| --- | --- | --- | --- |
| **BYOR** (Bring Your Own Resource) | You provision the dependent data services **outside** this module (typically in your landing zone) and pass their IDs in as variables. The module only wires up connections, RBAC, and the Foundry account itself. | <ul><li>Key Vault</li><li>Storage Account</li><li>Cosmos DB</li><li>AI Search</li></ul> | **Production. This is the only supported path for production AI landing zones.** |
| **CYOR** (Create Your Own Resource, the in-module path) | The module provisions the dependent data services for you with opinionated defaults. | <ul><li>Key Vault</li><li>Storage Account</li><li>Cosmos DB</li><li>AI Search</li></ul> (created by the module) | **POC / MVP / demos only.** Fast path to a working Foundry environment when you don't yet have a landing zone. |

### Why BYOR is the production path

- **Lifecycle separation.** Data services typically outlive the Foundry account they back. Owning them outside the pattern module means a `terraform destroy` of the Foundry stack cannot take down a Cosmos DB or Storage account that other workloads depend on.
- **Governance and policy.** In an AI landing zone, Key Vault / Storage / Cosmos / Search are governed by platform teams (naming, encryption, network access, diagnostic settings, DINE/Modify policies, private DNS). Letting this module create them re-introduces drift with those platform controls.
- **Reduced blast radius and dependencies.** BYOR keeps this module focused on what is genuinely Foundry-specific (the account, projects, connections, RBAC, agent capability host) and removes long dependency chains during plan/apply.
- **Shared resources across projects/environments.** Production deployments commonly share one Cosmos DB or one Storage account across multiple Foundry projects or environments. That sharing only works cleanly when those resources live outside any single module instance.
- **Multi-region and cross-region patterns.** PE placement, regional pinning, and cross-region wiring are landing-zone concerns, not module concerns.

### What this means for issues and feature requests

- Feature requests that **only** affect the CYOR path (e.g., exposing additional knobs on the module-created Storage account, Key Vault, Cosmos DB, AI Search, or their private endpoints) will generally **not be accepted**. The recommended fix is to switch to BYOR and configure those properties on your own resources.
- Feature requests that affect the **Foundry account, projects, agent service, connections, RBAC, or the Foundry account's own private endpoint** apply to both modes and are in scope regardless of BYOR/CYOR.
- See the `standard-*-byor` examples for reference BYOR deployments.

## Unit testing

Run `avm test unit` from the repository root.
[`.avm/tool-version-overrides.json`](.avm/tool-version-overrides.json) selects
Terraform `1.17.0` for managed development commands, not only unit tests. The
override is needed for unit tests that mock the Storage dependency's ephemeral
AzAPI action, which the managed default Terraform `1.16.5` cannot mock. It does
not change the module's consumer `required_version` constraint. Remove the
override once the managed default supports these mocks. The override file
accepts only tool/version entries, so this explanation lives here rather than
in a JSON comment.

The root tests exercise the actual
project and Cosmos DB child modules, checking parameter propagation rather than
testing Registry modules in isolation. Coverage includes independent project
role assignments and scopes, empty assignment defaults, and Cosmos DB local
authentication with default, explicitly disabled, and explicitly enabled values.
Azure operations are mocked or overridden; these tests do not deploy resources.
Standalone project tests provide additional identity and ARM body coverage.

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

See [module-owned-agent-host](examples/module-owned-agent-host) for the explicit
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

## Utility dependency upgrades

The regions utility now uses version `0.15.0`. It requires a deployment
location and uses an empty, subscription-
scoped ARM deployment. With telemetry enabled, the deployment identity needs
permission to manage subscription deployments in the selected location. The
module forwards `enable_telemetry` to this dependency.

Fresh examples use `Azure/avm-utl-naming/azure` `0.3.0` with its default modern
renderer and `names` output. This utility is used only by examples, not by the
reusable Foundry module. Modern names can differ from the previous
`Azure/naming/azurerm` `0.4.3` or `legacy_mode = true` examples. Reusing an existing
example's state can therefore replace resources whose names change; inspect the
complete plan before applying. Existing deployments that need the old naming
contract should retain `legacy_mode = true` and their legacy output references.

## Example Deployments

### Consumer access to Foundry and projects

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

| Example                   | Description                                | Key Features                                      |
| ------------------------- | ------------------------------------------ | ------------------------------------------------- |
| **basic**                 | Minimal AI Foundry deployment              | AI Foundry + Project only, public access          |
| **standard-public**       | Full-featured public deployment            | All services, public endpoints, complete setup    |
| **standard-public-byor**  | Public deployment with existing resources  | Uses existing Storage/KeyVault/Cosmos/Search      |
| **standard-private**      | Enterprise-grade private deployment        | Private endpoints, VNet isolation, Bastion access |
| **standard-private-byor** | Private deployment with existing resources | Private + existing resources combination          |
