# AzureRM 5.x does not auto-register legacy Azure Resource Providers.
# Ensure Microsoft.ContainerService, Microsoft.Network, and Microsoft.KeyVault
# are registered in your subscription before applying.
provider "azurerm" {
  features {}
}
