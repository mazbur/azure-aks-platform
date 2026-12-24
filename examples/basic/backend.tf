# Partial remote backend configuration — supply values at init time:
#
#   cp backend.hcl.example backend.hcl
#   # edit backend.hcl with your storage account details
#   terraform init -backend-config=backend.hcl
#
# For local validation without Azure credentials:
#
#   terraform init -backend=false
#   terraform validate
terraform {
  backend "azurerm" {}
}
