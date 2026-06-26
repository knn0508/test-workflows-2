# =============================================================================
# versions.tf — Provider versions and backend configuration
# =============================================================================

terraform {
  required_version = ">= 1.5.0, < 2.0.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.85"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }

  # ==========================================================================
  # Remote Backend — Azure Blob Storage
  # Uncomment and configure before running in a team environment.
  # State file stored here must use GRS replication for DR compliance.
  # ==========================================================================
  # backend "azurerm" {
  #   resource_group_name  = "rg-terraform-state"
  #   storage_account_name = "stterraformstate"
  #   container_name       = "tfstate"
  #   key                  = "devops-demo.terraform.tfstate"
  # }
}

provider "azurerm" {
  features {
    key_vault {
      # Retain soft-deleted Key Vaults during terraform destroy (safety net)
      recover_soft_deleted_key_vaults = true
      purge_soft_delete_on_destroy    = false
    }
    resource_group {
      # Prevent accidental deletion of non-empty resource groups
      prevent_deletion_if_contains_resources = true
    }
  }
}
