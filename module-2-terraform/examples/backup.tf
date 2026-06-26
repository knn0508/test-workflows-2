# =============================================================================
# backup.tf — Disaster Recovery: Backup Vault, Recovery Services Vault, policies
# =============================================================================
# RTO targets: prod=1hr | staging=4hr | dev=24hr
# RPO targets: prod=1hr | staging=4hr | dev=24hr
# =============================================================================

# =============================================================================
# Azure Backup Vault — for Storage Account blob backup (point-in-time restore)
# =============================================================================
resource "azurerm_data_protection_backup_vault" "main" {
  name                = "bv-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  datastore_type      = "VaultStore"
  redundancy          = local.backup_vault_redundancy # GeoRedundant (prod) or LocallyRedundant (dev)

  identity {
    type = "SystemAssigned"
  }

  tags = local.mandatory_tags
}

# Grant Backup Vault access to the Storage Account
resource "azurerm_role_assignment" "backup_vault_storage" {
  scope                = azurerm_storage_account.main.id
  role_definition_name = "Storage Account Backup Contributor"
  principal_id         = azurerm_data_protection_backup_vault.main.identity[0].principal_id
}

# =============================================================================
# Blob Backup Policy — point-in-time restore + long-term retention
# =============================================================================
resource "azurerm_data_protection_backup_policy_blob_storage" "main" {
  name     = "policy-blob-${local.resource_prefix}"
  vault_id = azurerm_data_protection_backup_vault.main.id

  # Operational tier: continuous backup — enables point-in-time restore
  operational_default_retention_duration = "P30D" # 30 days

  # Vault tier: periodic snapshots for long-term retention
  # backup_repeating_time_intervals is required when vault_default_retention_duration is set
  backup_repeating_time_intervals  = ["R/2024-01-01T02:00:00+00:00/P1D"] # Daily at 2 AM UTC
  vault_default_retention_duration = local.is_production ? "P365D" : "P30D"
}

# Backup instance: associate policy with the storage account
resource "azurerm_data_protection_backup_instance_blob_storage" "main" {
  name               = "bi-blobs-${local.resource_prefix}"
  vault_id           = azurerm_data_protection_backup_vault.main.id
  location           = azurerm_resource_group.main.location
  storage_account_id = azurerm_storage_account.main.id
  backup_policy_id   = azurerm_data_protection_backup_policy_blob_storage.main.id

  depends_on = [azurerm_role_assignment.backup_vault_storage]
}

# =============================================================================
# Recovery Services Vault — for App Service and VM backups
# =============================================================================
resource "azurerm_recovery_services_vault" "main" {
  name                = "rsv-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "Standard"

  # Soft-delete: deleted backups recoverable for 14 days
  soft_delete_enabled = true

  tags = local.mandatory_tags
}

# =============================================================================
# App Service Backup — daily snapshots retained per schedule
# Only deployed in staging and production (not cost-effective in dev)
# =============================================================================
resource "azurerm_backup_policy_vm" "app" {
  count               = local.is_dev ? 0 : 1
  name                = "policy-app-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  recovery_vault_name = azurerm_recovery_services_vault.main.name

  backup {
    frequency = "Daily"
    time      = "02:00" # 2 AM UTC — low-traffic window
  }

  # 30 daily recovery points
  retention_daily {
    count = 30
  }

  # 12 weekly recovery points (every Sunday)
  retention_weekly {
    count    = 12
    weekdays = ["Sunday"]
  }

  # 12 monthly recovery points (first Sunday of each month)
  retention_monthly {
    count    = 12
    weekdays = ["Sunday"]
    weeks    = ["First"]
  }
}

# =============================================================================
# Backup Failure Alert — Severity 1: backup job failures need immediate action
# =============================================================================
resource "azurerm_monitor_metric_alert" "backup_health" {
  name                = "alert-backup-failure-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_recovery_services_vault.main.id]
  description         = "Backup job failure detected in Recovery Services Vault."
  severity            = 1
  frequency           = "PT1H"
  window_size         = "PT1H"

  criteria {
    metric_namespace = "Microsoft.RecoveryServices/vaults"
    metric_name      = "BackupHealthEvent"
    aggregation      = "Count"
    operator         = "GreaterThan"
    threshold        = 0

    dimension {
      name     = "healthStatus"
      operator = "Include"
      values   = ["PersistentDegraded", "PersistentUnhealthy", "TransientUnhealthy"]
    }
  }

  action { action_group_id = azurerm_monitor_action_group.ops_team.id }
  tags = local.mandatory_tags
}
