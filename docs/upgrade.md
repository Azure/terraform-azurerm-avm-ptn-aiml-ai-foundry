# Upgrade Azure AI Foundry

[Foundry module](../README.md) | [From v0.14.0](#upgrading-from-0140) | [DNS groups](#adopt-existing-private-dns-zone-groups) | [Storage](#storage-extensions-and-other-unsupported-moves) | [Utilities](#utility-dependency-upgrades)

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

## Utility dependency upgrades

The regions utility now uses version `0.15.0`. It requires a deployment
location and uses an empty subscription-scoped ARM deployment.
With telemetry enabled, the deployment identity needs
permission to manage subscription deployments in the selected location. The
module forwards `enable_telemetry` to this dependency.

Fresh examples use `Azure/avm-utl-naming/azure` `0.3.0` with its default modern
renderer and `names` output. This utility is used only by examples, not by the
reusable Foundry module. Modern names can differ from the previous
`Azure/naming/azurerm` `0.4.3` or `legacy_mode = true` examples. Reusing an existing
example's state can therefore replace resources whose names change; inspect the
complete plan before applying. Existing deployments that need the old naming
contract should retain `legacy_mode = true` and their legacy output references.
