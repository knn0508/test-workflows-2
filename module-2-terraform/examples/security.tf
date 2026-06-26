# =============================================================================
# security.tf — Key Vault with RBAC, private endpoint, network ACLs
# =============================================================================

# =============================================================================
# Key Vault
# =============================================================================
resource "azurerm_key_vault" "main" {
  name                = "kv-${local.resource_prefix}-${random_string.suffix.result}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  # Use Azure RBAC instead of legacy access policies
  # Provides granular, auditable, AD-integrated permission control
  enable_rbac_authorization = true

  # Soft-delete: deleted secrets recoverable for 90 days
  soft_delete_retention_days = 90

  # Purge protection: prevents permanent deletion (even by admins)
  # Critical for ransomware protection and compliance
  purge_protection_enabled = true

  # Enable for disk encryption scenarios
  enabled_for_disk_encryption = true

  # Network ACLs: deny all public access; allow only from VNet and trusted IPs
  network_acls {
    bypass         = "AzureServices" # Allow trusted Azure services (e.g., Backup)
    default_action = "Deny"          # Deny all public internet access

    virtual_network_subnet_ids = [
      azurerm_subnet.data.id,
      azurerm_subnet.private.id,
    ]
  }

  tags = local.mandatory_tags
}

# =============================================================================
# Key Vault RBAC Role Assignments
# =============================================================================

# Deploying identity (CI/CD service principal or developer) — full admin access
resource "azurerm_role_assignment" "key_vault_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

# App Service managed identity — read-only access to secrets
# Principle of least privilege: app can Get and List, but not Create or Delete
resource "azurerm_role_assignment" "key_vault_app_service" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# NOTE: Legacy access policies are NOT used because enable_rbac_authorization = true.
# The azurerm_role_assignment resources above handle all permissions via Azure RBAC.

# =============================================================================
# Key Vault Private Endpoint
# =============================================================================
resource "azurerm_private_endpoint" "key_vault" {
  name                = "pe-kv-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.data.id

  private_service_connection {
    name                           = "psc-kv-${local.resource_prefix}"
    private_connection_resource_id = azurerm_key_vault.main.id
    subresource_names              = ["vault"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "pdnsz-kv"
    private_dns_zone_ids = [azurerm_private_dns_zone.key_vault.id]
  }

  tags = local.mandatory_tags
}

# =============================================================================
# Key Vault Secrets (example bootstrap secrets)
# =============================================================================

# Example: Store the storage account connection string in Key Vault
# so the App Service reads it from the vault instead of env vars
resource "azurerm_key_vault_secret" "storage_connection" {
  name         = "storage-connection-string"
  value        = azurerm_storage_account.main.primary_connection_string
  key_vault_id = azurerm_key_vault.main.id

  # Secrets are tagged for audit and lifecycle management
  tags = merge(local.mandatory_tags, {
    SecretType = "StorageConnectionString"
  })

  depends_on = [azurerm_role_assignment.key_vault_admin]
}
