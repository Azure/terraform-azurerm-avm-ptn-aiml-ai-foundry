terraform {
  required_version = ">= 1.16, < 2.0"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.12"
    }
  }
}

# Get current subscription data
data "azapi_client_config" "current" {}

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

locals {
  base_name = "private"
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

# Virtual Network for private endpoints and agent services
resource "azapi_resource" "vnet" {
  location  = azapi_resource.resource_group.location
  name      = module.naming.names.virtual_network.name_unique
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.Network/virtualNetworks@2024-05-01"
  body = {
    properties = { addressSpace = { addressPrefixes = ["192.168.0.0/16"] } }
  }
  response_export_values = []
}

resource "azapi_resource" "private_endpoints" {
  name      = "snet-private-endpoints"
  parent_id = azapi_resource.vnet.id
  type      = "Microsoft.Network/virtualNetworks/subnets@2024-05-01"
  body = {
    properties = {
      addressPrefix = "192.168.1.0/24"
    }
  }
  response_export_values = []
  retry = {
    error_message_regex = ["AnotherOperationInProgress", "RetryableError"]
  }
}

resource "azapi_resource" "agent_services" {
  name      = "snet-agent-services"
  parent_id = azapi_resource.vnet.id
  type      = "Microsoft.Network/virtualNetworks/subnets@2024-05-01"
  body = {
    properties = {
      addressPrefix = "192.168.0.0/24"
      delegations = [{
        name = "Microsoft.App.environments"
        properties = {
          serviceName = "Microsoft.App/environments"
        }
      }]
    }
  }
  response_export_values = []
  retry = {
    error_message_regex = ["AnotherOperationInProgress", "RetryableError"]
  }
}

resource "azapi_resource" "bastion" {
  name      = "AzureBastionSubnet"
  parent_id = azapi_resource.vnet.id
  type      = "Microsoft.Network/virtualNetworks/subnets@2024-05-01"
  body = {
    properties = {
      addressPrefix = "192.168.2.0/26"
    }
  }
  response_export_values = []
  retry = {
    error_message_regex = ["AnotherOperationInProgress", "RetryableError"]
  }
}

resource "azapi_resource" "vm" {
  name      = "snet-vm"
  parent_id = azapi_resource.vnet.id
  type      = "Microsoft.Network/virtualNetworks/subnets@2024-05-01"
  body = {
    properties = {
      addressPrefix = "192.168.3.0/26"
    }
  }
  response_export_values = []
  retry = {
    error_message_regex = ["AnotherOperationInProgress", "RetryableError"]
  }
}

resource "azapi_resource" "zone" {
  for_each = {
    storage_blob      = "privatelink.blob.core.windows.net"
    keyvault          = "privatelink.vaultcore.azure.net"
    cosmosdb          = "privatelink.documents.azure.com"
    search            = "privatelink.search.windows.net"
    openai            = "privatelink.openai.azure.com"
    cognitiveservices = "privatelink.cognitiveservices.azure.com"
    storage_file      = "privatelink.file.core.windows.net"
    ai_services       = "privatelink.services.ai.azure.com"
  }

  location               = "global"
  name                   = each.value
  parent_id              = azapi_resource.resource_group.id
  type                   = "Microsoft.Network/privateDnsZones@2024-06-01"
  body                   = {}
  response_export_values = []
  retry = {
    error_message_regex = ["CannotDeleteResource", "nested resources exist", "AnotherOperationInProgress"]
  }
}

resource "azapi_resource" "zone_link" {
  for_each = azapi_resource.zone

  location  = "global"
  name      = "vnet-link-${replace(each.key, "_", "-")}"
  parent_id = each.value.id
  type      = "Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01"
  body = {
    properties = {
      registrationEnabled = false
      virtualNetwork      = { id = azapi_resource.vnet.id }
    }
  }
  response_export_values = []
  retry = {
    error_message_regex = ["AnotherOperationInProgress", "RetryableError"]
  }
}

resource "azapi_resource" "public_ip" {
  location  = azapi_resource.resource_group.location
  name      = module.naming.names.public_ip_address.name_unique
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.Network/publicIPAddresses@2024-05-01"
  body = {
    sku        = { name = "Standard" }
    zones      = ["1", "2", "3"]
    properties = { publicIPAllocationMethod = "Static" }
  }
  response_export_values = []
}

resource "azapi_resource" "bastion_host" {
  location  = azapi_resource.resource_group.location
  name      = module.naming.names.bastion_host.name_unique
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.Network/bastionHosts@2024-05-01"
  body = {
    sku = { name = "Standard" }
    properties = {
      scaleUnits          = 2
      enableShareableLink = true
      ipConfigurations = [{
        name = "default-ipconfig"
        properties = {
          subnet          = { id = azapi_resource.bastion.id }
          publicIPAddress = { id = azapi_resource.public_ip.id }
        }
      }]
    }
  }
  response_export_values = []
}

module "virtual_machine" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "0.22.1"

  location            = azapi_resource.resource_group.location
  name                = module.naming.names.compute_virtual_machine.name_unique
  resource_group_name = azapi_resource.resource_group.name
  zone                = "1"
  account_credentials = {
    admin_credentials                = { username = "azureadmin" }
    password_authentication_disabled = false
  }
  bypass_platform_safety_checks_on_user_schedule_enabled = false
  computer_name                                          = module.naming.names.virtual_machine_windows.name_unique
  enable_telemetry                                       = var.enable_telemetry
  encryption_at_host_enabled                             = false
  network_interfaces = {
    network_interface_1 = {
      name = "${module.naming.names.network_interface.name_unique}-vm"
      ip_configurations = {
        ip_configuration_1 = {
          name                          = "internal"
          private_ip_subnet_resource_id = azapi_resource.vm.id
        }
      }
    }
  }
  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }
  os_type               = "Windows"
  patch_assessment_mode = "AutomaticByPlatform"
  patch_mode            = "AutomaticByPlatform"
  sku_size              = var.virtual_machine_sku_size
  source_image_reference = {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-g2"
    version   = "latest"
  }
  tags = {}
}

