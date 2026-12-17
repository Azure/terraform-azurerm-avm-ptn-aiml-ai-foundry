# Azure AI Foundry

Deploy a Foundry account and projects with Terraform. Connect existing Storage, Cosmos DB, Key Vault and Azure AI Search resources, or create them for a proof of concept.

[Terraform Registry](https://registry.terraform.io/modules/Azure/avm-ptn-aiml-ai-foundry/azurerm/latest) | [Examples](#examples) | [Configuration guide](docs/configuration.md) | [Upgrade guide](docs/upgrade.md) | [Terraform reference](#terraform-reference)

> **Upgrading to v0.15.0?** Back up your state, preserve the live Key Vault SKU and [import inline DNS groups](docs/upgrade.md#adopt-existing-private-dns-zone-groups) only if the module manages them.

## Quick start

Create a Foundry account and one project in an existing resource group. Supply its ARM ID and a supported region. This example uses a public endpoint with key-based authentication disabled.

```hcl
module "foundry" {
  source  = "Azure/avm-ptn-aiml-ai-foundry/azurerm"
  version = "0.15.0"

  base_name                  = "demo"
  location                   = var.location
  resource_group_resource_id = var.resource_group_id
  ai_foundry                 = { disable_local_auth = true }

  ai_projects = {
    research = {
      name         = "research"
      display_name = "Research"
      description  = "Evaluate models for the research team."
    }
  }
}
```

**For production**, [manage data services in a separate stack](docs/configuration.md#production-guidance-byor-vs-cyor) so they survive a Foundry stack teardown.

## Examples

| Goal | Start here |
| --- | --- |
| Deploy an account and project | [Basic](examples/basic) |
| Connect existing services | [Public](examples/public-byor) · [Private](examples/private-byor) |
| Create services for a proof of concept | [Public](examples/public) · [Private](examples/private) |
| Use customer-managed keys | [Basic](examples/basic-cmk) · [Public](examples/public-cmk) · [Private with existing services](examples/private-byor-cmk) |
| Configure identities and agents | [User-assigned identities](examples/user-assigned-identities) · [Module-owned agent host](examples/module-owned-agent-host) |

## Terraform reference

Terraform `>= 1.12, < 2.0` · AzAPI `~> 2.12`

[Requirements](#requirements) | [Resources](#resources) | [Required inputs](#required-inputs) | [Optional inputs](#optional-inputs) | [Outputs](#outputs) | [Modules](#modules)
