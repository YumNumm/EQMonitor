locals {
  project_id = "eqmonitor-main"
}

provider "google" {
  project = local.project_id
}

module "iam" {
  source     = "../../module/iam"
  project_id = local.project_id
}

module "workload_identity" {
  source                              = "../../module/workload_identity"
  project_id                          = local.project_id
  pool_id                             = "github-actions-identity-pool"
  provider_id                         = "github-actions-identity-provider"
  identity_pool_display_name          = "GitHub Actions Pool"
  identity_pool_description           = "Workload identity pool for GitHub Actions"
  identity_pool_provider_display_name = "GitHub Actions Pool Provider"
  identity_pool_provider_description  = "Workload identity pool provider for GitHub Actions"
  identity_assertion_repository       = "YumNumm/EQMonitor"
  service_account_names = [
    module.iam.github_actions_app_distro_service_account_name,
    module.iam.github_actions_writer_service_account_name,
    module.iam.github_actions_secrets_service_account_name,
  ]
}

module "kms" {
  source          = "../../module/kms"
  project_id      = local.project_id
  location        = "global"
  key_ring_name   = "eqmonitor-secrets"
  crypto_key_name = "fnox"
  decrypter_members = [
    "serviceAccount:${module.iam.github_actions_secrets_service_account_email}",
  ]
}

output "kms_crypto_key_id" {
  value = module.kms.crypto_key_id
}

module "tfstate" {
  source      = "../../module/tfstate"
  project_id  = local.project_id
  bucket_name = "eqmonitor-main-tfstate"
  location    = "asia-northeast1"
}
