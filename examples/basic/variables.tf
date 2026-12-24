variable "resource_group_name" {
  description = "Name of the Resource Group."
  type        = string
  default     = "rg-aks-learning"
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
  default     = "westeurope"
}

variable "vnet_name" {
  description = "Name of the Virtual Network hosting the AKS cluster."
  type        = string
  default     = "vnet-aks-learning"
}

variable "vnet_address_space" {
  description = "Address space of the Virtual Network."
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "vnet_subnet_name" {
  description = "Name of the subnet for AKS nodes."
  type        = string
  default     = "snet-aks-nodes"
}

variable "vnet_subnet_address_prefixes" {
  description = "Address prefixes of the AKS node subnet."
  type        = list(string)
  default     = ["10.0.0.0/22"]
}

variable "aks_cluster_name" {
  description = "Name of the AKS cluster."
  type        = string
  default     = "aks-learning"
}

variable "aks_cluster_sku_tier" {
  description = "AKS control plane SKU tier (Free, Standard, or Premium)."
  type        = string
  default     = "Free"
}

variable "aks_cluster_private_cluster_enabled" {
  description = "Whether the AKS API server is private."
  type        = bool
  default     = true
}

variable "aks_cluster_aad_rbac_group_ids" {
  description = "Object IDs of Entra ID groups granted cluster-admin access."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default = {
    Environment = "learning"
  }
}
