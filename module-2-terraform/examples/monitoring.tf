# =============================================================================
# monitoring.tf — Log Analytics, Application Insights, diagnostic settings, alerts
# =============================================================================

# =============================================================================
# Log Analytics Workspace — central log aggregation store
# =============================================================================
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = local.log_retention_days
  tags                = local.mandatory_tags
}

# =============================================================================
# Application Insights — APM for App Service
# =============================================================================
resource "azurerm_application_insights" "main" {
  name                = "appi-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  tags                = local.mandatory_tags
}

# =============================================================================
# Diagnostic Settings — forward logs and metrics to Log Analytics
# =============================================================================

# Key Vault diagnostics — audit every secret access, key operation, and policy change
resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "diag-kv-${local.resource_prefix}"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "AuditEvent" }
  enabled_log { category = "AzurePolicyEvaluationDetails" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Public NSG diagnostics — track which rules are firing
resource "azurerm_monitor_diagnostic_setting" "nsg_public" {
  name                       = "diag-nsg-public-${local.resource_prefix}"
  target_resource_id         = azurerm_network_security_group.public.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "NetworkSecurityGroupEvent" }
  enabled_log { category = "NetworkSecurityGroupRuleCounter" }
}

# Private NSG diagnostics
resource "azurerm_monitor_diagnostic_setting" "nsg_private" {
  name                       = "diag-nsg-private-${local.resource_prefix}"
  target_resource_id         = azurerm_network_security_group.private.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "NetworkSecurityGroupEvent" }
  enabled_log { category = "NetworkSecurityGroupRuleCounter" }
}

# Application Gateway diagnostics
resource "azurerm_monitor_diagnostic_setting" "app_gateway" {
  name                       = "diag-appgw-${local.resource_prefix}"
  target_resource_id         = azurerm_application_gateway.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "ApplicationGatewayAccessLog" }
  enabled_log { category = "ApplicationGatewayPerformanceLog" }
  enabled_log { category = "ApplicationGatewayFirewallLog" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# Storage Account diagnostics (blob service)
resource "azurerm_monitor_diagnostic_setting" "storage" {
  name                       = "diag-st-${local.resource_prefix}"
  target_resource_id         = "${azurerm_storage_account.main.id}/blobServices/default"
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "StorageRead" }
  enabled_log { category = "StorageWrite" }
  enabled_log { category = "StorageDelete" }

  metric {
    category = "Capacity"
    enabled  = true
  }
  metric {
    category = "Transaction"
    enabled  = true
  }
}

# App Service diagnostics
resource "azurerm_monitor_diagnostic_setting" "app_service" {
  name                       = "diag-app-${local.resource_prefix}"
  target_resource_id         = azurerm_linux_web_app.main.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log { category = "AppServiceHTTPLogs" }
  enabled_log { category = "AppServiceConsoleLogs" }
  enabled_log { category = "AppServiceAppLogs" }
  enabled_log { category = "AppServiceAuditLogs" }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

# =============================================================================
# Action Group — notification targets for all alerts
# =============================================================================
resource "azurerm_monitor_action_group" "ops_team" {
  name                = "ag-ops-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  short_name          = "ops-alert"
  tags                = local.mandatory_tags

  email_receiver {
    name                    = "ops-team-email"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }
}

# =============================================================================
# Azure Monitor Alert Rules
# =============================================================================

# Alert: Key Vault latency — indicates vault under stress or network issues
resource "azurerm_monitor_metric_alert" "key_vault_latency" {
  name                = "alert-kv-latency-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_key_vault.main.id]
  description         = "Key Vault API latency exceeds 1 second — possible network or capacity issue."
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.KeyVault/vaults"
    metric_name      = "ServiceApiLatency"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 1000
  }

  action { action_group_id = azurerm_monitor_action_group.ops_team.id }
  tags = local.mandatory_tags
}

# Alert: App Gateway unhealthy backends — app is down or failing health checks
resource "azurerm_monitor_metric_alert" "app_gateway_unhealthy_hosts" {
  name                = "alert-appgw-unhealthy-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_application_gateway.main.id]
  description         = "One or more App Gateway backend hosts are unhealthy."
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Network/applicationGateways"
    metric_name      = "UnhealthyHostCount"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 0
  }

  action { action_group_id = azurerm_monitor_action_group.ops_team.id }
  tags = local.mandatory_tags
}

# Alert: App Gateway high response time — backend performance degradation
resource "azurerm_monitor_metric_alert" "app_gateway_latency" {
  name                = "alert-appgw-latency-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_application_gateway.main.id]
  description         = "Application Gateway backend response time exceeds 5 seconds."
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"

  criteria {
    metric_namespace = "Microsoft.Network/applicationGateways"
    metric_name      = "BackendLastByteResponseTime"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 5000
  }

  action { action_group_id = azurerm_monitor_action_group.ops_team.id }
  tags = local.mandatory_tags
}

# Alert: App Service HTTP 5xx errors — application errors in production
resource "azurerm_monitor_metric_alert" "app_service_errors" {
  name                = "alert-app-5xx-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  scopes              = [azurerm_linux_web_app.main.id]
  description         = "App Service returning HTTP 5xx errors — application may be crashing."
  severity            = 1
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "Microsoft.Web/sites"
    metric_name      = "Http5xx"
    aggregation      = "Total"
    operator         = "GreaterThan"
    threshold        = 10
  }

  action { action_group_id = azurerm_monitor_action_group.ops_team.id }
  tags = local.mandatory_tags
}

# =============================================================================
# Cost Management Budget
# =============================================================================
resource "azurerm_consumption_budget_resource_group" "main" {
  name              = "budget-${local.resource_prefix}"
  resource_group_id = azurerm_resource_group.main.id
  amount            = var.monthly_budget_amount
  time_grain        = "Monthly"

  time_period {
    start_date = "${formatdate("YYYY-MM", timestamp())}01T00:00:00Z"
  }

  # Alert at 80% of budget
  notification {
    operator       = "GreaterThanOrEqualTo"
    threshold      = 80
    contact_emails = [var.alert_email]
    threshold_type = "Actual"
  }

  # Alert at 100% of budget
  notification {
    operator       = "GreaterThanOrEqualTo"
    threshold      = 100
    contact_emails = [var.alert_email]
    threshold_type = "Actual"
  }

  # Alert when forecast exceeds budget
  notification {
    operator       = "GreaterThanOrEqualTo"
    threshold      = 110
    contact_emails = [var.alert_email]
    threshold_type = "Forecasted"
  }
}
