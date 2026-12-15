output "key_vault_id" {
  description = "The resource ID of the Key Vault"
  value       = azapi_resource.cmk_vault.id
}

output "key_vault_key_id" {
  description = "The resource ID of the Key Vault Key"
  value       = azapi_resource_action.cmk.output.properties.keyUriWithVersion
}

output "resource_id" {
  description = "The resource ID of the AI Foundry account"
  value       = module.ai_foundry.resource_id
}

output "user_assigned_identity_id" {
  description = "The resource ID of the User-Assigned Managed Identity"
  value       = azapi_resource.cmk_identity.id
}
