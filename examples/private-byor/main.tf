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
  base_name = "pribyor"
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
  tags = {
    environment = "test"
  }
}

resource "azapi_resource" "workspace" {
  location  = azapi_resource.resource_group.location
  name      = module.naming.names.operational_insights_workspace.name_unique
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.OperationalInsights/workspaces@2023-09-01"
  body = {
    properties = {
      sku             = { name = "PerGB2018" }
      retentionInDays = 30
    }
  }
  response_export_values = []
}

# BYOR
## TODO: Add private endpoints
## Obviously with BYOR a whole set of permissions is required as well, which this ptn module covers but with BYOR it needs to be applied from the outside onto all BYORs

## AI Search + PE
resource "azapi_resource" "ai_search" {
  location  = azapi_resource.resource_group.location
  name      = module.naming.names.search_service.name_unique
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.Search/searchServices@2024-06-01-preview"
  body = {
    sku = {
      name = "standard"
    }

    identity = {
      type = "SystemAssigned"
    }

    properties = {

      # Search-specific properties
      replicaCount   = 2
      partitionCount = 1
      hostingMode    = "default"
      semanticSearch = "disabled"

      # Identity-related controls
      disableLocalAuth = false
      authOptions = {
        aadOrApiKey = {
          aadAuthFailureMode = "http401WithBearerChallenge"
        }
      }
      # Networking-related controls
      publicNetworkAccess = "Enabled"
      networkRuleSet = {
        bypass = "None"
      }
    }
  }
  response_export_values    = []
  schema_validation_enabled = true
}

resource "azapi_resource" "pe_aisearch" {
  location  = azapi_resource.resource_group.location
  name      = "${azapi_resource.ai_search.name}-private-endpoint"
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.Network/privateEndpoints@2024-05-01"
  body = {
    properties = {
      subnet = { id = azapi_resource.private_endpoints.id }
      privateLinkServiceConnections = [{
        name = "${azapi_resource.ai_search.name}-private-link-service-connection"
        properties = {
          privateLinkServiceId = azapi_resource.ai_search.id
          groupIds             = ["searchService"]
        }
      }]
    }
  }
  response_export_values = []

  depends_on = [module.cosmosdb]
}

resource "azapi_resource" "pe_aisearch_dns" {
  name      = "${azapi_resource.ai_search.name}-dns-config"
  parent_id = azapi_resource.pe_aisearch.id
  type      = "Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01"
  body = {
    properties = {
      privateDnsZoneConfigs = [{
        name       = "search"
        properties = { privateDnsZoneId = azapi_resource.zone["search"].id }
      }]
    }
  }
  response_export_values = []
}

module "key_vault" {
  source = "../../modules/key-vault"

  location  = azapi_resource.resource_group.location
  name      = module.naming.names.key_vault_vault.name_unique
  parent_id = azapi_resource.resource_group.id
  tenant_id = data.azapi_client_config.current.tenant_id
  diagnostic_settings = {
    keyvault = {
      logs                  = [{ category_group = "allLogs" }]
      metrics               = [{ category = "AllMetrics" }]
      name                  = "sendToLogAnalytics-kv-${module.naming.names.operational_insights_workspace.name_unique}"
      workspace_resource_id = azapi_resource.workspace.id
    }
  }
  enable_telemetry                = var.enable_telemetry
  enabled_for_deployment          = true
  enabled_for_disk_encryption     = true
  enabled_for_template_deployment = true
  network_acls = {
    default_action = "Allow"
    bypass         = "AzureServices"
  }
  private_endpoints = {
    "vault" = {
      private_dns_zone_resource_ids = [azapi_resource.zone["keyvault"].id]
      subnet_resource_id            = azapi_resource.private_endpoints.id
      subresource_name              = "vault"
    }
  }
  public_network_access_enabled = false
}

module "storage_account" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.11.0"

  location         = azapi_resource.resource_group.location
  name             = module.naming.names.storage_account.name_unique
  parent_id        = azapi_resource.resource_group.id
  access_tier      = "Hot"
  account_kind     = "StorageV2"
  account_sku_name = "Standard_ZRS"
  diagnostic_settings_blob = {
    blob = {
      name                  = "sendToLogAnalytics-blob-${module.naming.names.operational_insights_workspace.name_unique}"
      workspace_resource_id = azapi_resource.workspace.id
      logs                  = [{ category_group = "allLogs" }]
      # Azure expands "AllMetrics" to the individual categories it returns, so
      # list them explicitly to keep the plan idempotent.
      metrics = [for category in ["Capacity", "Transaction"] : { category = category }]
    }
  }
  diagnostic_settings_storage_account = {
    storage = {
      name                  = "sendToLogAnalytics-storage-${module.naming.names.operational_insights_workspace.name_unique}"
      workspace_resource_id = azapi_resource.workspace.id
      # Account-scope only allows "Transaction"/"AllMetrics"; "AllMetrics" expands
      # server-side and drifts, so request the explicit category to stay idempotent.
      metrics = [for category in ["Transaction"] : { category = category }]
    }
  }
  enable_telemetry = var.enable_telemetry
  private_endpoints = {
    "blob" = {
      private_dns_zone_resource_ids = [azapi_resource.zone["storage_blob"].id]
      subnet_resource_id            = azapi_resource.private_endpoints.id
      subresource_name              = "blob"
    }
  }
  tags = {
    environment = "test"
  }
}

