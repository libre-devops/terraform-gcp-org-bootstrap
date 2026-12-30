# The service account GitHub Actions impersonates. It has no keys: the only way in is a GitHub
# OIDC token exchanged through the workload identity provider below.
resource "google_service_account" "this" {
  account_id = var.service_account_id
  project    = google_project.this.project_id

  display_name = "GitHub Actions OIDC for Terraform"
  description  = "Impersonated by GitHub Actions in the ${var.github_org} organisation through workload identity federation."

  depends_on = [time_sleep.wait_for_apis]
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = var.workload_identity_pool_id
  project                   = google_project.this.project_id

  display_name = "GitHub Actions"
  description  = "Identities from GitHub Actions in the ${var.github_org} organisation."

  depends_on = [time_sleep.wait_for_apis]
}

# The organisation as GitHub holds it, read for its numeric id. github_organization is not used: it
# asks for a token scope that a token made for this bootstrap does not need.
data "github_rest_api" "org" {
  endpoint = "orgs/${var.github_org}"
}

# The trust itself. attribute_condition is checked on every token exchange, so a token from a
# repository outside the organisation is refused before any role binding is looked at. The default
# condition trusts any repository in the org on any ref, and names the org by its numeric id:
# GitHub's own advice, since a name can be given up and registered again by somebody else.
resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = var.workload_identity_provider_id
  project                            = google_project.this.project_id

  display_name        = "GitHub OIDC"
  description         = "GitHub Actions OIDC tokens for the ${var.github_org} organisation."
  attribute_condition = local.oidc_attribute_condition

  attribute_mapping = {
    "google.subject"                = "assertion.sub"
    "attribute.ref"                 = "assertion.ref"
    "attribute.repository"          = "assertion.repository"
    "attribute.repository_owner"    = "assertion.repository_owner"
    "attribute.repository_owner_id" = "assertion.repository_owner_id"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}
