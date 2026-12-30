# Publish the values to the GitHub organisation. The region goes in as an organisation variable.
# The project, the service account, the workload identity provider and the state bucket go in as
# organisation secrets: none is a password, but a secret keeps them out of workflow logs, which
# anybody can read in a public repository.
# Requires GITHUB_TOKEN to be a token with admin:org on the organisation.
locals {
  org_variables = {
    GCP_REGION = local.region
  }

  org_secrets = {
    GCP_PROJECT_ID                 = google_project.this.project_id
    GCP_PROJECT_NUMBER             = google_project.this.number
    GCP_SERVICE_ACCOUNT            = google_service_account.this.email
    GCP_TFSTATE_BUCKET             = google_storage_bucket.state.name
    GCP_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.github.name
  }
}

resource "github_actions_organization_variable" "this" {
  for_each = local.org_variables

  variable_name = each.key
  visibility    = var.org_value_visibility
  value         = each.value
}

resource "github_actions_organization_secret" "this" {
  for_each = local.org_secrets

  secret_name = each.key
  visibility  = var.org_value_visibility
  value       = each.value
}
