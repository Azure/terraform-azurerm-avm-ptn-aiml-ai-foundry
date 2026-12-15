terraform {
  required_version = ">= 1.12, < 2.0"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7"
    }
  }
}

provider "azapi" {}

locals {
  base_name = "identity"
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

data "azapi_client_config" "current" {}

resource "azapi_resource" "resource_group" {
  location               = random_shuffle.locations.result[0]
  name                   = module.naming.names.resource_group.name_unique
  parent_id              = data.azapi_client_config.current.subscription_resource_id
  type                   = "Microsoft.Resources/resourceGroups@2025-04-01"
  body                   = {}
  response_export_values = []
}

resource "azapi_resource" "identity" {
  location               = azapi_resource.resource_group.location
  name                   = "uami-${module.naming.names.resource_group.name_unique}"
  parent_id              = azapi_resource.resource_group.id
  type                   = "Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31"
  body                   = {}
  response_export_values = []
}

module "ai_foundry" {
  source = "../../"

  base_name                  = local.base_name
  location                   = azapi_resource.resource_group.location
  resource_group_resource_id = azapi_resource.resource_group.id
  ai_foundry = {
    create_ai_agent_service = false
    name                    = module.naming.names.cognitive_services_account.name_unique
    managed_identities = {
      system_assigned = true
    }
    user_assigned_identities = { application = azapi_resource.identity.id }
  }
  ai_projects = {
    project_uami_only = {
      name                       = "uami-only-project"
      description                = "Project with only a user-assigned managed identity."
      display_name               = "UAMI only"
      create_project_connections = false
      managed_identities = {
        system_assigned = false
      }
      user_assigned_identities = { application = azapi_resource.identity.id }
    }
    project_both = {
      name                       = "project-both-identities"
      description                = "Project with system-assigned and user-assigned managed identities."
      display_name               = "System and UAMI"
      create_project_connections = false
      managed_identities = {
        system_assigned = true
      }
      user_assigned_identities = { application = azapi_resource.identity.id }
    }
  }
  create_byor              = false
  create_private_endpoints = false
  enable_telemetry         = var.enable_telemetry
}
