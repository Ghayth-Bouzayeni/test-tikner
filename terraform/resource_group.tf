# Creates the Azure resource group rg-tikner-test to host all resources

data "azurerm_resource_group" "this" {
  name = var.resource_group_name
}
