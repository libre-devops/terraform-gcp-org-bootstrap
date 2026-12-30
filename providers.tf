# All providers authenticate from your local sessions: the gcloud CLI (gcloud auth login) for
# Google Cloud and, for GitHub, a personal access token in the GITHUB_TOKEN environment variable.
# The just recipes hand Terraform a short-lived gcloud access token as GOOGLE_OAUTH_ACCESS_TOKEN,
# so the run needs no application default credentials and no key file. This is a local-only run.

provider "google" {
  region = local.region
}

# The Organisation Policy API will not count a person's calls against the gcloud CLI's own
# project, so this alias names the management project for them. Only org_policy.tf uses it, once
# the project exists and has that API enabled.
provider "google" {
  alias = "org_policy"

  region                = local.region
  billing_project       = local.project_id
  user_project_override = true
}

provider "github" {
  owner = var.github_org
}

provider "random" {}
