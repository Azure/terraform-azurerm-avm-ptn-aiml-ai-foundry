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
  base_name = "basic"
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

module "ai_foundry" {
  source = "../../"

  base_name                  = local.base_name
  location                   = azapi_resource.resource_group.location
  resource_group_resource_id = azapi_resource.resource_group.id
  ai_foundry = {
    create_ai_agent_service = false
    name                    = module.naming.names.cognitive_services_account.name_unique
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
      description                = "Project 1 description"
      display_name               = "Project 1 Display Name"
      create_project_connections = false
    }
  }
  create_byor              = false
  create_private_endpoints = false
  enable_telemetry         = var.enable_telemetry
}
