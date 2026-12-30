# The service account is granted Owner on the whole project, to match the Azure bootstrap's
# subscription Owner. This is a high-privilege grant; scope it down later if your workflows do
# not need project Owner.
resource "google_project_iam_member" "sa_project_owner" {
  project = google_project.this.project_id
  role    = "roles/owner"
  member  = google_service_account.this.member
}

# Reading and writing state objects. Project Owner does not carry object access by itself on a
# bucket with uniform bucket-level access, so it is granted on the bucket by name.
resource "google_storage_bucket_iam_member" "sa_state_object_admin" {
  bucket = google_storage_bucket.state.name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.this.member
}

# Let GitHub Actions tokens from the organisation impersonate the service account.
resource "google_service_account_iam_member" "github_workload_identity_user" {
  service_account_id = google_service_account.this.name
  role               = "roles/iam.workloadIdentityUser"
  member             = local.github_principal_set

  depends_on = [google_iam_workload_identity_pool_provider.github]
}
