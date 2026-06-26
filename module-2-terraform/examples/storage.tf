# =============================================================================
# storage.tf — Storage Account with private endpoint, encryption, lifecycle
# =============================================================================

# =============================================================================
# Storage Account
# =============================================================================
resource "azurerm_storage_account" "main" {
  name                     = "st${replace(local.resource_prefix, "-", "")}${random_string.suffix.result}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = local.storage_replication

  # Security hardening
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false # No public blob access
  public_network_access_enabled   = false # Force private endpoint only
  shared_access_key_enabled       = true  # Required for connection strings; rotate regularly

  # Encryption at rest (Microsoft-managed keys by default)
  # For Restricted data classification, switch to customer-managed keys (CMK)
  blob_properties {
    delete_retention_policy {
      days = 30 # Recover accidentally deleted blobs for 30 days
    }

    container_delete_retention_policy {
      days = 7 # Recover accidentally deleted containers for 7 days
    }

    versioning_enabled  = true # Track all blob changes
    change_feed_enabled = true # Audit log of all blob operations
  }

  # Identity for RBAC-based access (alternative to connection strings)
  identity {
    type = "SystemAssigned"
  }

  tags = local.mandatory_tags
}

# =============================================================================
# Storage RBAC — App Service managed identity
# =============================================================================
resource "azurerm_role_assignment" "storage_app_service" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_web_app.main.identity[0].principal_id
}

# =============================================================================
# Storage Containers
# =============================================================================
resource "azurerm_storage_container" "app_data" {
  name                  = "app-data"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

resource "azurerm_storage_container" "backups" {
  name                  = "backups"
  storage_account_name  = azurerm_storage_account.main.name
  container_access_type = "private"
}

# =============================================================================
# Lifecycle Management Policy
# =============================================================================
resource "azurerm_storage_management_policy" "main" {
  storage_account_id = azurerm_storage_account.main.id

  rule {
    name    = "lifecycle-app-data"
    enabled = true

    filters {
      prefix_match = ["app-data/"]
      blob_types   = ["blockBlob"]
    }

    actions {
      base_blob {
        # Move to cool tier after 30 days of inactivity
        tier_to_cool_after_days_since_modification_greater_than = 30
        # Move to archive tier after 90 days
        tier_to_archive_after_days_since_modification_greater_than = 90
        # Delete after 365 days
        delete_after_days_since_modification_greater_than = 365
      }

      snapshot {
        delete_after_days_since_creation_greater_than = 90
      }

      version {
        delete_after_days_since_creation = 90
      }
    }
  }
}

# =============================================================================
# Storage Private Endpoint
# =============================================================================
resource "azurerm_private_endpoint" "storage" {
  name                = "pe-st-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  subnet_id           = azurerm_subnet.data.id

  private_service_connection {
    name                           = "psc-st-${local.resource_prefix}"
    private_connection_resource_id = azurerm_storage_account.main.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "pdnsz-blob"
    private_dns_zone_ids = [azurerm_private_dns_zone.blob.id]
  }

  tags = local.mandatory_tags
}
