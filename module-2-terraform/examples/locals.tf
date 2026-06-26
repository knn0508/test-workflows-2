# =============================================================================
# locals.tf — Computed values, mandatory tags, and environment-aware settings
# =============================================================================

data "azurerm_client_config" "current" {}

locals {
  # ---------------------------------------------------------------------------
  # Resource naming prefix — used in all resource names
  # ---------------------------------------------------------------------------
  resource_prefix = "${var.environment}-${var.project_name}"

  # ---------------------------------------------------------------------------
  # Environment flags — drive conditional SKU and retention decisions
  # ---------------------------------------------------------------------------
  is_production = var.environment == "prod"
  is_dev        = var.environment == "dev"
  criticality   = local.is_production ? "High" : "Low"

  # ---------------------------------------------------------------------------
  # Mandatory tags — applied to EVERY resource via tags = local.mandatory_tags
  # Centralised here so a single change propagates everywhere.
  # NOTE: timestamp() is intentionally NOT used — it causes drift on every plan.
  # ---------------------------------------------------------------------------
  mandatory_tags = {
    # Identity & Ownership
    Environment = var.environment
    Project     = var.project_name
    Owner       = var.owner
    ManagedBy   = "Terraform"

    # Cost Management
    CostCenter   = var.cost_center
    BusinessUnit = var.business_unit

    # Compliance & Governance
    DataClass   = var.data_classification
    Criticality = local.criticality
    DeployDate  = var.deploy_date # Static ISO date — does not change on re-apply
  }

  # ---------------------------------------------------------------------------
  # Environment-aware settings
  # ---------------------------------------------------------------------------
  app_gateway_sku_tier    = var.app_gateway_sku
  storage_replication     = var.storage_replication
  log_retention_days      = var.log_retention_days
  backup_vault_redundancy = local.is_production ? "GeoRedundant" : "LocallyRedundant"

  # App Service Plan OS type (Windows required for .NET; Linux for Node.js)
  app_service_os = "Linux"
}
