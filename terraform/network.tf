# Creates the virtual network and subnets for private access to the storage account, including a subnet for the private endpoint

locals {
  vnet_name   = "vnet-tiknertest-dev"
  subnet_name = "snet-tiknertest-pe-dev"
}

resource "azurerm_virtual_network" "this" {
  name                = local.vnet_name
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name
  address_space       = [var.vnet_address_space]
}

resource "azurerm_subnet" "private_endpoint" {
  name                 = local.subnet_name
  resource_group_name  = data.azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [var.private_endpoint_subnet_prefix]

  # Private-endpoint network policies must be disabled (or set to "Disabled")
  # so that UDRs and NSG rules are not enforced on the private endpoint NIC,
  # which is the default requirement for private endpoints in Azure.
  private_endpoint_network_policies = "Disabled"
}
