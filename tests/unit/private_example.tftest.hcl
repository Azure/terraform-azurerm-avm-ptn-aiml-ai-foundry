mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_id          = "00000000-0000-0000-0000-000000000001"
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001"
      tenant_id                = "00000000-0000-0000-0000-000000000003"
    }
  }
}

mock_provider "random" {}
mock_provider "time" {}
mock_provider "tls" {}

run "plan_private_endpoints_before_dns_ids_are_known" {
  command = plan

  module {
    source = "./examples/private"
  }

  override_module {
    target = module.virtual_machine
  }

  assert {
    condition     = alltrue([for key in ["search", "cosmosdb", "keyvault", "storage_blob"] : contains(keys(azapi_resource.zone_link), key)])
    error_message = "The private example must link the supporting service zones in the same plan as the endpoints."
  }
}
