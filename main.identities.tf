# Look up principal IDs for user-assigned managed identities the consumer attached to the
# AI Foundry account. Excludes the CMK identity which is handled separately (CMK does not
# need data-plane access on Cosmos/Storage).
data "azapi_resource" "ai_foundry_account" {
  for_each = var.ai_foundry.managed_identities.user_assigned_resource_ids

  resource_id            = each.value
  type                   = var.resource_types.managedidentity_user_assigned_identities
  response_export_values = ["properties.principalId"]
}

data "azapi_resource" "ai_foundry_account_keyed" {
  for_each = var.ai_foundry.user_assigned_identities

  resource_id            = each.value
  type                   = var.resource_types.managedidentity_user_assigned_identities
  response_export_values = ["properties.principalId"]
}
