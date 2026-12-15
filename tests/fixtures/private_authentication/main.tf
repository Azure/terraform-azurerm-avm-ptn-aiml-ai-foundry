module "cosmosdb" {
  source = "../../../modules/cosmos-db"

  location                      = "australiaeast"
  name                          = "test-cosmos"
  parent_id                     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"
  enable_telemetry              = false
  local_authentication_disabled = true
}