module "cosmosdb" {
  source = "../../modules/cosmos-db"

  location                   = azapi_resource.resource_group.location
  name                       = module.naming.names.database_account.name_unique
  parent_id                  = azapi_resource.resource_group.id
  analytical_storage_enabled = false
  automatic_failover_enabled = true
  capacity = {
    total_throughput_limit = -1
  }
  consistency_policy = {
    consistency_level       = "Session"
    max_interval_in_seconds = 300
    max_staleness_prefix    = 100001
  }
  diagnostic_settings = {
    to_law = {
      logs                  = [{ category_group = "allLogs" }]
      name                  = "diag"
      workspace_resource_id = azapi_resource.workspace.id
      metrics               = [for category in ["SLI", "Requests"] : { category = category }]
    }
  }
  enable_telemetry = var.enable_telemetry
  ip_range_filter = [
    "168.125.123.255",
    "170.0.0.0/24",                                                                 #TODO: check 0.0.0.0 for validity
    "0.0.0.0",                                                                      #Accept connections from within public Azure datacenters. https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-configure-firewall#allow-requests-from-the-azure-portal
    "104.42.195.92", "40.76.54.131", "52.176.6.30", "52.169.50.45", "52.187.184.26" #Allow access from the Azure portal. https://learn.microsoft.com/en-us/azure/cosmos-db/how-to-configure-firewall#allow-requests-from-global-azure-datacenters-or-other-sources-within-azure
  ]
  local_authentication_disabled         = true
  multiple_write_locations_enabled      = false
  network_acl_bypass_for_azure_services = true
  partition_merge_enabled               = false
  public_network_access_enabled         = false
}

resource "azapi_resource" "cosmosdb" {
  location  = azapi_resource.resource_group.location
  name      = "pep-${module.naming.names.database_account.name_unique}"
  parent_id = azapi_resource.resource_group.id
  type      = "Microsoft.Network/privateEndpoints@2024-05-01"
  body = {
    properties = {
      subnet = { id = azapi_resource.private_endpoints.id }
      privateLinkServiceConnections = [{
        name = "pse-cosmosdb"
        properties = {
          privateLinkServiceId = module.cosmosdb.resource_id
          groupIds             = ["Sql"]
        }
      }]
    }
  }
  response_export_values = []

  timeouts { delete = "90m" }
}

resource "azapi_resource" "cosmosdb_dns" {
  name      = "default"
  parent_id = azapi_resource.cosmosdb.id
  type      = "Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2024-05-01"
  body = {
    properties = {
      privateDnsZoneConfigs = [{
        name       = "cosmosdb"
        properties = { privateDnsZoneId = azapi_resource.zone["cosmosdb"].id }
      }]
    }
  }
  response_export_values = []
}

module "ai_foundry" {
  source = "../../"

  base_name                  = local.base_name
  location                   = azapi_resource.resource_group.location
  resource_group_resource_id = azapi_resource.resource_group.id
  ai_foundry = {
    create_ai_agent_service        = true
    create_account_capability_host = var.create_account_capability_host
    disable_local_auth             = true
    name                           = module.naming.names.cognitive_services_account.name_unique
    private_dns_zone_resource_ids  = [azapi_resource.zone["openai"].id, azapi_resource.zone["cognitiveservices"].id, azapi_resource.zone["ai_services"].id]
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
        existing_resource_id = module.cosmosdb.resource_id
      }
      ai_search_connection = {
        new_resource_map_key = "this"
        existing_resource_id = azapi_resource.ai_search.id
      }
      storage_account_connection = {
        new_resource_map_key = "this"
        existing_resource_id = module.storage_account.resource_id
      }
    }
  }
  ai_search_definition = {
    this = {
      existing_resource_id = azapi_resource.ai_search.id
      # Diagnostic settings intentionally omitted: AI Search does not persist the
      # log_analytics_destination_type returned by the API, producing a perpetual
      # non-idempotent plan diff. Other resources below still exercise diagnostics.
    }
  }
  cosmosdb_definition = {
    this = {
      existing_resource_id = module.cosmosdb.resource_id
      diagnostic_settings = {
        to_law = {
          name                  = "diag-to-law"
          workspace_resource_id = azapi_resource.workspace.id
          log_groups            = ["allLogs"]
          metric_categories     = ["AllMetrics"]
        }
      }
    }
  }
  create_byor              = false # default: false
  create_private_endpoints = false # default: false
  enable_telemetry         = var.enable_telemetry
  key_vault_definition = {
    this = {
      existing_resource_id = module.key_vault.resource_id
      diagnostic_settings = {
        to_law = {
          name                  = "diag-to-law"
          workspace_resource_id = azapi_resource.workspace.id
          log_groups            = ["allLogs"]
          metric_categories     = ["AllMetrics"]
        }
      }
    }
  }
  storage_account_definition = {
    this = {
      existing_resource_id = module.storage_account.resource_id
      diagnostic_settings_storage_account = {
        to_law = {
          name                  = "diag-to-law"
          workspace_resource_id = azapi_resource.workspace.id
          metric_categories     = ["AllMetrics"]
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
  # Allow the AI Agents service association link to clear before subnet deletion.
  destroy_duration = "20m"

  depends_on = [azapi_resource.agent_services]
}
