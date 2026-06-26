# =============================================================================
# variables.tf — All input variables with descriptions and validation rules
# =============================================================================

# -----------------------------------------------------------------------------
# Environment & Identity
# -----------------------------------------------------------------------------
variable "environment" {
  description = "Deployment environment. Controls resource sizing, replication, and retention."
  type        = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "project_name" {
  description = "Short project identifier used in resource names. Lowercase letters, numbers, hyphens only."
  type        = string
  default     = "devops-demo"
  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "project_name must be 3-20 characters: lowercase letters, numbers, and hyphens only."
  }
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "East US"
  validation {
    condition = contains([
      "East US", "East US 2", "West US", "West US 2", "West US 3",
      "Central US", "North Central US", "South Central US",
      "North Europe", "West Europe", "UK South", "UK West",
      "Southeast Asia", "East Asia", "Australia East"
    ], var.location)
    error_message = "location must be a valid Azure region name."
  }
}

# -----------------------------------------------------------------------------
# Tagging — Cost Management & Compliance
# -----------------------------------------------------------------------------
variable "owner" {
  description = "Team or individual accountable for these resources. Used for incident routing."
  type        = string
  default     = "platform-team@example.com"
}

variable "cost_center" {
  description = "Finance cost center code for charge-back reporting."
  type        = string
  default     = "Engineering"
}

variable "business_unit" {
  description = "Business unit that owns this infrastructure."
  type        = string
  default     = "Platform"
}

variable "data_classification" {
  description = "Highest data sensitivity level stored or processed. Drives compliance controls."
  type        = string
  default     = "Internal"
  validation {
    condition     = contains(["Public", "Internal", "Confidential", "Restricted"], var.data_classification)
    error_message = "data_classification must be: Public, Internal, Confidential, or Restricted."
  }
}

variable "deploy_date" {
  description = "Static ISO date of first deployment (YYYY-MM-DD). Do NOT use timestamp()."
  type        = string
  default     = "2024-01-01"
  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", var.deploy_date))
    error_message = "deploy_date must be in YYYY-MM-DD format (e.g. 2024-06-25)."
  }
}

# -----------------------------------------------------------------------------
# Networking
# -----------------------------------------------------------------------------
variable "vnet_address_space" {
  description = "CIDR block for the Virtual Network."
  type        = string
  default     = "10.0.0.0/16"
  validation {
    condition     = can(cidrhost(var.vnet_address_space, 0))
    error_message = "vnet_address_space must be a valid CIDR block."
  }
}

variable "public_subnet_prefix" {
  description = "CIDR for the public subnet (Application Gateway)."
  type        = string
  default     = "10.0.1.0/24"
  validation {
    condition     = can(cidrhost(var.public_subnet_prefix, 0))
    error_message = "public_subnet_prefix must be a valid CIDR block."
  }
}

variable "private_subnet_prefix" {
  description = "CIDR for the private subnet (App Service VNet integration)."
  type        = string
  default     = "10.0.2.0/24"
  validation {
    condition     = can(cidrhost(var.private_subnet_prefix, 0))
    error_message = "private_subnet_prefix must be a valid CIDR block."
  }
}

variable "data_subnet_prefix" {
  description = "CIDR for the data subnet (private endpoints: Key Vault, Storage)."
  type        = string
  default     = "10.0.3.0/24"
  validation {
    condition     = can(cidrhost(var.data_subnet_prefix, 0))
    error_message = "data_subnet_prefix must be a valid CIDR block."
  }
}

# -----------------------------------------------------------------------------
# Application Gateway
# -----------------------------------------------------------------------------
variable "app_gateway_sku" {
  description = "Application Gateway SKU. Use WAF_v2 in production for web application firewall."
  type        = string
  default     = "Standard_v2"
  validation {
    condition     = contains(["Standard_v2", "WAF_v2"], var.app_gateway_sku)
    error_message = "app_gateway_sku must be Standard_v2 or WAF_v2."
  }
}

variable "enable_waf" {
  description = "Enable WAF policy (OWASP 3.2 ruleset) on Application Gateway. Requires WAF_v2 SKU."
  type        = bool
  default     = false
}

variable "app_gateway_min_capacity" {
  description = "Minimum autoscale instance count for Application Gateway."
  type        = number
  default     = 1
  validation {
    condition     = var.app_gateway_min_capacity >= 1 && var.app_gateway_min_capacity <= 10
    error_message = "app_gateway_min_capacity must be between 1 and 10."
  }
}

variable "app_gateway_max_capacity" {
  description = "Maximum autoscale instance count for Application Gateway."
  type        = number
  default     = 2
  validation {
    condition     = var.app_gateway_max_capacity >= 2 && var.app_gateway_max_capacity <= 125
    error_message = "app_gateway_max_capacity must be between 2 and 125."
  }
}

# -----------------------------------------------------------------------------
# App Service
# -----------------------------------------------------------------------------
variable "app_service_sku" {
  description = "App Service Plan SKU. B1=dev, S1=staging, P1v3=prod."
  type        = string
  default     = "B1"
  validation {
    condition     = contains(["F1", "B1", "B2", "B3", "S1", "S2", "S3", "P1v3", "P2v3", "P3v3"], var.app_service_sku)
    error_message = "app_service_sku must be a valid App Service Plan SKU."
  }
}

# -----------------------------------------------------------------------------
# Storage
# -----------------------------------------------------------------------------
variable "storage_replication" {
  description = "Storage account replication type. LRS=dev, ZRS=staging, GRS=prod."
  type        = string
  default     = "LRS"
  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "RAGRS", "GZRS", "RAGZRS"], var.storage_replication)
    error_message = "storage_replication must be: LRS, ZRS, GRS, RAGRS, GZRS, or RAGZRS."
  }
}

# -----------------------------------------------------------------------------
# Monitoring
# -----------------------------------------------------------------------------
variable "log_retention_days" {
  description = "Log Analytics workspace data retention in days."
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "log_retention_days must be between 30 and 730."
  }
}

variable "alert_email" {
  description = "Email address for Azure Monitor alert notifications."
  type        = string
  validation {
    condition     = can(regex("^[a-zA-Z0-9._%+\\-]+@[a-zA-Z0-9.\\-]+\\.[a-zA-Z]{2,}$", var.alert_email))
    error_message = "alert_email must be a valid email address."
  }
}

variable "monthly_budget_amount" {
  description = "Monthly spend budget in USD. Alerts fire at 80% and 100%."
  type        = number
  default     = 500
  validation {
    condition     = var.monthly_budget_amount > 0
    error_message = "monthly_budget_amount must be greater than 0."
  }
}
