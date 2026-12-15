resource "azapi_resource" "this" {
  location  = var.location
  name      = var.name
  parent_id = var.parent_id
  type      = var.resource_types.keyvault_vaults
  body = {
    properties = {
      tenantId                     = var.tenant_id
      sku                          = { family = "A", name = var.sku_name }
      enableRbacAuthorization      = true
      enableSoftDelete             = true
      enablePurgeProtection        = true
      enabledForDeployment         = var.enabled_for_deployment
      enabledForDiskEncryption     = var.enabled_for_disk_encryption
      enabledForTemplateDeployment = var.enabled_for_template_deployment
      publicNetworkAccess          = var.public_network_access_enabled ? "Enabled" : "Disabled"
      networkAcls = {
        bypass              = var.network_acls.bypass
        defaultAction       = var.network_acls.default_action
        ipRules             = [for rule in var.network_acls.ip_rules : { value = rule }]
        virtualNetworkRules = [for id in var.network_acls.virtual_network_subnet_ids : { id = id }]
      }
    }
  }
  ignore_body_changes    = length(var.ignore_body_changes.keyvault_vaults) > 0 ? var.ignore_body_changes.keyvault_vaults : null
  response_export_values = ["properties.vaultUri"]
  retry                  = var.retry
  tags                   = var.tags

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = timeouts.value.create
      delete = timeouts.value.delete
      read   = timeouts.value.read
      update = timeouts.value.update
    }
  }
}
