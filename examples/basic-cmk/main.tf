terraform {
  required_version = ">= 1.9, < 2.0"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "azapi" {}

data "azapi_client_config" "current" {}

locals {
  base_name = "basiccmk"
}

module "regions" {
  source  = "Azure/avm-utl-regions/azurerm"
  version = "0.15.0"

  location               = var.location
  enable_telemetry       = var.enable_telemetry
  geography_filter       = "Australia"
  has_availability_zones = true
}

resource "random_shuffle" "locations" {
  input        = module.regions.valid_region_names
  result_count = 3
}

module "naming" {
  source  = "Azure/avm-utl-naming/azure"
  version = "0.3.0"

  suffix        = [local.base_name]
  unique-length = 5
}

resource "azapi_resource" "resource_group" {
  location               = random_shuffle.locations.result[0]
  name                   = module.naming.names.resource_group.name_unique
  parent_id              = data.azapi_client_config.current.subscription_resource_id
  type                   = "Microsoft.Resources/resourceGroups@2025-04-01"
  body                   = {}
  response_export_values = []
}

# User-Assigned Managed Identity for CMK
resource "azapi_resource" "cmk_identity" {
  location               = azapi_resource.resource_group.location
  name                   = module.naming.names.user_assigned_identity.name_unique
  parent_id              = azapi_resource.resource_group.id
  type                   = "Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31"
  body                   = {}
  response_export_values = []
}

resource "azapi_resource" "cmk_vault" {
  location  = azapi_resource.resource_group.location
  name      = module.naming.names.key_vault_vault.name_unique
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.KeyVault/vaults@2024-11-01"
  body = {
    properties = {
      tenantId                  = data.azapi_client_config.current.tenant_id
      sku                       = { family = "A", name = "standard" }
      enableRbacAuthorization   = true
      enablePurgeProtection     = true
      softDeleteRetentionInDays = 7
      publicNetworkAccess       = "Disabled"
      networkAcls               = { defaultAction = "Deny", bypass = "AzureServices" }
    }
  }
  response_export_values = []
}

# The dedicated vault owns key cleanup. ARM does not support individual key DELETE.
resource "azapi_resource_action" "cmk" {
  method      = "PUT"
  resource_id = "${azapi_resource.cmk_vault.id}/keys/cmk-key"
  type        = "Microsoft.KeyVault/vaults/keys@2024-11-01"
  body = {
    properties = {
      keyOps  = ["decrypt", "encrypt", "sign", "unwrapKey", "verify", "wrapKey"]
      kty     = "RSA"
      keySize = 2048
      rotationPolicy = {
        attributes = { expiryTime = "P90D" }
        lifetimeActions = [
          { action = { type = "rotate" }, trigger = { timeBeforeExpiry = "P30D" } },
          { action = { type = "notify" }, trigger = { timeBeforeExpiry = "P29D" } }
        ]
      }
    }
  }
  response_export_values = ["properties.keyUriWithVersion"]
}

# AI Foundry module with CMK encryption
module "ai_foundry" {
  source = "../../"

  base_name                  = local.base_name
  location                   = azapi_resource.resource_group.location
  resource_group_resource_id = azapi_resource.resource_group.id
  ai_foundry = {
    name                    = module.naming.names.cognitive_services_account.name_unique
    create_ai_agent_service = false
    customer_managed_key = {
      key_vault_resource_id              = azapi_resource.cmk_vault.id
      key_name                           = basename(azapi_resource_action.cmk.resource_id)
      key_version                        = null # Use latest version
      user_assigned_identity_resource_id = azapi_resource.cmk_identity.id
    }
  }
  ai_model_deployments = {
    "gpt-4o" = {
      name = "gpt-4.1"
      model = {
        format  = "OpenAI"
        name    = "gpt-4.1"
        version = "2025-04-14"
      }
      scale = {
        type     = "GlobalStandard"
        capacity = 1
      }
    }
  }
  ai_projects = {
    project_1 = {
      name                       = "project-1"
      description                = "Project with CMK encryption"
      display_name               = "Project 1"
      create_project_connections = false
    }
  }
  create_byor              = false
  create_private_endpoints = false
  enable_telemetry         = var.enable_telemetry

  depends_on = [
    azapi_resource_action.cmk
  ]
}
