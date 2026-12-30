# Publish the identifiers to the GitHub organisation. The Google Cloud identifiers are
# non-sensitive and go in as organisation variables; the state bucket name goes in as an
# organisation secret. Requires GITHUB_TOKEN to be a token with admin:org on the organisation.
locals {
  org_variables = {
    GCP_PROJECT_ID                 = google_project.this.project_id
    GCP_PROJECT_NUMBER             = google_project.this.number
    GCP_REGION                     = local.region
    GCP_SERVICE_ACCOUNT            = google_service_account.this.email
    GCP_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.github.name
  }

  org_secrets = {
    GCP_TFSTATE_BUCKET = google_storage_bucket.state.name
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
