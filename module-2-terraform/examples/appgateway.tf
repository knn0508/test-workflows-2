# =============================================================================
# appgateway.tf — Application Gateway with optional WAF, autoscaling, health probes
# =============================================================================

# Static public IP for Application Gateway (Standard SKU required for v2)
resource "azurerm_public_ip" "app_gateway" {
  name                = "pip-appgw-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.mandatory_tags
}

# =============================================================================
# Application Gateway
# =============================================================================
resource "azurerm_application_gateway" "main" {
  name                = "appgw-${local.resource_prefix}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  sku {
    name = var.app_gateway_sku
    tier = local.app_gateway_sku_tier
  }

  # Autoscaling — cost-optimised: scale up under load, scale down when idle
  autoscale_configuration {
    min_capacity = var.app_gateway_min_capacity
    max_capacity = var.app_gateway_max_capacity
  }

  gateway_ip_configuration {
    name      = "appgw-ip-config"
    subnet_id = azurerm_subnet.public.id
  }

  # Frontend
  frontend_ip_configuration {
    name                 = "appgw-frontend-ip"
    public_ip_address_id = azurerm_public_ip.app_gateway.id
  }

  frontend_port {
    name = "port-443"
    port = 443
  }

  frontend_port {
    name = "port-80"
    port = 80
  }

  # Backend — App Service
  backend_address_pool {
    name  = "appgw-backend-pool"
    fqdns = [azurerm_linux_web_app.main.default_hostname]
  }

  backend_http_settings {
    name                                = "appgw-backend-settings"
    cookie_based_affinity               = "Disabled"
    port                                = 443
    protocol                            = "Https"
    request_timeout                     = 30
    pick_host_name_from_backend_address = true

    # Custom health probe using the /health endpoint
    probe_name = "appgw-health-probe"
  }

  # Health probe — polls App Service /health endpoint
  probe {
    name                                      = "appgw-health-probe"
    protocol                                  = "Https"
    path                                      = "/health"
    interval                                  = 30
    timeout                                   = 10
    unhealthy_threshold                       = 3
    pick_host_name_from_backend_http_settings = true

    match {
      status_code = ["200"]
    }
  }

  # HTTPS Listener (primary)
  http_listener {
    name                           = "appgw-https-listener"
    frontend_ip_configuration_name = "appgw-frontend-ip"
    frontend_port_name             = "port-443"
    protocol                       = "Https"
  }

  # HTTP listener (for redirect rule only)
  http_listener {
    name                           = "appgw-http-listener"
    frontend_ip_configuration_name = "appgw-frontend-ip"
    frontend_port_name             = "port-80"
    protocol                       = "Http"
  }

  # Routing rule: HTTPS → backend pool
  request_routing_rule {
    name                       = "appgw-https-routing-rule"
    rule_type                  = "Basic"
    priority                   = 100
    http_listener_name         = "appgw-https-listener"
    backend_address_pool_name  = "appgw-backend-pool"
    backend_http_settings_name = "appgw-backend-settings"
  }

  # Routing rule: HTTP → HTTPS redirect
  request_routing_rule {
    name                        = "appgw-http-redirect-rule"
    rule_type                   = "Basic"
    priority                    = 200
    http_listener_name          = "appgw-http-listener"
    redirect_configuration_name = "appgw-http-to-https-redirect"
  }

  # HTTP → HTTPS redirect configuration
  redirect_configuration {
    name                 = "appgw-http-to-https-redirect"
    redirect_type        = "Permanent"
    target_listener_name = "appgw-https-listener"
    include_path         = true
    include_query_string = true
  }

  # WAF Policy (conditional — only when enable_waf = true and SKU = WAF_v2)
  dynamic "waf_configuration" {
    for_each = var.enable_waf ? [1] : []
    content {
      enabled          = true
      firewall_mode    = "Prevention"
      rule_set_type    = "OWASP"
      rule_set_version = "3.2"
    }
  }

  tags = local.mandatory_tags
}