# This is the module call for AI Foundry Pattern - Standard Private Configuration
module "ai_foundry" {
  source = "../../"

  base_name                  = local.base_name
  location                   = azapi_resource.resource_group.location
  resource_group_resource_id = azapi_resource.resource_group.id
  ai_foundry = {
    create_ai_agent_service       = true
    disable_local_auth            = true
    name                          = module.naming.names.cognitive_services_account.name_unique
    private_dns_zone_resource_ids = [azapi_resource.zone["openai"].id, azapi_resource.zone["cognitiveservices"].id, azapi_resource.zone["ai_services"].id]
    network_injections = [{
      scenario                   = "agent"
      subnetArmId                = azapi_resource.agent_services.id
      useMicrosoftManagedNetwork = false
    }]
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
      create_project_connections = true
      cosmos_db_connection = {
        new_resource_map_key = "this"
      }
      ai_search_connection = {
        new_resource_map_key = "this"
      }
      storage_account_connection = {
        new_resource_map_key = "this"
      }
    }
  }
  ai_search_definition = {
    this = {
      private_dns_zone_resource_ids = [azapi_resource.zone["search"].id]
    }
  }
  cosmosdb_definition = {
    this = {
      private_dns_zone_resource_ids = [azapi_resource.zone["cosmosdb"].id]
      consistency_level             = "Session"
    }
  }
  create_byor              = true # default: false
  create_private_endpoints = true # default: false
  enable_telemetry         = var.enable_telemetry
  key_vault_definition = {
    this = {
      private_dns_zone_resource_ids = [azapi_resource.zone["keyvault"].id]
    }
  }
  private_endpoint_subnet_resource_id = azapi_resource.private_endpoints.id
  storage_account_definition = {
    this = {
      endpoints = {
        blob = {
          private_dns_zone_resource_ids = [azapi_resource.zone["storage_blob"].id]
          type                          = "blob"
        }
      }
    }
  }

  depends_on = [azapi_resource_action.purge_ai_foundry]
}

# Purge deleted AI Foundry account to release service association links
resource "azapi_resource_action" "purge_ai_foundry" {
  method      = "DELETE"
  resource_id = "/subscriptions/${data.azapi_client_config.current.subscription_id}/providers/Microsoft.CognitiveServices/locations/${azapi_resource.resource_group.location}/resourceGroups/${azapi_resource.resource_group.name}/deletedAccounts/${module.naming.names.cognitive_services_account.name_unique}"
  type        = "Microsoft.CognitiveServices/locations/resourceGroups/deletedAccounts@2025-09-01"
  # Deleting the account is asynchronous, so the purge can be issued while the
  # account provisioning state is still non terminal, which returns a 409
  # RequestConflict. Retry until the deletion settles.
  retry = {
    error_message_regex  = ["RequestConflict"]
    interval_seconds     = 30
    max_interval_seconds = 120
  }
  when = "destroy"

  depends_on = [time_sleep.purge_ai_foundry_cooldown]
}

resource "time_sleep" "purge_ai_foundry_cooldown" {
  destroy_duration = "20m"

  depends_on = [azapi_resource.agent_services]
}
