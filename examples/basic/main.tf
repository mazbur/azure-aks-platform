module "aks_platform" {
  source = "../../terraform-module"

  resource_group_name          = var.resource_group_name
  location                     = var.location
  vnet_name                    = var.vnet_name
  vnet_address_space           = var.vnet_address_space
  vnet_subnet_name             = var.vnet_subnet_name
  vnet_subnet_address_prefixes = var.vnet_subnet_address_prefixes
  aks_cluster_name             = var.aks_cluster_name

  aks_cluster_sku_tier                = var.aks_cluster_sku_tier
  aks_cluster_private_cluster_enabled = var.aks_cluster_private_cluster_enabled
  aks_cluster_aad_rbac_group_ids      = var.aks_cluster_aad_rbac_group_ids

  tags = var.tags
}
