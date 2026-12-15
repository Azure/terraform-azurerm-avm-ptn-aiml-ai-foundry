output "local_authentication_disabled" {
  description = "Whether the deployed SQL API account disables key-based authentication."
  value       = azapi_resource.this.body.properties.disableLocalAuth
}

output "name" {
  description = "The name of the Cosmos DB account."
  value       = azapi_resource.this.name
}

output "resource_id" {
  description = "The resource ID of the Cosmos DB account."
  value       = azapi_resource.this.id
}
