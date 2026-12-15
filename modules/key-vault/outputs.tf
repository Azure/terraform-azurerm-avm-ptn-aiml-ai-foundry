output "name" {
  description = "The name of the Key Vault."
  value       = azapi_resource.this.name
}

output "resource_id" {
  description = "The resource ID of the Key Vault."
  value       = azapi_resource.this.id
}

output "uri" {
  description = "The vault URI returned by Azure."
  value       = azapi_resource.this.output.properties.vaultUri
}
