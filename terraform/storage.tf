# Creates the private Azure storage account with versioning enabled, network access disabled, and a private endpoint attached to the VNet subnet

###############################################################################
# Storage Account
###############################################################################
resource "azurerm_storage_account" "this" {
  name                     = var.storage_account_name # exact name chosen by user: sttiknertest01
  resource_group_name      = data.azurerm_resource_group.this.name
  location                 = var.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  # Security: enforce TLS 1.2 as minimum
  min_tls_version = "TLS1_2"

  # Security: HTTPS only
  https_traffic_only_enabled = true

  # Security: disable all public internet access (constraint: private access only)
  public_network_access = "Disabled"

  # Security: deny all network traffic by default; reachable only via private endpoint
  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }

  # Security: prevent anonymous public blob access
  allow_nested_items_to_be_public = false

  # Versioning enabled (plan constraint)
  blob_properties {
    versioning_enabled = true
  }

  tags = {
    environment = var.environment
    projet      = "demo"
  }
}

###############################################################################
# Private DNS Zone for Blob storage
###############################################################################
# The well-known private DNS zone name for Azure Blob storage private endpoints
resource "azurerm_private_dns_zone" "blob" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = data.azurerm_resource_group.this.name

  tags = {
    environment = var.environment
  }
}

###############################################################################
# Link the Private DNS Zone to the VNet
###############################################################################
# azurerm_private_dns_zone_virtual_network_link does NOT accept resource_group_name;
# the zone is identified entirely by private_dns_zone_id.
resource "azurerm_private_dns_zone_virtual_network_link" "blob" {
  name                 = "link-blob-${var.environment}"
  private_dns_zone_id  = azurerm_private_dns_zone.blob.id
  virtual_network_id   = azurerm_virtual_network.this.id # VNet id from the network module
  registration_enabled = false

  tags = {
    environment = var.environment
  }
}

###############################################################################
# Private Endpoint
###############################################################################
resource "azurerm_private_endpoint" "storage_blob" {
  name                = "pe-${var.storage_account_name}-blob"
  resource_group_name = data.azurerm_resource_group.this.name
  location            = var.location
  subnet_id           = azurerm_subnet.private_endpoint.id # subnet id from the network module

  private_service_connection {
    name                           = "psc-${var.storage_account_name}-blob"
    private_connection_resource_id = azurerm_storage_account.this.id
    is_manual_connection           = false
    subresource_names              = ["blob"]
  }

  private_dns_zone_group {
    name                 = "dns-group-blob"
    private_dns_zone_ids = [azurerm_private_dns_zone.blob.id]
  }

  tags = {
    environment = var.environment
  }

  depends_on = [azurerm_storage_account.this]
}
