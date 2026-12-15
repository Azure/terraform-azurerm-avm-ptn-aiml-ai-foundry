locals {
  # Retain released principal-ID keys for legacy account grants. New identity
  # paths use caller-owned aliases, never computed ARM IDs or principal IDs.
  account_umi_principal_ids = merge(
    { for id in toset(var.account_user_assigned_identity_principal_ids) : id => id },
    { for key, identity in var.account_user_assigned_identities : "identity:${key}" => identity.principal_id },
    { for key, id in var.user_assigned_identities : "identity:${key}" => data.azapi_resource.project_user_assigned_identity["identity:${key}"].output.properties.principalId },
    { for id in var.managed_identities.user_assigned_resource_ids : "resource:${id}" => data.azapi_resource.project_user_assigned_identity[id].output.properties.principalId }
  )
  ai_search_default_role_assignments = {
    search_index_data_contributor = "8ebe5a00-799e-43f5-93ac-243d3dce84a7"
    search_service_contributor    = "7ca78c08-252a-4471-8644-bb5ff32d4ba0"
  }
  cosmosdb_default_role_assignments = {
    cosmosdb_operator = "230815da-be43-4aae-9cb4-875f7bd000aa"
  }
  storage_account_default_role_assignments = {
    storage_blob_data_contributor = "ba92f5b4-2d11-453d-a403-e96b0029c9fe"
  }
  storage_owner_condition = <<-EOT
  (
    (
      !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/tags/read'})
      AND  !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/filter/action'})
      AND  !(ActionMatches{'Microsoft.Storage/storageAccounts/blobServices/containers/blobs/tags/write'})
    )
    OR
    (@Resource[Microsoft.Storage/storageAccounts/blobServices/containers:name] StringStartsWithIgnoreCase '${local.project_id_guid}'
    AND @Resource[Microsoft.Storage/storageAccounts/blobServices/containers:name] StringLikeIgnoreCase '*-azureml-agent')
  )
  EOT
}
