output "resource_group_name" {
  description = "Name of the resource group holding the AKS platform."
  value       = module.aks_platform.resource_group_name
}

output "aks_cluster_name" {
  description = "Name of the AKS cluster."
  value       = module.aks_platform.aks_cluster_name
}

output "aks_cluster_private_fqdn" {
  description = "Private FQDN of the AKS API server."
  value       = module.aks_platform.aks_cluster_private_fqdn
}

output "aks_cluster_oidc_issuer_url" {
  description = "OIDC issuer URL for federating workload identities."
  value       = module.aks_platform.aks_cluster_oidc_issuer_url
}

output "aks_cluster_kubelet_identity_object_id" {
  description = "Object ID of the kubelet identity (e.g., for AcrPull role assignments)."
  value       = module.aks_platform.aks_cluster_kubelet_identity_object_id
}

output "aks_cluster_key_vault_secrets_provider_identity_client_id" {
  description = "Client ID of the Key Vault secrets provider identity."
  value       = module.aks_platform.aks_cluster_key_vault_secrets_provider_identity_client_id
}
