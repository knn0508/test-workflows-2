# =============================================================================
# main.tf — Resource Group, Virtual Network, Subnets, NSGs
# =============================================================================

# Random suffix ensures globally unique names (Key Vault, Storage Account)
resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
  numeric = true
}

# =============================================================================
# Resource Group
# =============================================================================
resource "azurerm_resource_group" "main" {
  name     = "rg-${local.resource_prefix}"
  location = var.location
  tags     = local.mandatory_tags
}

# =============================================================================
# Virtual Network
# =============================================================================
resource "azurerm_virtual_network" "main" {
  name                = "vnet-${local.resource_prefix}"
  address_space       = [var.vnet_address_space]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.mandatory_tags
}

# =============================================================================
# Subnets
# =============================================================================

# Public subnet — Application Gateway (dedicated; no other resources allowed)
resource "azurerm_subnet" "public" {
  name                 = "subnet-public-${local.resource_prefix}"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.public_subnet_prefix]
}

# Private subnet — App Service VNet Integration (outbound only)
resource "azurerm_subnet" "private" {
  name                 = "subnet-private-${local.resource_prefix}"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.private_subnet_prefix]

  # Required delegation for App Service VNet Integration
  delegation {
    name = "app-service-delegation"
    service_delegation {
      name    = "Microsoft.Web/serverFarms"
      actions = ["Microsoft.Network/virtualNetworks/subnets/action"]
    }
  }
}

# Data subnet — Private Endpoints (Key Vault, Storage)
# private_endpoint_network_policies_enabled = false is required for private endpoints
resource "azurerm_subnet" "data" {
  name                 = "subnet-data-${local.resource_prefix}"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.data_subnet_prefix]

  private_endpoint_network_policies = "Disabled"
}

# =============================================================================
# Network Security Groups
# =============================================================================

# ---------------------------------------------------------------------------
# Public NSG — Application Gateway subnet
# Azure Application Gateway requires specific inbound rules to function
# ---------------------------------------------------------------------------
resource "azurerm_network_security_group" "public" {
  name                = "nsg-public-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # Required: Azure infrastructure communication to App Gateway
  security_rule {
    name                       = "AllowGatewayManager"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "65200-65535"
    source_address_prefix      = "GatewayManager"
    destination_address_prefix = "*"
  }

  # Required: Azure Load Balancer health probes to App Gateway
  security_rule {
    name                       = "AllowAzureLoadBalancer"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }

  # HTTPS inbound from internet — the only user traffic allowed
  security_rule {
    name                       = "AllowHTTPS"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  # HTTP intentionally omitted — force HTTPS only
  # Redirect from 80→443 is handled at the Application Gateway listener level

  # Explicit deny-all catch-all
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.mandatory_tags
}

# ---------------------------------------------------------------------------
# Private NSG — App Service subnet
# Only accepts traffic from the App Gateway subnet (not wildcard VNet)
# ---------------------------------------------------------------------------
resource "azurerm_network_security_group" "private" {
  name                = "nsg-private-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  # Allow HTTPS only from the App Gateway subnet
  security_rule {
    name                       = "AllowHTTPSFromAppGateway"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.public_subnet_prefix
    destination_address_prefix = "*"
  }

  # Allow health probe traffic from App Gateway
  security_rule {
    name                       = "AllowHealthProbeFromAppGateway"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = var.public_subnet_prefix
    destination_address_prefix = "*"
  }

  # Deny everything else — private subnet is NOT reachable from the internet
  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.mandatory_tags
}

# ---------------------------------------------------------------------------
# Data NSG — Private endpoint subnet
# Only accepts traffic from the private subnet (App Service → Key Vault/Storage)
# ---------------------------------------------------------------------------
resource "azurerm_network_security_group" "data" {
  name                = "nsg-data-${local.resource_prefix}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name

  security_rule {
    name                       = "AllowFromPrivateSubnet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.private_subnet_prefix
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "DenyAllInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.mandatory_tags
}

# =============================================================================
# NSG Associations
# =============================================================================
resource "azurerm_subnet_network_security_group_association" "public" {
  subnet_id                 = azurerm_subnet.public.id
  network_security_group_id = azurerm_network_security_group.public.id
}

resource "azurerm_subnet_network_security_group_association" "private" {
  subnet_id                 = azurerm_subnet.private.id
  network_security_group_id = azurerm_network_security_group.private.id
}

resource "azurerm_subnet_network_security_group_association" "data" {
  subnet_id                 = azurerm_subnet.data.id
  network_security_group_id = azurerm_network_security_group.data.id
}

# =============================================================================
# App Service Plan + App Service
# =============================================================================
resource "azurerm_service_plan" "main" {
  name                = "asp-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = local.app_service_os
  sku_name            = var.app_service_sku
  tags                = local.mandatory_tags
}

resource "azurerm_linux_web_app" "main" {
  name                = "app-${local.resource_prefix}-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  service_plan_id     = azurerm_service_plan.main.id

  # System-assigned managed identity — used for Key Vault and Storage RBAC
  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on           = var.app_service_sku != "F1" # F1 does not support AlwaysOn
    http2_enabled       = true
    minimum_tls_version = "1.2"

    application_stack {
      node_version = "18-lts"
    }
  }

  app_settings = {
    "WEBSITE_RUN_FROM_PACKAGE"              = "1"
    "NODE_ENV"                              = var.environment
    "KEY_VAULT_URI"                         = azurerm_key_vault.main.vault_uri
    "STORAGE_ACCOUNT_NAME"                  = azurerm_storage_account.main.name
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.main.connection_string
  }

  https_only = true

  logs {
    http_logs {
      file_system {
        retention_in_days = 30
        retention_in_mb   = 35
      }
    }
    application_logs {
      file_system_level = "Warning"
    }
  }

  tags = local.mandatory_tags
}

# VNet Integration — enables App Service to reach private endpoints
resource "azurerm_app_service_virtual_network_swift_connection" "main" {
  app_service_id = azurerm_linux_web_app.main.id
  subnet_id      = azurerm_subnet.private.id
}

# Private DNS zones for VNet resolution
resource "azurerm_private_dns_zone" "key_vault" {
  name                = "privatelink.vaultcore.azure.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.mandatory_tags
}

resource "azurerm_private_dns_zone" "blob" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.mandatory_tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "key_vault" {
  name                  = "pdnslink-kv-${local.resource_prefix}"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.key_vault.name
  virtual_network_id    = azurerm_virtual_network.main.id
  tags                  = local.mandatory_tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "blob" {
  name                  = "pdnslink-blob-${local.resource_prefix}"
  resource_group_name   = azurerm_resource_group.main.name
  private_dns_zone_name = azurerm_private_dns_zone.blob.name
  virtual_network_id    = azurerm_virtual_network.main.id
  tags                  = local.mandatory_tags
}
