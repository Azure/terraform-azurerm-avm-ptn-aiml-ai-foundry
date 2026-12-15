output "user_assigned_identity_resource_id" {
  description = "The user-assigned identity attached to the AI Foundry account and both projects."

  precondition {
    condition = contains(
      module.ai_foundry.ai_foundry_user_assigned_identity_resource_ids,
      azapi_resource.identity.id
      ) && contains(
      module.ai_foundry.ai_foundry_project_user_assigned_identity_resource_ids["project_uami_only"],
      azapi_resource.identity.id
      ) && contains(
      module.ai_foundry.ai_foundry_project_user_assigned_identity_resource_ids["project_both"],
      azapi_resource.identity.id
    ) && module.ai_foundry.ai_foundry_project_system_identity_principal_id["project_uami_only"] == null && module.ai_foundry.ai_foundry_project_system_identity_principal_id["project_both"] != null
    error_message = "The UAMI must be assigned to the Foundry account and both projects; only project_both should have a system-assigned identity."
  }
  value = azapi_resource.identity.id
}
