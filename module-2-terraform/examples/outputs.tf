# =============================================================================
# outputs.tf — Full output catalogue for CI/CD, operators, and downstream modules
# =============================================================================

# =============================================================================
# Resource Group
# =============================================================================
output "resource_group_name" {
  description = "Name of the resource group containing all infrastructure."
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "Resource ID of the resource group."
  value       = azurerm_resource_group.main.id
}

output "resource_group_location" {
  description = "Azure region of the resource group."
  value       = azurerm_resource_group.main.location
}

# =============================================================================
# Networking
# =============================================================================
output "vnet_id" {
  description = "Resource ID of the Virtual Network."
  value       = azurerm_virtual_network.main.id
}

output "vnet_name" {
  description = "Name of the Virtual Network."
  value       = azurerm_virtual_network.main.name
}

output "vnet_address_space" {
  description = "CIDR address space of the Virtual Network."
  value       = azurerm_virtual_network.main.address_space
}

output "public_subnet_id" {
  description = "Resource ID of the public subnet (Application Gateway)."
  value       = azurerm_subnet.public.id
}

output "private_subnet_id" {
  description = "Resource ID of the private subnet (App Service VNet integration)."
  value       = azurerm_subnet.private.id
}

output "data_subnet_id" {
  description = "Resource ID of the data subnet (private endpoints)."
  value       = azurerm_subnet.data.id
}

output "public_nsg_id" {
  description = "Resource ID of the public Network Security Group."
  value       = azurerm_network_security_group.public.id
}

output "private_nsg_id" {
  description = "Resource ID of the private Network Security Group."
  value       = azurerm_network_security_group.private.id
}

output "data_nsg_id" {
  description = "Resource ID of the data Network Security Group."
  value       = azurerm_network_security_group.data.id
}

# =============================================================================
# Application Gateway
# =============================================================================
output "app_gateway_id" {
  description = "Resource ID of the Application Gateway."
  value       = azurerm_application_gateway.main.id
}

output "app_gateway_name" {
  description = "Name of the Application Gateway."
  value       = azurerm_application_gateway.main.name
}

output "app_gateway_public_ip" {
  description = "Public IP address of the Application Gateway. Use this for DNS A records."
  value       = azurerm_public_ip.app_gateway.ip_address
}

output "app_gateway_fqdn" {
  description = "Fully qualified domain name of the Application Gateway public IP."
  value       = azurerm_public_ip.app_gateway.fqdn
}

# =============================================================================
# App Service
# =============================================================================
output "app_service_id" {
  description = "Resource ID of the App Service."
  value       = azurerm_linux_web_app.main.id
}

output "app_service_name" {
  description = "Name of the App Service."
  value       = azurerm_linux_web_app.main.name
}

output "app_service_default_hostname" {
  description = "Default hostname of the App Service (azurewebsites.net domain)."
  value       = azurerm_linux_web_app.main.default_hostname
}

output "app_service_principal_id" {
  description = "Object ID of the App Service system-assigned managed identity. Use for RBAC assignments."
  value       = azurerm_linux_web_app.main.identity[0].principal_id
}

output "app_service_plan_id" {
  description = "Resource ID of the App Service Plan."
  value       = azurerm_service_plan.main.id
}

# =============================================================================
# Key Vault
# =============================================================================
output "key_vault_id" {
  description = "Resource ID of the Key Vault."
  value       = azurerm_key_vault.main.id
}

output "key_vault_name" {
  description = "Name of the Key Vault."
  value       = azurerm_key_vault.main.name
}

output "key_vault_uri" {
  description = "URI of the Key Vault. Required by app config to read secrets."
  value       = azurerm_key_vault.main.vault_uri
  sensitive   = true
}

output "key_vault_tenant_id" {
  description = "Azure AD tenant ID associated with the Key Vault."
  value       = azurerm_key_vault.main.tenant_id
}

# =============================================================================
# Storage Account
# =============================================================================
output "storage_account_id" {
  description = "Resource ID of the Storage Account."
  value       = azurerm_storage_account.main.id
}

output "storage_account_name" {
  description = "Name of the Storage Account."
  value       = azurerm_storage_account.main.name
}

output "storage_primary_blob_endpoint" {
  description = "Primary blob service endpoint URI."
  value       = azurerm_storage_account.main.primary_blob_endpoint
}

output "storage_primary_connection_string" {
  description = "Primary connection string for the Storage Account. Store in Key Vault, do not use directly."
  value       = azurerm_storage_account.main.primary_connection_string
  sensitive   = true
}

output "storage_app_data_container_name" {
  description = "Name of the application data blob container."
  value       = azurerm_storage_container.app_data.name
}

# =============================================================================
# Monitoring
# =============================================================================
output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace."
  value       = azurerm_log_analytics_workspace.main.id
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace."
  value       = azurerm_log_analytics_workspace.main.name
}

output "log_analytics_workspace_key" {
  description = "Primary shared key of the Log Analytics workspace. Used for agent configuration."
  value       = azurerm_log_analytics_workspace.main.primary_shared_key
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Application Insights connection string. Set as APPLICATIONINSIGHTS_CONNECTION_STRING app setting."
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

output "application_insights_instrumentation_key" {
  description = "Application Insights instrumentation key (legacy — prefer connection_string)."
  value       = azurerm_application_insights.main.instrumentation_key
  sensitive   = true
}

# =============================================================================
# Disaster Recovery
# =============================================================================
output "backup_vault_id" {
  description = "Resource ID of the Azure Backup Vault."
  value       = azurerm_data_protection_backup_vault.main.id
}

output "recovery_services_vault_id" {
  description = "Resource ID of the Recovery Services Vault."
  value       = azurerm_recovery_services_vault.main.id
}

# =============================================================================
# Deployment Summary — composite output for CI/CD and documentation
# =============================================================================
output "deployment_summary" {
  description = "Complete infrastructure deployment summary. Useful for CI/CD pipeline artifacts and runbooks."
  sensitive   = false
  value = {
    environment          = var.environment
    resource_group       = azurerm_resource_group.main.name
    location             = azurerm_resource_group.main.location
    vnet_cidr            = var.vnet_address_space
    app_gateway_ip       = azurerm_public_ip.app_gateway.ip_address
    app_service_hostname = azurerm_linux_web_app.main.default_hostname
    key_vault_name       = azurerm_key_vault.main.name
    storage_account      = azurerm_storage_account.main.name
    log_workspace        = azurerm_log_analytics_workspace.main.name
    backup_vault         = azurerm_data_protection_backup_vault.main.name
    deploy_date          = var.deploy_date
    tags                 = local.mandatory_tags
  }
}
