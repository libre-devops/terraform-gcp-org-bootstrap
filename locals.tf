resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
  numeric = true
  lower   = true
}

locals {
  # Resolve the short region code to a Google Cloud region name.
  region = lookup(var.regions, var.loc, "europe-west2")

  # Names follow the convention prefix-infix-outfix-suffix. Project ids and bucket names are unique
  # across Google Cloud, so the bucket carries a random suffix and project_id can be overridden.
  project_id           = coalesce(var.project_id, "prj-${var.name_prefix}-${var.loc}-${var.env}-mgt")
  project_display_name = coalesce(var.project_display_name, local.project_id)
  bucket_name          = "bkt-${var.name_prefix}-${var.loc}-${var.env}-tfstate-${random_string.suffix.result}"

  # The organisation's numeric id. A name can be given up and taken by somebody else; an id cannot.
  github_org_id = tostring(jsondecode(data.github_rest_api.org.body).id)

  oidc_attribute_condition = coalesce(var.oidc_attribute_condition, "assertion.repository_owner_id == '${local.github_org_id}'")

  # Every GitHub Actions token the provider accepts whose repository owner is the organisation.
  github_principal_set = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository_owner_id/${local.github_org_id}"
}
