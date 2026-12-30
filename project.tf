# The management project, created in the organisation and linked to the billing account. Google
# Cloud has no resource groups: the project is the boundary that holds the state bucket and the
# GitHub identity.
resource "google_project" "this" {
  name       = local.project_display_name
  project_id = local.project_id
  org_id     = var.org_id

  billing_account = var.billing_account
  labels          = var.labels

  # No default network, with its open firewall rules. The provider has to turn the Compute Engine
  # API on to remove it, so that API and the three it brings with it (OS Login, Service Networking,
  # Backup and DR) stay enabled on the project. An enabled API costs nothing by itself.
  auto_create_network = false

  # deletion_policy stays at the provider default (PREVENT): terraform destroy will not delete
  # the project. Delete it by hand if you really mean to; its id can never be used again.
}

resource "google_project_service" "this" {
  for_each = toset(var.activate_apis)

  project = google_project.this.project_id
  service = each.value

  disable_on_destroy = false
}

# Data access audit logs for every service, so reads and writes of the state objects, and reads of
# the project's settings, are recorded in Cloud Logging. Admin activity is always logged.
resource "google_project_iam_audit_config" "this" {
  project = google_project.this.project_id
  service = "allServices"

  audit_log_config {
    log_type = "ADMIN_READ"
  }

  audit_log_config {
    log_type = "DATA_READ"
  }

  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

# A newly enabled API takes a little while to answer everywhere. Wait before creating anything
# that calls one, so the first apply does not fail on propagation.
resource "time_sleep" "wait_for_apis" {
  depends_on = [google_project_service.this]

  create_duration = "30s"
}
