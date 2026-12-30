# Hardened bucket for Terraform state: IAM only (uniform bucket-level access, no object ACLs),
# public access prevented, object versioning and seven days of soft delete. Objects are encrypted
# at rest with Google-managed keys; a customer-managed key would need Cloud KMS, which this
# light-touch bootstrap leaves out. Access is recorded by the project's data access audit logs
# (project.tf), not by a second bucket of usage logs.
resource "google_storage_bucket" "state" {
  name     = local.bucket_name
  location = upper(local.region)
  project  = google_project.this.project_id

  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false
  labels                      = var.labels

  versioning {
    enabled = true
  }

  soft_delete_policy {
    retention_duration_seconds = 604800
  }

  # Every run replaces the state file and makes and deletes a lock file, and versioning keeps each
  # old copy for good. This removes an old copy once it has been old for the given number of days.
  # Soft delete then keeps it restorable for seven days more.
  lifecycle_rule {
    action {
      type = "Delete"
    }

    condition {
      days_since_noncurrent_time = var.state_noncurrent_version_days
      with_state                 = "ARCHIVED"
    }
  }

  depends_on = [time_sleep.wait_for_apis]
}
