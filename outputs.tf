output "oidc_attribute_condition" {
  description = "The condition configured on the GitHub workload identity provider."
  value       = local.oidc_attribute_condition
}

output "org_id" {
  description = "Organisation the project was created in."
  value       = var.org_id
}

output "project_id" {
  description = "Id of the management project."
  value       = google_project.this.project_id
}

output "project_number" {
  description = "Number of the management project."
  value       = google_project.this.number
}

output "region" {
  description = "Region of the state bucket, and the default region published to GitHub."
  value       = local.region
}

output "service_account_email" {
  description = "Email of the service account GitHub Actions impersonates."
  value       = google_service_account.this.email
}

output "state_bucket_name" {
  description = "Bucket holding Terraform state."
  value       = google_storage_bucket.state.name
}

output "workload_identity_provider" {
  description = "Full resource name of the GitHub workload identity provider, as google-github-actions/auth takes it."
  value       = google_iam_workload_identity_pool_provider.github.name
}
